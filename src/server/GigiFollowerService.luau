--!strict

local InsertService = game:GetService("InsertService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local DISPLAY_NAME = "GigiDisplay"
local FOLDER_NAME = "GigiFollowers"
local FOLLOWER_NAME = "SmallGigiFollower"
local FOLLOWER_ASSET_ID = 5605550878
local TARGET_HEIGHT = 3.5
local FOLLOW_OFFSET = Vector3.new(-4, 0, 6)
local MOVE_SPEED = 18
local RUN_ANIMATION_DISTANCE = 0.35
local TELEPORT_DISTANCE = 80
local GROUND_RAY_HEIGHT = 60
local GROUND_RAY_DEPTH = 180
local MEMORY_TOUR_RIDING_ATTRIBUTE = "MemoryTourRiding"

type FollowerState = {
    model: Model,
    pivotToBounds: CFrame,
    halfHeight: number,
    runTrack: AnimationTrack?,
    isRunning: boolean,
}

local GigiFollowerService = {}
local initialized = false
local followers: { [Player]: FollowerState } = {}

local function getWorld(): Instance?
    return Workspace:FindFirstChild("World")
end

local function getFolder(): Folder?
    local world = getWorld()
    if not world then
        return nil
    end

    local existing = world:FindFirstChild(FOLDER_NAME)
    if existing and existing:IsA("Folder") then
        return existing
    end
    if existing then
        existing:Destroy()
    end

    local folder = Instance.new("Folder")
    folder.Name = FOLDER_NAME
    folder.Parent = world
    return folder
end

local function getDisplay(): Instance?
    local world = getWorld()
    if not world then
        return nil
    end

    return world:FindFirstChild(DISPLAY_NAME)
end

local function findRunAnimationId(model: Model): string?
    local bestId: string? = nil
    local bestScore = -1
    for _, descendant in model:GetDescendants() do
        if descendant:IsA("Animation") and descendant.AnimationId ~= "" then
            local name = string.lower(descendant.Name)
            local score = 0
            if string.find(name, "run", 1, true) then
                score = 3
            elseif string.find(name, "walk", 1, true) then
                score = 2
            elseif string.find(name, "move", 1, true) then
                score = 1
            end
            if score > bestScore then
                bestId = descendant.AnimationId
                bestScore = score
            end
        end
    end
    return bestId
end

local function sanitizeFollower(model: Model): BasePart?
    local root = model.PrimaryPart
        or model:FindFirstChild("HumanoidRootPart", true) :: BasePart?
        or model:FindFirstChildWhichIsA("BasePart", true)
    local hasRig = model:FindFirstChildWhichIsA("Motor6D", true) ~= nil
        or model:FindFirstChildWhichIsA("Bone", true) ~= nil

    for _, descendant in model:GetDescendants() do
        if
            descendant:IsA("ProximityPrompt")
            or descendant:IsA("LuaSourceContainer")
            or descendant:IsA("Camera")
        then
            descendant:Destroy()
        elseif descendant:IsA("BasePart") then
            descendant.Anchored = not hasRig
            descendant.CanCollide = false
            descendant.CanTouch = false
            descendant.CanQuery = false
            descendant.Massless = true
        elseif descendant:IsA("Humanoid") then
            descendant.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
        end
    end

    if root then
        root.Anchored = true
        model.PrimaryPart = root
    end
    return root
end

local function loadFollowerModel(): (Model?, string?)
    local success, result = pcall(function()
        return InsertService:LoadAsset(FOLLOWER_ASSET_ID)
    end)
    if not success then
        warn(
            string.format(
                "Unable to load Gigi follower asset %d: %s",
                FOLLOWER_ASSET_ID,
                tostring(result)
            )
        )
        return nil, nil
    end

    local container = result :: Model
    local nestedModel = container:FindFirstChildWhichIsA("Model")
    local model = nestedModel or container
    if model ~= container then
        model.Parent = nil
        container:Destroy()
    end

    local runAnimationId = findRunAnimationId(model)
    if not sanitizeFollower(model) then
        model:Destroy()
        warn(string.format("Gigi follower asset %d contains no BasePart", FOLLOWER_ASSET_ID))
        return nil, nil
    end

    model:SetAttribute("SourceAssetId", FOLLOWER_ASSET_ID)
    local _, size = model:GetBoundingBox()
    if size.Y > TARGET_HEIGHT then
        model:ScaleTo(model:GetScale() * TARGET_HEIGHT / size.Y)
    end
    return model, runAnimationId
end

local function loadRunTrack(model: Model, animationId: string?): AnimationTrack?
    if not animationId then
        warn(
            string.format(
                "Gigi follower asset %d has no bundled movement animation",
                FOLLOWER_ASSET_ID
            )
        )
        return nil
    end

    local animator = model:FindFirstChildWhichIsA("Animator", true)
    if not animator then
        local newAnimator = Instance.new("Animator")
        local controller = model:FindFirstChildWhichIsA("AnimationController", true)
        if controller ~= nil then
            newAnimator.Parent = controller
        else
            local newController = Instance.new("AnimationController")
            newController.Name = "GigiAnimationController"
            newController.Parent = model
            newAnimator.Parent = newController
        end
        animator = newAnimator
    end

    local animation = Instance.new("Animation")
    animation.Name = "GigiRunAnimation"
    animation.AnimationId = animationId
    animation.Parent = model
    local success, track = pcall(function()
        return (animator :: Animator):LoadAnimation(animation)
    end)
    if not success then
        warn(string.format("Unable to load Gigi's run animation: %s", tostring(track)))
        return nil
    end

    local runTrack = track :: AnimationTrack
    runTrack.Looped = true
    runTrack.Priority = Enum.AnimationPriority.Movement
    return runTrack
end

local function destroyFollower(player: Player)
    local state = followers[player]
    followers[player] = nil
    if state and state.runTrack and state.runTrack.IsPlaying then
        state.runTrack:Stop(0.1)
    end
    if state and state.model.Parent then
        state.model:Destroy()
    end
end

local function getRoot(player: Player): BasePart?
    local character = player.Character
    local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
    if root and root:IsA("BasePart") then
        return root
    end
    return nil
end

local function desiredBounds(player: Player, state: FollowerState): CFrame?
    local root = getRoot(player)
    if not root then
        return nil
    end

    local target = root.CFrame:PointToWorldSpace(FOLLOW_OFFSET)
    local raycastParams = RaycastParams.new()
    raycastParams.FilterType = Enum.RaycastFilterType.Exclude
    local excluded: { Instance } = { state.model }
    local character = player.Character
    if character then
        table.insert(excluded, character)
    end
    raycastParams.FilterDescendantsInstances = excluded

    local rayOrigin = target + Vector3.new(0, GROUND_RAY_HEIGHT, 0)
    local result = Workspace:Raycast(rayOrigin, Vector3.new(0, -GROUND_RAY_DEPTH, 0), raycastParams)
    local groundY = if result then result.Position.Y else root.Position.Y - state.halfHeight
    local position = Vector3.new(target.X, groundY + state.halfHeight, target.Z)
    local lookTarget = Vector3.new(root.Position.X, position.Y, root.Position.Z)
    if (lookTarget - position).Magnitude < 0.01 then
        lookTarget = position + root.CFrame.LookVector
    end

    return CFrame.lookAt(position, lookTarget)
end

local function updateFollower(player: Player, state: FollowerState, deltaTime: number)
    if not state.model.Parent then
        followers[player] = nil
        return
    end
    if player:GetAttribute(MEMORY_TOUR_RIDING_ATTRIBUTE) == true then
        if state.runTrack and state.runTrack.IsPlaying then
            state.runTrack:Stop(0.15)
        end
        state.isRunning = false
        return
    end

    local targetBounds = desiredBounds(player, state)
    if not targetBounds then
        return
    end

    local currentBounds = state.model:GetBoundingBox()
    local distance = (targetBounds.Position - currentBounds.Position).Magnitude
    local isRunning = distance > RUN_ANIMATION_DISTANCE and distance < TELEPORT_DISTANCE
    if isRunning ~= state.isRunning then
        state.isRunning = isRunning
        if state.runTrack then
            if isRunning then
                state.runTrack:Play(0.15)
            else
                state.runTrack:Stop(0.2)
            end
        end
    end
    local nextBounds: CFrame
    if distance >= TELEPORT_DISTANCE then
        nextBounds = targetBounds
    else
        local alpha = if distance > 0 then math.min(1, MOVE_SPEED * deltaTime / distance) else 1
        nextBounds = currentBounds:Lerp(targetBounds, alpha)
    end

    state.model:PivotTo(nextBounds * state.pivotToBounds:Inverse())
end

function GigiFollowerService.initialize()
    if initialized then
        return
    end
    initialized = true

    Players.PlayerRemoving:Connect(destroyFollower)
    RunService.Heartbeat:Connect(function(deltaTime: number)
        for player, state in followers do
            updateFollower(player, state, deltaTime)
        end
    end)
end

function GigiFollowerService.replaceStatueWithFollower(player: Player): boolean
    GigiFollowerService.initialize()

    if followers[player] then
        return true
    end

    local display = getDisplay()
    local folder = getFolder()
    if not folder then
        return false
    end

    local follower, runAnimationId = loadFollowerModel()
    if not follower then
        return false
    end
    follower.Name = string.format("%s_%s", FOLLOWER_NAME, player.Name)
    follower:SetAttribute("OwnerUserId", player.UserId)
    follower.Parent = folder

    local pivot = follower:GetPivot()
    local bounds, size = follower:GetBoundingBox()
    local state: FollowerState = {
        model = follower,
        pivotToBounds = pivot:ToObjectSpace(bounds),
        halfHeight = size.Y / 2,
        runTrack = loadRunTrack(follower, runAnimationId),
        isRunning = false,
    }
    followers[player] = state

    local targetBounds = desiredBounds(player, state)
    if targetBounds then
        follower:PivotTo(targetBounds * state.pivotToBounds:Inverse())
    end

    if display then
        display:Destroy()
    end
    return true
end

return table.freeze(GigiFollowerService)
