--!strict

local InsertService = game:GetService("InsertService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local ASSET_ID = 7074325824
local BUTTER_ASSET_ID = 122862664918934
local TEMPLATE_NAME = "BathTubTemplate"
local BUTTER_TEMPLATE_NAME = "ButterMiniTemplate"
local FOLLOW_SPEED = 7
local BUTTERS_PER_REWARD = 1
local MINIS_PER_LAYER = 60

type TubState = {
    model: Model,
    size: Vector3,
    pivotToBounds: CFrame,
    phase: number,
    fillFolder: Folder,
    fillCount: number,
    countConnection: RBXScriptConnection?,
}

local candidateOffsets = {
    Vector3.new(7, 5, 10),
    Vector3.new(-7, 5, 10),
    Vector3.new(10, 7, 1),
    Vector3.new(-10, 7, 1),
    Vector3.new(0, 11, 8),
}

local followerFolder = workspace:FindFirstChild("PlayerTubs")
if not followerFolder then
    followerFolder = Instance.new("Folder")
    followerFolder.Name = "PlayerTubs"
    followerFolder.Parent = workspace
end

local function sanitize(model: Model)
    for _, descendant in model:GetDescendants() do
        if descendant:IsA("LuaSourceContainer") or descendant:IsA("Camera") then
            descendant:Destroy()
        elseif descendant:IsA("BasePart") then
            descendant.Anchored = true
            descendant.CanCollide = false
            descendant.CanTouch = false
            descendant.CanQuery = false
            descendant.Massless = true
        end
    end
end

local function getTemplate(): Model?
    local existing = ServerStorage:FindFirstChild(TEMPLATE_NAME)
    if existing and existing:IsA("Model") then
        sanitize(existing)
        return existing
    end

    local success, result = pcall(function()
        return InsertService:LoadAsset(ASSET_ID)
    end)
    if not success then
        warn(string.format("Unable to load bathtub asset %d: %s", ASSET_ID, tostring(result)))
        return nil
    end

    local template = result :: Model
    template.Name = TEMPLATE_NAME
    template:SetAttribute("SourceAssetId", ASSET_ID)
    sanitize(template)
    template.Parent = ServerStorage
    return template
end

local function getButterTemplate(): MeshPart?
    local existing = ServerStorage:FindFirstChild(BUTTER_TEMPLATE_NAME)
    if existing and existing:IsA("MeshPart") then
        return existing
    end

    local world = workspace:FindFirstChild("World")
    local butterFolder = if world then world:FindFirstChild("ButterQuadrant") else nil
    local source = if butterFolder
        then butterFolder:FindFirstChildWhichIsA("MeshPart", true)
        else nil

    if not source then
        local success, result = pcall(function()
            return InsertService:LoadAsset(BUTTER_ASSET_ID)
        end)
        if not success then
            warn(
                string.format(
                    "Unable to load mini butter asset %d: %s",
                    BUTTER_ASSET_ID,
                    tostring(result)
                )
            )
            return nil
        end

        local container = result :: Model
        for _, descendant in container:GetDescendants() do
            if descendant:IsA("LuaSourceContainer") or descendant:IsA("Camera") then
                descendant:Destroy()
            end
        end
        source = container:FindFirstChild("Butter", true)
        if not source or not source:IsA("MeshPart") then
            container:Destroy()
            warn("Butter asset did not contain the expected MeshPart")
            return nil
        end

        local cleanSource = source:Clone()
        container:Destroy()
        source = cleanSource
    else
        source = source:Clone()
    end

    source:ClearAllChildren()
    source.Name = BUTTER_TEMPLATE_NAME
    source.Size = Vector3.new(0.55, 0.18, 0.34)
    source.Anchored = true
    source.CanCollide = false
    source.CanTouch = false
    source.CanQuery = false
    source.CastShadow = false
    source:SetAttribute("SourceAssetId", BUTTER_ASSET_ID)
    source.Parent = ServerStorage
    return source
end

local template = getTemplate()
local butterTemplate = getButterTemplate()
if not template or not butterTemplate then
    return
end

local states: { [Player]: TubState } = {}

local function getUprightCharacterFrame(root: BasePart): CFrame
    local look = root.CFrame.LookVector
    local flatLook = Vector3.new(look.X, 0, look.Z)
    if flatLook.Magnitude < 0.01 then
        flatLook = Vector3.new(0, 0, -1)
    end
    return CFrame.lookAt(root.Position, root.Position + flatLook.Unit)
end

local function isPositionClear(
    state: TubState,
    character: Model,
    root: BasePart,
    desiredBounds: CFrame
): boolean
    local overlapParams = OverlapParams.new()
    overlapParams.FilterType = Enum.RaycastFilterType.Exclude
    overlapParams.FilterDescendantsInstances = { character, state.model }
    overlapParams.MaxParts = 1

    if #workspace:GetPartBoundsInBox(desiredBounds, state.size * 0.9, overlapParams) > 0 then
        return false
    end

    local raycastParams = RaycastParams.new()
    raycastParams.FilterType = Enum.RaycastFilterType.Exclude
    raycastParams.FilterDescendantsInstances = { character, state.model }
    raycastParams.IgnoreWater = true

    local direction = desiredBounds.Position - root.Position
    return workspace:Raycast(root.Position, direction, raycastParams) == nil
end

local function findTarget(state: TubState, character: Model, root: BasePart, now: number): CFrame
    local characterFrame = getUprightCharacterFrame(root)
    local bob = math.sin(now * 2.2 + state.phase) * 0.55

    for _, offset in candidateOffsets do
        local desiredBounds = characterFrame * CFrame.new(offset.X, offset.Y + bob, offset.Z)
        if isPositionClear(state, character, root, desiredBounds) then
            return desiredBounds * state.pivotToBounds:Inverse()
        end
    end

    local emergencyBounds = characterFrame * CFrame.new(0, 14 + bob, 5)
    return emergencyBounds * state.pivotToBounds:Inverse()
end

local function placeMiniButter(state: TubState, index: number)
    local zeroBased = index - 1
    local withinLayer = zeroBased % MINIS_PER_LAYER
    local layer = math.floor(zeroBased / MINIS_PER_LAYER)
    local column = withinLayer % 10
    local row = math.floor(withinLayer / 10)

    local localX = (column - 4.5) * 0.58
    local localZ = (row - 2.5) * 0.48
    local localY = -state.size.Y / 2 + 0.75 + layer * 0.2
    local boundsFrame = state.model:GetPivot() * state.pivotToBounds

    local mini = butterTemplate:Clone()
    mini.Name = string.format("MiniButter_%03d", index)
    mini.CFrame = boundsFrame
        * CFrame.new(localX, localY, localZ)
        * CFrame.Angles(0, math.rad((index * 137) % 360), 0)
    mini.Parent = state.fillFolder
end

local function updateButterFill(state: TubState, butterCount: number)
    local targetCount = math.max(0, math.floor(butterCount / BUTTERS_PER_REWARD))

    while state.fillCount < targetCount do
        state.fillCount += 1
        placeMiniButter(state, state.fillCount)
    end

    while state.fillCount > targetCount do
        local mini =
            state.fillFolder:FindFirstChild(string.format("MiniButter_%03d", state.fillCount))
        if mini then
            mini:Destroy()
        end
        state.fillCount -= 1
    end
end

local function addFollower(player: Player)
    if states[player] then
        return
    end

    local model = template:Clone()
    model.Name = string.format("%s_BathTub", player.Name)
    model:SetAttribute("FollowingUserId", player.UserId)
    model.Parent = followerFolder

    local fillFolder = Instance.new("Folder")
    fillFolder.Name = "ButterFill"
    fillFolder.Parent = model

    local bounds = model:GetBoundingBox()
    local size = select(2, model:GetBoundingBox())
    local pivotToBounds = model:GetPivot():ToObjectSpace(bounds)
    states[player] = {
        model = model,
        size = size,
        pivotToBounds = pivotToBounds,
        phase = (player.UserId % 100) / 10,
        fillFolder = fillFolder,
        fillCount = 0,
        countConnection = nil,
    }

    local state = states[player]
    state.countConnection = player:GetAttributeChangedSignal("ButterCount"):Connect(function()
        local count = player:GetAttribute("ButterCount")
        updateButterFill(state, if typeof(count) == "number" then count else 0)
    end)
    local currentCount = player:GetAttribute("ButterCount")
    updateButterFill(state, if typeof(currentCount) == "number" then currentCount else 0)

    local character = player.Character
    local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
    if root and root:IsA("BasePart") then
        model:PivotTo(findTarget(states[player], character :: Model, root, os.clock()))
    end
end

local function removeFollower(player: Player)
    local state = states[player]
    if state then
        if state.countConnection then
            state.countConnection:Disconnect()
        end
        state.model:Destroy()
        states[player] = nil
    end
end

for _, player in Players:GetPlayers() do
    addFollower(player)
end
Players.PlayerAdded:Connect(addFollower)
Players.PlayerRemoving:Connect(removeFollower)

RunService.Heartbeat:Connect(function(deltaTime)
    local alpha = 1 - math.exp(-FOLLOW_SPEED * deltaTime)
    local now = os.clock()

    for player, state in states do
        local character = player.Character
        local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
        local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
        if
            not character
            or not humanoid
            or humanoid.Health <= 0
            or not root
            or not root:IsA("BasePart")
        then
            continue
        end

        local target = findTarget(state, character, root, now)
        state.model:PivotTo(state.model:GetPivot():Lerp(target, alpha))
    end
end)
