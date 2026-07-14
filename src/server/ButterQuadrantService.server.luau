--!strict

local InsertService = game:GetService("InsertService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local ButterCountService = require(script.Parent.ButterCountService)
local SectionBarrierService = require(script.Parent.SectionBarrierService)

local ASSET_ID = 122862664918934
local FOLDER_NAME = "ButterQuadrant"
local SQUISH_SOUND = "rbxassetid://87295773843957"
local PREVIOUS_BUTTER_SCALE = 0.2
local QUANTITY_MULTIPLIER_PER_AXIS = 2
local QUANTITY_MULTIPLIER = QUANTITY_MULTIPLIER_PER_AXIS ^ 2
local BUTTER_SCALE = PREVIOUS_BUTTER_SCALE / QUANTITY_MULTIPLIER_PER_AXIS
local UNDERLAY_THICKNESS = 0.5
local UNDERLAY_CENTER_OFFSET = 0.2
local BUTTER_BOTTOM_OFFSET = UNDERLAY_CENTER_OFFSET + UNDERLAY_THICKNESS / 2 + 0.03
local LAYOUT_VERSION = 6
local SOUND_VOICES = 6
local PREVIOUS_SECTION_SEALED_ATTRIBUTE = "PreviousSectionSealed"
local NEXT_SECTION_UNLOCKED_ATTRIBUTE = "NextSectionUnlocked"

local random = Random.new(1228626649)
local activeSquishes: { [BasePart]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local playerCells: { [Player]: string } = setmetatable({}, { __mode = "k" }) :: any
local lastPlayerSound: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
local lastPlayerBounce: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
local visitedButters: { [Player]: { [string]: boolean } } = setmetatable({}, { __mode = "k" }) :: any
local interactionConnection: RBXScriptConnection? = nil
local unloaded = false

ButterCountService.initialize()
SectionBarrierService.initialize()

local function animateSquish(butter: BasePart, strength: number)
    if activeSquishes[butter] then
        return
    end
    activeSquishes[butter] = true

    local baseSize = butter.Size
    local baseCFrame = butter.CFrame
    local startTime = os.clock()
    local duration = 0.9

    task.spawn(function()
        while butter.Parent and os.clock() - startTime < duration do
            local elapsed = os.clock() - startTime
            local decay = math.exp(-4.2 * elapsed)
            local wave = math.sin(elapsed * 30)
            local scaleY = math.clamp(1 - wave * 0.55 * strength * decay, 0.35, 1.3)
            local spread = 1 + (1 - scaleY) * 0.35
            local newSize =
                Vector3.new(baseSize.X * spread, baseSize.Y * scaleY, baseSize.Z * spread)
            local wobble = wave * math.rad(8) * strength * decay

            butter.Size = newSize
            butter.CFrame = baseCFrame
                * CFrame.new(0, (newSize.Y - baseSize.Y) / 2, 0)
                * CFrame.Angles(wobble, 0, -wobble * 0.7)
            RunService.Heartbeat:Wait()
        end

        if butter.Parent then
            butter.Size = baseSize
            butter.CFrame = baseCFrame
        end
        activeSquishes[butter] = nil
    end)
end

local function loadCleanTemplate(): MeshPart?
    local success, result = pcall(function()
        return InsertService:LoadAsset(ASSET_ID)
    end)
    if not success then
        warn(string.format("Unable to load butter asset %d: %s", ASSET_ID, tostring(result)))
        return nil
    end

    local container = result :: Model
    for _, descendant in container:GetDescendants() do
        if descendant:IsA("LuaSourceContainer") or descendant:IsA("Camera") then
            descendant:Destroy()
        end
    end

    local source = container:FindFirstChild("Butter", true)
    if not source or not source:IsA("MeshPart") then
        container:Destroy()
        warn("Butter asset did not contain the expected MeshPart")
        return nil
    end

    local template = source:Clone()
    template:ClearAllChildren()
    container:Destroy()
    return template
end

local function createFloorParts(
    folder: Folder,
    grass: BasePart,
    quadrantSize: number,
    smallSize: Vector3
): Part
    local underlay = Instance.new("Part")
    underlay.Name = "ButterUnderlay"
    underlay.Size = Vector3.new(quadrantSize, UNDERLAY_THICKNESS, quadrantSize)
    underlay.CFrame = grass.CFrame
        * CFrame.new(quadrantSize / 2, grass.Size.Y / 2 + UNDERLAY_CENTER_OFFSET, quadrantSize / 2)
    underlay.Anchored = true
    underlay.CanCollide = false
    underlay.CanTouch = false
    underlay.CanQuery = false
    underlay.Material = Enum.Material.SmoothPlastic
    underlay.Color = Color3.fromRGB(255, 211, 72)
    underlay.CastShadow = false
    underlay.Parent = folder

    local collisionFloor = Instance.new("Part")
    collisionFloor.Name = "ButterCollisionFloor"
    collisionFloor.Size = Vector3.new(quadrantSize, 0.5, quadrantSize)
    collisionFloor.CFrame = grass.CFrame
        * CFrame.new(
            quadrantSize / 2,
            grass.Size.Y / 2 + BUTTER_BOTTOM_OFFSET + smallSize.Y - collisionFloor.Size.Y / 2,
            quadrantSize / 2
        )
    collisionFloor.Anchored = true
    collisionFloor.CanCollide = true
    collisionFloor.CanTouch = false
    collisionFloor.CanQuery = true
    collisionFloor.Transparency = 1
    collisionFloor.CastShadow = false
    collisionFloor:SetAttribute("ButterCollisionFloor", true)
    collisionFloor.Parent = folder

    for index = 1, SOUND_VOICES do
        local sound = Instance.new("Sound")
        sound.Name = string.format("ButterSquishSound_%d", index)
        sound.SoundId = SQUISH_SOUND
        sound.Volume = 1.8
        sound.PlaybackSpeed = 1
        sound.RollOffMinDistance = 5
        sound.RollOffMaxDistance = 70
        sound.Parent = collisionFloor
    end

    return collisionFloor
end

local function populateQuadrant(world: Instance): Folder?
    local grass = world:FindFirstChild("Grassplate", true)
    if not grass or not grass:IsA("BasePart") then
        warn("World.Grassplate is required to populate the butter quadrant")
        return nil
    end

    local template = loadCleanTemplate()
    if not template then
        return nil
    end

    local folder = Instance.new("Folder")
    folder.Name = FOLDER_NAME
    folder:SetAttribute("SourceAssetId", ASSET_ID)
    folder:SetAttribute("Quadrant", "PositiveXPositiveZ")
    folder:SetAttribute("Layout", "TinyFullSquishFloor")
    folder:SetAttribute("LayoutVersion", LAYOUT_VERSION)
    folder:SetAttribute("ScaleFromOriginalAsset", BUTTER_SCALE)
    folder:SetAttribute("QuantityMultiplier", QUANTITY_MULTIPLIER)
    folder.Parent = world

    local quadrantSize = math.min(grass.Size.X, grass.Size.Z) / 2
    local assetSize = Vector3.new(34, 5, 22.83333396911621)
    local previousSize = assetSize * PREVIOUS_BUTTER_SCALE
    local smallSize = assetSize * BUTTER_SCALE
    local columns = math.ceil(quadrantSize / previousSize.X) * QUANTITY_MULTIPLIER_PER_AXIS
    local rows = math.ceil(quadrantSize / previousSize.Z) * QUANTITY_MULTIPLIER_PER_AXIS
    local cellX = quadrantSize / columns
    local cellZ = quadrantSize / rows
    createFloorParts(folder, grass, quadrantSize, smallSize)

    for row = 1, rows do
        for column = 1, columns do
            local butter = template:Clone()
            butter.Name = string.format("ButterSquish_%02d_%02d", row, column)
            butter.Size = smallSize
            butter.Anchored = true
            butter.CanCollide = false
            butter.CanTouch = false
            butter.CanQuery = false
            butter.CastShadow = false
            butter:SetAttribute("ButterSquish", true)
            butter:SetAttribute("GridRow", row)
            butter:SetAttribute("GridColumn", column)
            butter:SetAttribute("SourceAssetId", ASSET_ID)

            local localX = (column - 0.5) * cellX
            local localZ = (row - 0.5) * cellZ
            local localY = grass.Size.Y / 2 + BUTTER_BOTTOM_OFFSET + smallSize.Y / 2
            local turn = if random:NextNumber() > 0.5 then math.pi else 0
            butter.CFrame = grass.CFrame
                * CFrame.new(localX, localY, localZ)
                * CFrame.Angles(0, turn, 0)
            butter.Parent = folder
        end
    end

    template:Destroy()
    return folder
end

local function unloadButterQuadrant()
    if unloaded then
        return
    end
    unloaded = true

    if interactionConnection then
        interactionConnection:Disconnect()
        interactionConnection = nil
    end

    local world = workspace:FindFirstChild("World")
    local folder = if world then world:FindFirstChild(FOLDER_NAME) else nil
    if folder then
        folder:Destroy()
    end

    table.clear(activeSquishes)
    table.clear(playerCells)
    table.clear(lastPlayerSound)
    table.clear(lastPlayerBounce)
    table.clear(visitedButters)
end

if workspace:GetAttribute(PREVIOUS_SECTION_SEALED_ATTRIBUTE) == true then
    unloadButterQuadrant()
    return
end

local world = workspace:WaitForChild("World")
local leftoverDonuts = world:FindFirstChild("DonutQuadrant")
if leftoverDonuts then
    leftoverDonuts:Destroy()
end
local grass = world:FindFirstChild("Grassplate", true)
assert(grass and grass:IsA("BasePart"), "World.Grassplate is required for the butter floor")

local existingFolder = world:FindFirstChild(FOLDER_NAME)
local butterFolder: Folder?
if
    existingFolder
    and existingFolder:IsA("Folder")
    and existingFolder:GetAttribute("LayoutVersion") == LAYOUT_VERSION
then
    butterFolder = existingFolder
else
    if existingFolder then
        existingFolder:Destroy()
    end
    butterFolder = populateQuadrant(world)
end

if not butterFolder then
    return
end

workspace:GetAttributeChangedSignal(PREVIOUS_SECTION_SEALED_ATTRIBUTE):Connect(function()
    if workspace:GetAttribute(PREVIOUS_SECTION_SEALED_ATTRIBUTE) == true then
        unloadButterQuadrant()
    end
end)

local collisionFloor = butterFolder:FindFirstChild("ButterCollisionFloor")
if not collisionFloor or not collisionFloor:IsA("BasePart") then
    warn("Butter floor collision object is missing")
    return
end

local sounds: { Sound } = {}
for _, child in collisionFloor:GetChildren() do
    if child:IsA("Sound") and string.match(child.Name, "^ButterSquishSound_") then
        table.insert(sounds, child)
    end
end
if #sounds == 0 then
    warn("Butter floor sound pool is missing")
    return
end
local nextSoundVoice = 1

local grid: { [number]: { [number]: BasePart } } = {}
local maxRow = 0
local maxColumn = 0
for _, child in butterFolder:GetChildren() do
    if child:IsA("BasePart") and child:GetAttribute("ButterSquish") == true then
        local row = child:GetAttribute("GridRow")
        local column = child:GetAttribute("GridColumn")
        if typeof(row) == "number" and typeof(column) == "number" then
            grid[row] = grid[row] or {}
            grid[row][column] = child
            maxRow = math.max(maxRow, row)
            maxColumn = math.max(maxColumn, column)
        end
    end
end

local function triggerSquishCluster(row: number, column: number): BasePart?
    local firstRow = math.clamp(row - 1, 1, math.max(1, maxRow - 2))
    local firstColumn = math.clamp(column - 1, 1, math.max(1, maxColumn - 2))

    for nearbyRow = firstRow, math.min(firstRow + 2, maxRow) do
        local rowData = grid[nearbyRow]
        if not rowData then
            continue
        end

        for nearbyColumn = firstColumn, math.min(firstColumn + 2, maxColumn) do
            local nearbyButter = rowData[nearbyColumn]
            if nearbyButter then
                animateSquish(nearbyButter, 1)
            end
        end
    end

    local rowData = grid[row]
    return if rowData then rowData[column] else nil
end

local quadrantSize = math.min(grass.Size.X, grass.Size.Z) / 2
local cellX = quadrantSize / maxColumn
local cellZ = quadrantSize / maxRow
local collisionFloorLocalPosition = grass.CFrame:PointToObjectSpace(collisionFloor.Position)
local floorLocalY = collisionFloorLocalPosition.Y + collisionFloor.Size.Y / 2
local accumulated = 0

local function maybeSealWhenEnteringNextQuadrant(localPosition: Vector3)
    if workspace:GetAttribute(PREVIOUS_SECTION_SEALED_ATTRIBUTE) == true then
        return
    end
    if workspace:GetAttribute(NEXT_SECTION_UNLOCKED_ATTRIBUTE) ~= true then
        return
    end

    local enteredNext = localPosition.X >= 0
        and localPosition.X <= quadrantSize
        and localPosition.Z <= 0
        and localPosition.Z >= -quadrantSize

    if enteredNext then
        SectionBarrierService.sealPreviousSection()
    end
end

interactionConnection = RunService.Heartbeat:Connect(function(deltaTime)
    if unloaded then
        return
    end

    accumulated += deltaTime
    if accumulated < 0.08 then
        return
    end
    accumulated = 0

    for _, player in Players:GetPlayers() do
        local character = player.Character
        local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
        if not root or not root:IsA("BasePart") then
            continue
        end

        local localPosition = grass.CFrame:PointToObjectSpace(root.Position)
        maybeSealWhenEnteringNextQuadrant(localPosition)

        local inside = localPosition.X >= 0
            and localPosition.X <= quadrantSize
            and localPosition.Z >= 0
            and localPosition.Z <= quadrantSize
            and localPosition.Y >= floorLocalY
            and localPosition.Y <= floorLocalY + 6

        if not inside then
            playerCells[player] = nil
            continue
        end

        local column = math.clamp(math.floor(localPosition.X / cellX) + 1, 1, maxColumn)
        local row = math.clamp(math.floor(localPosition.Z / cellZ) + 1, 1, maxRow)
        local cellKey = string.format("%d:%d", row, column)
        if playerCells[player] == cellKey then
            continue
        end
        playerCells[player] = cellKey

        local steppedButter = triggerSquishCluster(row, column)
        local now = os.clock()
        if steppedButter then
            local visited = visitedButters[player]
            if not visited then
                visited = {}
                visitedButters[player] = visited
            end

            if not visited[cellKey] then
                visited[cellKey] = true
                ButterCountService.add(player, 1)
            end
        end

        if now - (lastPlayerBounce[player] or 0) >= 0.45 then
            lastPlayerBounce[player] = now
            root:ApplyImpulse(grass.CFrame.UpVector * root.AssemblyMass * 14)
        end

        if steppedButter and now - (lastPlayerSound[player] or 0) >= 0.12 then
            lastPlayerSound[player] = now
            local sound = sounds[nextSoundVoice]
            nextSoundVoice = (nextSoundVoice % #sounds) + 1
            sound.Parent = steppedButter
            sound.Volume = random:NextNumber(1.5, 2.1)
            sound.PlaybackSpeed = random:NextNumber(0.88, 1.12)
            sound.TimePosition = 0
            sound:Play()
        end
    end
end)

Players.PlayerRemoving:Connect(function(player)
    playerCells[player] = nil
    lastPlayerSound[player] = nil
    lastPlayerBounce[player] = nil
    visitedButters[player] = nil
end)
