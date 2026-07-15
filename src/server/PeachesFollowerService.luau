--!strict

-- Spawns the Giant Peaches statue as a server-owned companion that follows each
-- player with PathfindingService (obstacle-aware waypoints + jump handling).

local Debris = game:GetService("Debris")
local InsertService = game:GetService("InsertService")
local PathfindingService = game:GetService("PathfindingService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local TextChatService = game:GetService("TextChatService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local ASSET_ID = Config.PEACHES_FOLLOWER_ASSET_ID
local ASSET_NAME = "Giant Peaches Statue pink hair"
local FOLDER_NAME = "PeachesFollowers"
local FOLLOWER_NAME = "GiantPeachesFollower"
local DISPLAY_NAME = "Fattiello"
local DEFAULT_WEIGHT = 842
local DEFAULT_HUNGER = 68
local WEIGHT_ATTRIBUTE = "Weight"
local HUNGER_ATTRIBUTE = "HungerLevel"
local HUNGER_DRAIN_INTERVAL = 1
local HUNGER_DRAIN_AMOUNT = 1
local HUNGER_DRAIN_ACCELERATION_PER_WEIGHT = 0.01
local HUNGER_SCREAM_THRESHOLD = 20
local HUNGER_SCREAM_TEXT = "I'm hungry!"
local HUNGER_SCREAM_SOUND_ID = "rbxassetid://6305809364"
local MUNCH_SOUND_ID = "rbxassetid://137096768206416"
local MUNCH_SOUND_VOICES = 3
local EXPLOSION_CHARGE_SOUND_ID = "rbxasset://sounds/Rocket whoosh 01.wav"
local EXPLOSION_BLAST_SOUND_ID = "rbxasset://sounds/Rocket shot.wav"
local EXPLOSION_DEBRIS_SOUND_ID = "rbxasset://sounds/collide.wav"
local EXPLOSION_LAUNCH_SPEED_MIN = 45
local EXPLOSION_LAUNCH_SPEED_MAX = 85
local FAT_GAIN_PER_BURGER = 0.06
local MAX_FAT_SCALE = 3
local BODY_WIDTH_SCALE_NAME = "BodyWidthScale"
local BODY_DEPTH_SCALE_NAME = "BodyDepthScale"
local FOLLOWER_GONE_ATTRIBUTE = "FattielloGone"
local ANTI_CLIP_INTERVAL = 20
local ANTI_CLIP_LIFT_STUDS = 4
local TELEPORT_INTERVAL_SECONDS = 15
local TELEPORT_SIDE_OFFSET = 8
local FOLLOWER_COLLISION_GROUP = "PeachesFollower"
local BARRIER_COLLISION_GROUP = "SectionBarrier"

-- Tuned to the rig's HipHeight (~4) and bounding box (~3.3 x 6.3 x 4.1).
local AGENT_RADIUS = 2.25
local AGENT_HEIGHT = 7
local AGENT_CAN_JUMP = true
local WAYPOINT_SPACING = 4
local WALK_SPEED = 18
local STOP_DISTANCE = 10
local REPATH_TARGET_MOVE = 5
local WAYPOINT_TIMEOUT = 2.5
local PATH_COMPUTE_COOLDOWN = 0.35
local SPAWN_OFFSET = Vector3.new(8, 0, 8)
local GROUND_RAY_HEIGHT = 80
local GROUND_RAY_DEPTH = 200

-- Default R15 locomotion (Animator survives script strip).
local IDLE_ANIMATION_ID = "rbxassetid://507766666"
local WALK_ANIMATION_ID = "rbxassetid://507777826"

type FollowerSession = {
    player: Player,
    model: Model,
    humanoid: Humanoid,
    root: BasePart,
    path: Path,
    idleTrack: AnimationTrack?,
    walkTrack: AnimationTrack?,
    connections: { RBXScriptConnection },
    running: boolean,
    lastGoal: Vector3?,
    lastComputeClock: number,
    blockedConnection: RBXScriptConnection?,
}

local PeachesFollowerService = {}
local initialized = false
local template: Model? = nil
local folder: Folder? = nil
local sessions: { [Player]: FollowerSession } = {}
local collisionConfigured = false

local function ensureFollowerCollision()
    if collisionConfigured then
        return
    end
    collisionConfigured = true

    if not PhysicsService:IsCollisionGroupRegistered(FOLLOWER_COLLISION_GROUP) then
        PhysicsService:RegisterCollisionGroup(FOLLOWER_COLLISION_GROUP)
    end
    if not PhysicsService:IsCollisionGroupRegistered(BARRIER_COLLISION_GROUP) then
        PhysicsService:RegisterCollisionGroup(BARRIER_COLLISION_GROUP)
    end

    PhysicsService:CollisionGroupSetCollidable(
        FOLLOWER_COLLISION_GROUP,
        BARRIER_COLLISION_GROUP,
        false
    )
end

local function applyFollowerCollision(model: Model)
    ensureFollowerCollision()
    for _, descendant in model:GetDescendants() do
        if descendant:IsA("BasePart") then
            descendant.CollisionGroup = FOLLOWER_COLLISION_GROUP
        end
    end
end

local function ensureBodyScale(humanoid: Humanoid, name: string): NumberValue
    local existing = humanoid:FindFirstChild(name)
    if existing and existing:IsA("NumberValue") then
        return existing
    end
    if existing then
        existing:Destroy()
    end

    local scale = Instance.new("NumberValue")
    scale.Name = name
    scale.Value = 1
    scale.Parent = humanoid
    return scale
end

local function playMunch(session: FollowerSession)
    local selected: Sound? = nil
    for index = 1, MUNCH_SOUND_VOICES do
        local name = string.format("FattielloMunch_%d", index)
        local existing = session.root:FindFirstChild(name)
        local sound: Sound
        if existing and existing:IsA("Sound") then
            sound = existing
        else
            sound = Instance.new("Sound")
            sound.Name = name
            sound.SoundId = MUNCH_SOUND_ID
            sound.Volume = 1.5
            sound.RollOffMinDistance = 8
            sound.RollOffMaxDistance = 90
            sound.Parent = session.root
        end

        selected = selected or sound
        if not sound.IsPlaying then
            selected = sound
            break
        end
    end

    if selected then
        selected.PlaybackSpeed = Random.new():NextNumber(0.94, 1.06)
        selected.TimePosition = 0
        selected:Play()
    end
end

local function attachNameTag(model: Model, root: BasePart)
    local head = model:FindFirstChild("Head", true)
    local adorn: BasePart = if head and head:IsA("BasePart") then head else root

    local existing = adorn:FindFirstChild("FattielloNameTag")
    if existing then
        existing:Destroy()
    end

    if model:GetAttribute(WEIGHT_ATTRIBUTE) == nil then
        model:SetAttribute(WEIGHT_ATTRIBUTE, DEFAULT_WEIGHT)
    end
    if model:GetAttribute(HUNGER_ATTRIBUTE) == nil then
        model:SetAttribute(HUNGER_ATTRIBUTE, DEFAULT_HUNGER)
    end

    local billboard = Instance.new("BillboardGui")
    billboard.Name = "FattielloNameTag"
    billboard.Size = UDim2.fromOffset(220, 78)
    billboard.StudsOffset = Vector3.new(0, 2.8, 0)
    billboard.AlwaysOnTop = false
    billboard.MaxDistance = 120
    billboard.Parent = adorn

    local layout = Instance.new("UIListLayout")
    layout.FillDirection = Enum.FillDirection.Vertical
    layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
    layout.VerticalAlignment = Enum.VerticalAlignment.Top
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Padding = UDim.new(0, 0)
    layout.Parent = billboard

    local function makeLabel(
        name: string,
        layoutOrder: number,
        font: Enum.Font,
        textSizeScale: number
    ): TextLabel
        local label = Instance.new("TextLabel")
        label.Name = name
        label.BackgroundTransparency = 1
        label.Size = UDim2.fromScale(1, textSizeScale)
        label.Font = font
        label.TextColor3 = Color3.fromRGB(255, 255, 255)
        label.TextStrokeTransparency = 0.35
        label.TextStrokeColor3 = Color3.fromRGB(20, 20, 20)
        label.TextScaled = true
        label.LayoutOrder = layoutOrder
        label.Parent = billboard
        return label
    end

    local nameLabel = makeLabel("Name", 1, Enum.Font.GothamBold, 0.42)
    nameLabel.Text = DISPLAY_NAME

    local weightLabel = makeLabel("Weight", 2, Enum.Font.Gotham, 0.29)
    weightLabel.TextColor3 = Color3.fromRGB(255, 230, 170)

    local hungerLabel = makeLabel("Hunger", 3, Enum.Font.Gotham, 0.29)
    hungerLabel.TextColor3 = Color3.fromRGB(255, 190, 160)

    local function refreshStats()
        local weight = model:GetAttribute(WEIGHT_ATTRIBUTE)
        local hunger = model:GetAttribute(HUNGER_ATTRIBUTE)
        local weightNumber = if typeof(weight) == "number" then weight else DEFAULT_WEIGHT
        local hungerNumber = if typeof(hunger) == "number" then hunger else DEFAULT_HUNGER
        weightLabel.Text = string.format("Weight: %d", math.floor(weightNumber))
        hungerLabel.Text = string.format("Hunger: %d", math.floor(hungerNumber))
    end

    refreshStats()
    model:GetAttributeChangedSignal(WEIGHT_ATTRIBUTE):Connect(refreshStats)
    model:GetAttributeChangedSignal(HUNGER_ATTRIBUTE):Connect(refreshStats)
end

local function getFolder(): Folder
    if folder and folder.Parent then
        return folder
    end

    local existing = Workspace:FindFirstChild(FOLDER_NAME)
    if existing and existing:IsA("Folder") then
        folder = existing
        return existing
    end

    local created = Instance.new("Folder")
    created.Name = FOLDER_NAME
    created:SetAttribute("SourceAssetId", ASSET_ID)
    created.Parent = Workspace
    folder = created
    return created
end

local function sanitize(model: Model)
    for _, descendant in model:GetDescendants() do
        if descendant:IsA("LuaSourceContainer") then
            descendant:Destroy()
        elseif descendant:IsA("BasePart") then
            descendant.Anchored = false
        end
    end

    -- Marketplace chase / kill behavior must never run in our place.
    for _, name in { "Chaser", "Respawn", "KillScript", "Animate" } do
        local leftover = model:FindFirstChild(name, true)
        if leftover then
            leftover:Destroy()
        end
    end
end

local function unwrapLoadedAsset(container: Instance): Model?
    if container:IsA("Model") then
        local named = container:FindFirstChild(ASSET_NAME)
        if named and named:IsA("Model") then
            return named
        end

        local nested = container:FindFirstChildWhichIsA("Model")
        if nested and nested ~= container then
            return nested
        end

        if container:FindFirstChildWhichIsA("Humanoid", true) then
            return container
        end
    end

    return nil
end

local function loadTemplate(): Model?
    if template and template.Parent then
        return template
    end

    local success, result = pcall(function()
        return InsertService:LoadAsset(ASSET_ID)
    end)
    if not success then
        warn(
            string.format(
                "Unable to load Peaches follower asset %d: %s",
                ASSET_ID,
                tostring(result)
            )
        )
        return nil
    end

    local container = result :: Model
    local source = unwrapLoadedAsset(container)
    if not source then
        container:Destroy()
        warn("Peaches follower asset did not contain a Humanoid model")
        return nil
    end

    sanitize(source)

    local humanoid = source:FindFirstChildWhichIsA("Humanoid")
    local root = source:FindFirstChild("HumanoidRootPart")
    if not humanoid or not root or not root:IsA("BasePart") then
        container:Destroy()
        warn("Peaches follower asset is missing Humanoid or HumanoidRootPart")
        return nil
    end

    source.Name = FOLLOWER_NAME
    source.PrimaryPart = root
    source:SetAttribute("SourceAssetId", ASSET_ID)
    source:SetAttribute("SourceAssetName", ASSET_NAME)

    local storage = Instance.new("Folder")
    storage.Name = "PeachesFollowerTemplate"
    storage.Parent = ServerStorage
    source.Parent = storage
    if container ~= source then
        container:Destroy()
    end

    template = source
    return source
end

local function groundPositionNear(target: Vector3): Vector3
    local origin = Vector3.new(target.X, target.Y + GROUND_RAY_HEIGHT, target.Z)
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = { getFolder() }

    local hit = Workspace:Raycast(
        origin,
        Vector3.new(0, -(GROUND_RAY_HEIGHT + GROUND_RAY_DEPTH), 0),
        params
    )
    if hit then
        return hit.Position + Vector3.new(0, 0.5, 0)
    end

    return Vector3.new(target.X, target.Y, target.Z)
end

local function getFollowGoal(character: Model): Vector3?
    local root = character:FindFirstChild("HumanoidRootPart")
    if not root or not root:IsA("BasePart") then
        return nil
    end

    return groundPositionNear(root.Position)
end

local function setupAnimations(humanoid: Humanoid): (AnimationTrack?, AnimationTrack?)
    local existingAnimator = humanoid:FindFirstChildOfClass("Animator")
    local animator: Animator
    if existingAnimator then
        animator = existingAnimator
    else
        animator = Instance.new("Animator")
        animator.Parent = humanoid
    end

    local idle = Instance.new("Animation")
    idle.AnimationId = IDLE_ANIMATION_ID
    local walk = Instance.new("Animation")
    walk.AnimationId = WALK_ANIMATION_ID

    local idleOk, idleTrack = pcall(function()
        return animator:LoadAnimation(idle)
    end)
    local walkOk, walkTrack = pcall(function()
        return animator:LoadAnimation(walk)
    end)

    idle:Destroy()
    walk:Destroy()

    local idleResult: AnimationTrack? = if idleOk then idleTrack else nil
    local walkResult: AnimationTrack? = if walkOk then walkTrack else nil

    if idleResult then
        idleResult.Looped = true
        idleResult.Priority = Enum.AnimationPriority.Idle
        idleResult:Play(0.2)
    end
    if walkResult then
        walkResult.Looped = true
        walkResult.Priority = Enum.AnimationPriority.Movement
    end

    return idleResult, walkResult
end

local function setLocomotion(session: FollowerSession, moving: boolean)
    local walk = session.walkTrack
    local idle = session.idleTrack
    if not walk then
        return
    end

    if moving then
        if not walk.IsPlaying then
            walk:Play(0.15)
        end
        if idle and idle.IsPlaying then
            idle:Stop(0.15)
        end
    else
        if walk.IsPlaying then
            walk:Stop(0.2)
        end
        if idle and not idle.IsPlaying then
            idle:Play(0.2)
        end
    end
end

local function screamImHungry(session: FollowerSession)
    local root = session.root
    if not root.Parent then
        return
    end

    pcall(function()
        TextChatService:DisplayBubble(root, HUNGER_SCREAM_TEXT)
    end)

    local sound = root:FindFirstChild("HungryScream")
    local scream: Sound
    if sound and sound:IsA("Sound") then
        scream = sound
    else
        scream = Instance.new("Sound")
        scream.Name = "HungryScream"
        scream.SoundId = HUNGER_SCREAM_SOUND_ID
        scream.Volume = 1.35
        scream.PlaybackSpeed = 0.92
        scream.RollOffMinDistance = 8
        scream.RollOffMaxDistance = 90
        scream.Parent = root
    end
    scream.TimePosition = 0
    scream:Play()

    local head = session.model:FindFirstChild("Head", true)
    local adorn: BasePart = if head and head:IsA("BasePart") then head else root
    local tag = adorn:FindFirstChild("FattielloNameTag")
    if tag and tag:IsA("BillboardGui") then
        local yell = tag:FindFirstChild("HungryYell")
        if yell and yell:IsA("TextLabel") then
            yell:Destroy()
        end

        local label = Instance.new("TextLabel")
        label.Name = "HungryYell"
        label.BackgroundTransparency = 1
        label.Size = UDim2.fromScale(1, 0.34)
        label.Font = Enum.Font.GothamBold
        label.Text = string.upper(HUNGER_SCREAM_TEXT)
        label.TextColor3 = Color3.fromRGB(255, 70, 70)
        label.TextStrokeTransparency = 0.2
        label.TextStrokeColor3 = Color3.fromRGB(40, 0, 0)
        label.TextScaled = true
        label.LayoutOrder = 0
        label.Parent = tag

        task.delay(2.5, function()
            if label.Parent then
                label:Destroy()
            end
        end)
    end
end

local function startHungerDrain(session: FollowerSession)
    task.spawn(function()
        local previousHunger = session.model:GetAttribute(HUNGER_ATTRIBUTE)
        local previous = if typeof(previousHunger) == "number"
            then previousHunger
            else DEFAULT_HUNGER

        while session.running and session.model.Parent do
            task.wait(HUNGER_DRAIN_INTERVAL)
            if not session.running or not session.model.Parent then
                break
            end

            local current = session.model:GetAttribute(HUNGER_ATTRIBUTE)
            local hunger = if typeof(current) == "number" then current else DEFAULT_HUNGER
            local currentWeight = session.model:GetAttribute(WEIGHT_ATTRIBUTE)
            local weight = if typeof(currentWeight) == "number"
                then currentWeight
                else DEFAULT_WEIGHT
            local weightGained = math.max(0, weight - DEFAULT_WEIGHT)
            local drainAmount = HUNGER_DRAIN_AMOUNT
                + weightGained * HUNGER_DRAIN_ACCELERATION_PER_WEIGHT
            local nextHunger = math.max(0, hunger - drainAmount)
            session.model:SetAttribute(HUNGER_ATTRIBUTE, nextHunger)

            if previous >= HUNGER_SCREAM_THRESHOLD and nextHunger < HUNGER_SCREAM_THRESHOLD then
                screamImHungry(session)
            end

            previous = nextHunger
        end
    end)
end

local function startAntiClipRecovery(session: FollowerSession)
    task.spawn(function()
        while session.running and session.model.Parent do
            task.wait(ANTI_CLIP_INTERVAL)
            if not session.running or not session.model.Parent then
                break
            end

            session.model:PivotTo(
                session.model:GetPivot() + Vector3.new(0, ANTI_CLIP_LIFT_STUDS, 0)
            )
            local velocity = session.root.AssemblyLinearVelocity
            session.root.AssemblyLinearVelocity =
                Vector3.new(velocity.X, math.max(0, velocity.Y), velocity.Z)

            local previousCount = session.model:GetAttribute("AntiClipLiftCount")
            local liftCount = if typeof(previousCount) == "number" then previousCount + 1 else 1
            session.model:SetAttribute("AntiClipLiftCount", liftCount)
        end
    end)
end

local function teleportBesidePlayer(session: FollowerSession)
    if not session.running or not session.model.Parent then
        return
    end

    local character = session.player.Character
    local playerRoot = if character then character:FindFirstChild("HumanoidRootPart") else nil
    if not playerRoot or not playerRoot:IsA("BasePart") then
        return
    end

    local side = playerRoot.CFrame.RightVector * TELEPORT_SIDE_OFFSET
    local ground = groundPositionNear(playerRoot.Position + side)
    local hipHeight = math.max(session.humanoid.HipHeight, 4)
    local standAt = ground + Vector3.new(0, hipHeight, 0)
    local lookFlat = Vector3.new(playerRoot.CFrame.LookVector.X, 0, playerRoot.CFrame.LookVector.Z)
    local targetCFrame: CFrame
    if lookFlat.Magnitude > 0.05 then
        targetCFrame = CFrame.lookAt(standAt, standAt + lookFlat.Unit)
    else
        targetCFrame = CFrame.new(standAt)
    end

    session.model:PivotTo(targetCFrame)
    session.root.AssemblyLinearVelocity = Vector3.zero
    session.root.AssemblyAngularVelocity = Vector3.zero
    session.lastGoal = nil
end

local function startTeleportLoop(session: FollowerSession)
    task.spawn(function()
        while session.running and session.model.Parent do
            task.wait(TELEPORT_INTERVAL_SECONDS)
            if not session.running or not session.model.Parent then
                break
            end
            teleportBesidePlayer(session)
        end
    end)
end

local function destroySession(player: Player)
    local session = sessions[player]
    if not session then
        return
    end

    session.running = false
    sessions[player] = nil

    if session.blockedConnection then
        session.blockedConnection:Disconnect()
        session.blockedConnection = nil
    end

    for _, connection in session.connections do
        connection:Disconnect()
    end
    table.clear(session.connections)

    if session.model.Parent then
        session.model:Destroy()
    end
end

local function createFollower(player: Player, character: Model): FollowerSession?
    local source = loadTemplate()
    if not source then
        return nil
    end

    local spawnRoot = character:FindFirstChild("HumanoidRootPart")
    if not spawnRoot or not spawnRoot:IsA("BasePart") then
        return nil
    end

    destroySession(player)

    local model = source:Clone()
    sanitize(model)
    model.Name = string.format("%s_%s", FOLLOWER_NAME, player.Name)

    local humanoid = model:FindFirstChildWhichIsA("Humanoid")
    local root = model:FindFirstChild("HumanoidRootPart")
    if not humanoid or not root or not root:IsA("BasePart") then
        model:Destroy()
        return nil
    end

    model.PrimaryPart = root
    humanoid.DisplayName = DISPLAY_NAME
    humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
    humanoid.WalkSpeed = WALK_SPEED
    humanoid.AutoRotate = true
    humanoid.BreakJointsOnDeath = false
    -- Preserve author HipHeight so the custom giant rig stands correctly.
    if humanoid.HipHeight < 1 then
        humanoid.HipHeight = 4
    end

    local spawnAt = groundPositionNear(spawnRoot.Position + SPAWN_OFFSET)
    model:PivotTo(CFrame.new(spawnAt + Vector3.new(0, humanoid.HipHeight, 0)))
    model.Parent = getFolder()
    applyFollowerCollision(model)
    ensureBodyScale(humanoid, BODY_WIDTH_SCALE_NAME)
    ensureBodyScale(humanoid, BODY_DEPTH_SCALE_NAME)
    attachNameTag(model, root)

    for _, descendant in model:GetDescendants() do
        if descendant:IsA("BasePart") then
            pcall(function()
                descendant:SetNetworkOwner(nil)
            end)
        end
    end

    local path = PathfindingService:CreatePath({
        AgentRadius = AGENT_RADIUS,
        AgentHeight = AGENT_HEIGHT,
        AgentCanJump = AGENT_CAN_JUMP,
        WaypointSpacing = WAYPOINT_SPACING,
    })

    local idleTrack, walkTrack = setupAnimations(humanoid)

    local session: FollowerSession = {
        player = player,
        model = model,
        humanoid = humanoid,
        root = root,
        path = path,
        idleTrack = idleTrack,
        walkTrack = walkTrack,
        connections = {},
        running = true,
        lastGoal = nil,
        lastComputeClock = 0,
        blockedConnection = nil,
    }

    table.insert(
        session.connections,
        humanoid.Died:Connect(function()
            destroySession(player)
        end)
    )
    table.insert(
        session.connections,
        model.Destroying:Connect(function()
            if sessions[player] == session then
                session.running = false
                sessions[player] = nil
            end
        end)
    )

    sessions[player] = session
    return session
end

local function moveAlongWaypoints(session: FollowerSession, waypoints: { PathWaypoint }): boolean
    for index = 2, #waypoints do
        if not session.running or not session.model.Parent then
            return false
        end

        local waypoint = waypoints[index]
        if waypoint.Action == Enum.PathWaypointAction.Jump then
            session.humanoid.Jump = true
        end

        setLocomotion(session, true)
        session.humanoid:MoveTo(waypoint.Position)

        local finished = false
        local conn: RBXScriptConnection? = nil
        conn = session.humanoid.MoveToFinished:Connect(function(_reached: boolean)
            finished = true
        end)

        local deadline = os.clock() + WAYPOINT_TIMEOUT
        while session.running and not finished and os.clock() < deadline do
            local character = session.player.Character
            if character then
                local goal = getFollowGoal(character)
                if
                    goal
                    and session.lastGoal
                    and (goal - session.lastGoal).Magnitude >= REPATH_TARGET_MOVE
                then
                    if conn then
                        conn:Disconnect()
                    end
                    return false
                end
            end
            RunService.Heartbeat:Wait()
        end

        if conn then
            conn:Disconnect()
        end

        if not finished then
            return false
        end
    end

    return true
end

local function followLoop(session: FollowerSession)
    task.spawn(function()
        while session.running and session.model.Parent do
            local character = session.player.Character
            if not character then
                setLocomotion(session, false)
                task.wait(0.25)
                continue
            end

            local goal = getFollowGoal(character)
            if not goal then
                task.wait(0.25)
                continue
            end

            local distance = (session.root.Position - goal).Magnitude
            if distance <= STOP_DISTANCE then
                session.humanoid:MoveTo(session.root.Position)
                setLocomotion(session, false)
                task.wait(0.2)
                continue
            end

            local now = os.clock()
            local shouldRepath = session.lastGoal == nil
                or (goal - (session.lastGoal :: Vector3)).Magnitude >= REPATH_TARGET_MOVE
                or (now - session.lastComputeClock) >= 1.5

            if not shouldRepath then
                task.wait(0.1)
                continue
            end

            if now - session.lastComputeClock < PATH_COMPUTE_COOLDOWN then
                task.wait(PATH_COMPUTE_COOLDOWN - (now - session.lastComputeClock))
            end

            session.lastComputeClock = os.clock()
            session.lastGoal = goal

            local computeOk, computeErr = pcall(function()
                session.path:ComputeAsync(session.root.Position, goal)
            end)
            if not computeOk then
                warn(string.format("Peaches path compute failed: %s", tostring(computeErr)))
                task.wait(0.4)
                continue
            end

            if session.path.Status ~= Enum.PathStatus.Success then
                -- Fallback: walk straight toward the grounded goal.
                setLocomotion(session, true)
                session.humanoid:MoveTo(goal)
                task.wait(0.4)
                continue
            end

            if session.blockedConnection then
                session.blockedConnection:Disconnect()
            end
            session.blockedConnection = session.path.Blocked:Connect(
                function(_blockedWaypointIndex: number)
                    session.lastGoal = nil
                end
            )

            local waypoints = session.path:GetWaypoints()
            if #waypoints < 2 then
                setLocomotion(session, true)
                session.humanoid:MoveTo(goal)
                task.wait(0.3)
                continue
            end

            local completed = moveAlongWaypoints(session, waypoints)
            if completed and session.running then
                local stillClose = (session.root.Position - goal).Magnitude <= STOP_DISTANCE + 2
                if stillClose then
                    setLocomotion(session, false)
                end
            end
        end

        setLocomotion(session, false)
    end)
end

local function beginSession(player: Player, character: Model): FollowerSession?
    local session = createFollower(player, character)
    if not session then
        return nil
    end

    followLoop(session)
    startHungerDrain(session)
    startAntiClipRecovery(session)
    startTeleportLoop(session)
    return session
end

local function bindPlayer(player: Player)
    local function onCharacter(character: Model)
        task.defer(function()
            if not character.Parent then
                return
            end
            if player:GetAttribute(FOLLOWER_GONE_ATTRIBUTE) == true then
                return
            end
            character:WaitForChild("HumanoidRootPart", 10)
            beginSession(player, character)
        end)
    end

    player.CharacterAdded:Connect(onCharacter)
    if player.Character then
        onCharacter(player.Character)
    end
end

function PeachesFollowerService.initialize()
    if initialized then
        return
    end
    initialized = true

    ensureFollowerCollision()
    getFolder()
    loadTemplate()

    Players.PlayerAdded:Connect(bindPlayer)
    for _, player in Players:GetPlayers() do
        task.defer(bindPlayer, player)
    end

    Players.PlayerRemoving:Connect(function(player: Player)
        destroySession(player)
    end)
end

function PeachesFollowerService.ensureFollower(player: Player): boolean
    if player:GetAttribute(FOLLOWER_GONE_ATTRIBUTE) == true then
        return false
    end

    local existing = sessions[player]
    if existing and existing.model.Parent and existing.humanoid.Health > 0 then
        return true
    end

    local character = player.Character
    if not character or not character.Parent then
        return false
    end

    return beginSession(player, character) ~= nil
end

function PeachesFollowerService.feed(
    player: Player,
    hungerAmount: number,
    weightAmount: number
): boolean
    local session = sessions[player]
    if not session or not session.model.Parent then
        return false
    end

    local currentHunger = session.model:GetAttribute(HUNGER_ATTRIBUTE)
    local hunger = if typeof(currentHunger) == "number" then currentHunger else DEFAULT_HUNGER
    local currentWeight = session.model:GetAttribute(WEIGHT_ATTRIBUTE)
    local weight = if typeof(currentWeight) == "number" then currentWeight else DEFAULT_WEIGHT

    session.model:SetAttribute(HUNGER_ATTRIBUTE, math.max(0, hunger + hungerAmount))
    session.model:SetAttribute(WEIGHT_ATTRIBUTE, math.max(0, weight + weightAmount))

    local widthScale = ensureBodyScale(session.humanoid, BODY_WIDTH_SCALE_NAME)
    local depthScale = ensureBodyScale(session.humanoid, BODY_DEPTH_SCALE_NAME)
    local nextFatScale =
        math.min(MAX_FAT_SCALE, math.max(widthScale.Value, depthScale.Value) + FAT_GAIN_PER_BURGER)
    widthScale.Value = nextFatScale
    depthScale.Value = nextFatScale
    session.model:SetAttribute("FatScale", nextFatScale)
    playMunch(session)
    return true
end

function PeachesFollowerService.getFollowerModel(player: Player): Model?
    local session = sessions[player]
    if session and session.model.Parent then
        return session.model
    end
    return nil
end

local function extremityPriority(partName: string): number
    local lower = string.lower(partName)
    if string.find(lower, "hand", 1, true) or string.find(lower, "foot", 1, true) then
        return 100
    end
    if string.find(lower, "lowerarm", 1, true) or string.find(lower, "lowerleg", 1, true) then
        return 80
    end
    if string.find(lower, "upperarm", 1, true) or string.find(lower, "upperleg", 1, true) then
        return 60
    end
    if string.find(lower, "head", 1, true) then
        return 50
    end
    if string.find(lower, "uppertorso", 1, true) then
        return 30
    end
    if string.find(lower, "lowertorso", 1, true) then
        return 20
    end
    return 40
end

type StretchJoint = {
    motor: Motor6D,
    part0: BasePart,
    part1: BasePart,
    originalC0: CFrame,
    pullDirection: Vector3,
}

local function collectStretchJoints(model: Model, root: BasePart): { StretchJoint }
    local joints: { StretchJoint } = {}
    for _, descendant in model:GetDescendants() do
        if descendant:IsA("Motor6D") then
            local part0 = descendant.Part0
            local part1 = descendant.Part1
            if part0 and part1 and part1 ~= root then
                local worldDir = part1.Position - part0.Position
                if worldDir.Magnitude < 0.08 then
                    worldDir = part0.CFrame.UpVector
                end
                table.insert(joints, {
                    motor = descendant,
                    part0 = part0,
                    part1 = part1,
                    originalC0 = descendant.C0,
                    pullDirection = part0.CFrame:VectorToObjectSpace(worldDir.Unit),
                })
            end
        end
    end

    table.sort(joints, function(a: StretchJoint, b: StretchJoint)
        return extremityPriority(a.part1.Name) > extremityPriority(b.part1.Name)
    end)
    return joints
end

local function playFatalSceneSound(
    parent: Instance,
    name: string,
    soundId: string,
    volume: number,
    playbackSpeed: number
)
    local sound = Instance.new("Sound")
    sound.Name = name
    sound.SoundId = soundId
    sound.Volume = volume
    sound.PlaybackSpeed = playbackSpeed
    sound.RollOffMinDistance = 18
    sound.RollOffMaxDistance = 180
    sound.Parent = parent
    sound:Play()
end

local function createExplosionAnchor(position: Vector3): BasePart
    local anchor = Instance.new("Part")
    anchor.Name = "FattielloExplosionEffects"
    anchor.Size = Vector3.one
    anchor.Position = position
    anchor.Anchored = true
    anchor.CanCollide = false
    anchor.CanTouch = false
    anchor.CanQuery = false
    anchor.Transparency = 1
    anchor.Parent = Workspace
    Debris:AddItem(anchor, 6)
    return anchor
end

local function launchExplodedPart(part: BasePart, origin: Vector3, rng: Random)
    part.Anchored = false
    part.CanCollide = true
    part.Massless = false

    local outward = part.Position - origin
    local randomDirection =
        Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(0.25, 1.15), rng:NextNumber(-1, 1))
    if randomDirection.Magnitude < 0.1 then
        randomDirection = Vector3.yAxis
    end
    randomDirection = randomDirection.Unit

    local launchDirection = randomDirection
    if outward.Magnitude >= 0.2 then
        launchDirection = (outward.Unit * 0.7 + randomDirection * 0.65).Unit
    end
    part.AssemblyLinearVelocity = launchDirection
            * rng:NextNumber(EXPLOSION_LAUNCH_SPEED_MIN, EXPLOSION_LAUNCH_SPEED_MAX)
        + Vector3.new(0, rng:NextNumber(18, 34), 0)
    part.AssemblyAngularVelocity =
        Vector3.new(rng:NextNumber(-18, 18), rng:NextNumber(-18, 18), rng:NextNumber(-18, 18))
end

-- Freeze Fattiello, fatten her, stretch the rig, then blast every piece apart.
function PeachesFollowerService.playFatalFatScene(player: Player): boolean
    local session = sessions[player]
    if not session or not session.model.Parent then
        return false
    end

    player:SetAttribute(FOLLOWER_GONE_ATTRIBUTE, true)
    session.running = false
    if session.blockedConnection then
        session.blockedConnection:Disconnect()
        session.blockedConnection = nil
    end

    session.humanoid.WalkSpeed = 0
    session.humanoid.AutoRotate = false
    session.humanoid.PlatformStand = true
    session.humanoid:Move(Vector3.zero, false)
    if session.walkTrack and session.walkTrack.IsPlaying then
        session.walkTrack:Stop(0.1)
    end
    if session.idleTrack and session.idleTrack.IsPlaying then
        session.idleTrack:Stop(0.1)
    end

    local root = session.root
    root.Anchored = true
    root.AssemblyLinearVelocity = Vector3.zero
    root.AssemblyAngularVelocity = Vector3.zero

    for _, descendant in session.model:GetDescendants() do
        if descendant:IsA("BasePart") then
            descendant.Anchored = true
            descendant.AssemblyLinearVelocity = Vector3.zero
            descendant.AssemblyAngularVelocity = Vector3.zero
        end
    end

    local widthScale = ensureBodyScale(session.humanoid, BODY_WIDTH_SCALE_NAME)
    local depthScale = ensureBodyScale(session.humanoid, BODY_DEPTH_SCALE_NAME)
    local startScale = math.max(widthScale.Value, depthScale.Value, 1)
    local peakScale = 8.5
    local growSteps = 36
    local growStepSeconds = 0.07

    for step = 1, growSteps do
        if not session.model.Parent then
            return false
        end
        local alpha = step / growSteps
        local nextScale = startScale + (peakScale - startScale) * (alpha * alpha)
        widthScale.Value = nextScale
        depthScale.Value = nextScale
        session.model:SetAttribute("FatScale", nextScale)
        if step % 4 == 0 then
            playMunch(session)
        end
        task.wait(growStepSeconds)
    end

    if not session.model.Parent then
        return false
    end

    local joints = collectStretchJoints(session.model, root)
    local stretchSteps = 28
    local stretchStepSeconds = 0.05
    local peakPullStuds = 5.5

    for step = 1, stretchSteps do
        if not session.model.Parent then
            return false
        end
        local alpha = step / stretchSteps
        local eased = alpha * alpha
        local pull = peakPullStuds * eased
        for _, joint in joints do
            if joint.motor.Parent then
                joint.motor.C0 = joint.originalC0 * CFrame.new(joint.pullDirection * pull)
            end
        end
        task.wait(stretchStepSeconds)
    end

    if not session.model.Parent then
        return false
    end

    session.humanoid.BreakJointsOnDeath = false
    local rng = Random.new()
    local explosionOrigin = root.Position
    local effectsAnchor = createExplosionAnchor(explosionOrigin)
    playFatalSceneSound(effectsAnchor, "ExplosionCharge", EXPLOSION_CHARGE_SOUND_ID, 1.7, 0.72)
    task.wait(0.45)

    if not session.model.Parent then
        return false
    end

    local explosion = Instance.new("Explosion")
    explosion.Name = "FattielloExplosion"
    explosion.Position = explosionOrigin
    explosion.BlastRadius = 16
    explosion.BlastPressure = 0
    explosion.DestroyJointRadiusPercent = 0
    explosion.Parent = Workspace

    playFatalSceneSound(effectsAnchor, "ExplosionBlast", EXPLOSION_BLAST_SOUND_ID, 2.4, 0.8)
    playFatalSceneSound(effectsAnchor, "ExplosionDebris", EXPLOSION_DEBRIS_SOUND_ID, 1.8, 0.72)

    -- Release the entire rig on the blast frame so every limb and accessory
    -- flies away together instead of popping off one piece at a time.
    for _, descendant in session.model:GetDescendants() do
        if
            descendant:IsA("WeldConstraint")
            or descendant:IsA("Weld")
            or descendant:IsA("Motor6D")
        then
            descendant:Destroy()
        end
    end

    for _, descendant in session.model:GetDescendants() do
        if descendant:IsA("BasePart") then
            launchExplodedPart(descendant, explosionOrigin, rng)
        end
    end

    if session.humanoid.Health > 0 then
        session.humanoid.Health = 0
    end

    task.delay(4.5, function()
        destroySession(player)
    end)

    return true
end

return table.freeze(PeachesFollowerService)
