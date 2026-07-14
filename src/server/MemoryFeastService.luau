--!strict

local AssetService = game:GetService("AssetService")
local InsertService = game:GetService("InsertService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))
local GigiDialogue = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GigiDialogue"))

local OVEN_ASSET_ID = 8734935713
local DINING_TABLE_ASSET_ID = 1550118355
local MEAT_ASSET_ID = 9006495817
local REQUEST_COOLDOWN_SECONDS = 5
local MEMORY_TOUR_RIDING_ATTRIBUTE = "MemoryTourRiding"

local MemoryFeastService = {}
local initialized = false
local busy: { [Player]: boolean } = {}
local lastRequest: { [Player]: number } = {}
local ovenTemplate: Model? = nil
local tableTemplate: Model? = nil
local meatTemplate: Model? = nil

local function sanitize(model: Model)
    for _, descendant in model:GetDescendants() do
        if
            descendant:IsA("LuaSourceContainer")
            or descendant:IsA("Camera")
            or descendant:IsA("ProximityPrompt")
        then
            descendant:Destroy()
        elseif descendant:IsA("BasePart") then
            descendant.Anchored = true
            descendant.CanCollide = false
            descendant.CanTouch = false
            descendant.CanQuery = false
        end
    end
end

local function fallbackModel(kind: string): Model
    local model = Instance.new("Model")
    model.Name = kind
    local item = Instance.new("Part")
    item.Name = if kind == "Meat" then "Meat" else kind
    item.Size = if kind == "Oven"
        then Vector3.new(24, 20, 18)
        elseif kind == "DiningTable" then Vector3.new(32, 4, 18)
        else Vector3.new(4, 2, 6)
    item.Color = if kind == "Meat"
        then Color3.fromRGB(145, 48, 48)
        elseif kind == "Oven" then Color3.fromRGB(70, 70, 76)
        else Color3.fromRGB(110, 70, 45)
    item.Material = if kind == "Oven" then Enum.Material.Metal else Enum.Material.SmoothPlastic
    item.Anchored = true
    item.Parent = model
    model.PrimaryPart = item
    return model
end

local function loadTemplate(assetId: number, kind: string): Model
    local success, result = pcall(function()
        return AssetService:LoadAssetAsync(assetId)
    end)
    if not success then
        success, result = pcall(function()
            return InsertService:LoadAsset(assetId)
        end)
    end
    if not success or not result or not result:IsA("Model") then
        warn(string.format("Unable to load %s asset %d; using fallback", kind, assetId))
        return fallbackModel(kind)
    end

    local model = result :: Model
    model.Name = kind
    model:SetAttribute("SourceAssetId", assetId)
    sanitize(model)
    model.Parent = nil
    return model
end

local function ensureTemplates()
    if not ovenTemplate then
        ovenTemplate = loadTemplate(OVEN_ASSET_ID, "Oven")
    end
    if not tableTemplate then
        tableTemplate = loadTemplate(DINING_TABLE_ASSET_ID, "DiningTable")
    end
    if not meatTemplate then
        meatTemplate = loadTemplate(MEAT_ASSET_ID, "Meat")
    end
end

local function findFollower(world: Instance, folderName: string, player: Player): Model?
    local folder = world:FindFirstChild(folderName)
    if not folder then
        return nil
    end
    for _, child in folder:GetChildren() do
        if child:IsA("Model") and child:GetAttribute("OwnerUserId") == player.UserId then
            return child
        end
    end
    return nil
end

local function placeOnGrass(
    model: Model,
    grass: BasePart,
    localX: number,
    localZ: number,
    yaw: number
)
    local pivot = model:GetPivot()
    local bounds, size = model:GetBoundingBox()
    local pivotToBounds = pivot:ToObjectSpace(bounds)
    local targetBounds = grass.CFrame
        * CFrame.new(localX, grass.Size.Y / 2 + size.Y / 2 + 0.6, localZ)
        * CFrame.Angles(0, yaw, 0)
    model:PivotTo(targetBounds * pivotToBounds:Inverse())
end

local function cameraMarker(parent: Instance, name: string, cframe: CFrame): Part
    local marker = Instance.new("Part")
    marker.Name = name
    marker.Size = Vector3.one
    marker.CFrame = cframe
    marker.Anchored = true
    marker.CanCollide = false
    marker.CanTouch = false
    marker.CanQuery = false
    marker.Transparency = 1
    marker.Parent = parent
    return marker
end

local function animateFall(model: Model, startCFrame: CFrame, endCFrame: CFrame)
    model:PivotTo(startCFrame)
    local value = Instance.new("CFrameValue")
    value.Value = startCFrame
    local connection = value:GetPropertyChangedSignal("Value"):Connect(function()
        if model.Parent then
            model:PivotTo(value.Value)
        end
    end)

    local rise = TweenService:Create(
        value,
        TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
        { Value = endCFrame * CFrame.new(0, 14, 0) }
    )
    rise:Play()
    rise.Completed:Wait()
    local fall = TweenService:Create(
        value,
        TweenInfo.new(1.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
        { Value = endCFrame }
    )
    fall:Play()
    fall.Completed:Wait()
    connection:Disconnect()
    value:Destroy()
end

local function createMeatTool(player: Player, dogName: string, reaction: string): Tool
    local tool = Instance.new("Tool")
    tool.Name = dogName
    tool.ToolTip = "Eat " .. dogName
    tool.CanBeDropped = false
    tool.RequiresHandle = true

    local template = meatTemplate
    local source = if template then template:FindFirstChildWhichIsA("BasePart", true) else nil
    local handle: BasePart
    if source then
        handle = source:Clone()
    else
        local fallback = Instance.new("Part")
        fallback.Size = Vector3.new(4, 2, 6)
        fallback.Color = Color3.fromRGB(145, 48, 48)
        handle = fallback
    end
    handle.Name = "Handle"
    handle.Anchored = false
    handle.CanCollide = false
    handle.CanTouch = false
    handle.CanQuery = false
    handle.Massless = true
    handle.Parent = tool

    local consumed = false
    tool.Activated:Connect(function()
        if consumed or tool.Parent ~= player.Character then
            return
        end
        consumed = true
        Remotes.get().MemoryMeatReaction:FireClient(player, reaction)
        tool:Destroy()
    end)
    return tool
end

local function playerNearFinale(player: Player, world: Instance, quadrantSize: number): boolean
    local character = player.Character
    local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
    local finale = world:FindFirstChild("BirthdayFinale")
    local board = if finale then finale:FindFirstChild("FinalMessageBoard") else nil
    return root ~= nil
        and root:IsA("BasePart")
        and board ~= nil
        and board:IsA("BasePart")
        and (root.Position - board.Position).Magnitude <= quadrantSize * 0.6
end

local function runFeast(player: Player)
    ensureTemplates()
    local world = workspace:WaitForChild("World")
    local grass = world:FindFirstChild("Grassplate", true)
    if not grass or not grass:IsA("BasePart") then
        busy[player] = nil
        return
    end

    local quadrantSize = math.min(grass.Size.X, grass.Size.Z) / 2
    if not playerNearFinale(player, world, quadrantSize) then
        busy[player] = nil
        return
    end

    local oldScene = world:FindFirstChild("MemoryFeast_" .. player.UserId)
    if oldScene then
        oldScene:Destroy()
    end
    local scene = Instance.new("Folder")
    scene.Name = "MemoryFeast_" .. player.UserId
    scene.Parent = world

    local oven = (ovenTemplate :: Model):Clone()
    oven.Name = "Oven"
    oven.Parent = scene
    placeOnGrass(oven, grass, -quadrantSize * 0.24, quadrantSize * 0.68, 0)

    local diningTable = (tableTemplate :: Model):Clone()
    diningTable.Name = "DiningTable"
    diningTable.Parent = scene
    placeOnGrass(diningTable, grass, -quadrantSize * 0.75, quadrantSize * 0.78, 0)

    local ovenBounds, ovenSize = oven:GetBoundingBox()
    local cameraPosition = ovenBounds.Position
        + grass.CFrame.LookVector * math.max(30, ovenSize.Z * 1.5)
        + grass.CFrame.UpVector * math.max(12, ovenSize.Y * 0.35)
    cameraMarker(scene, "OvenCamera", CFrame.lookAt(cameraPosition, ovenBounds.Position))

    player:SetAttribute(MEMORY_TOUR_RIDING_ATTRIBUTE, true)
    local rambo = findFollower(world, "RamboFollowers", player)
    local gigi = findFollower(world, "GigiFollowers", player)
    local dogs: { Model } = {}
    if rambo then
        table.insert(dogs, rambo)
    end
    if gigi then
        table.insert(dogs, gigi)
    end

    local remotes = Remotes.get()
    remotes.MemoryFinaleFeastCinematic:FireClient(player, "oven", scene)
    for index, dog in dogs do
        dog.Parent = scene
        local side = if index == 1 then -1 else 1
        local start = CFrame.new(
            ovenBounds.Position
                + grass.CFrame.RightVector * side * 9
                + grass.CFrame.LookVector * 10
                + grass.CFrame.UpVector * 5
        )
        local finish =
            CFrame.new(ovenBounds.Position + grass.CFrame.UpVector * (-ovenSize.Y * 0.25))
        task.spawn(function()
            animateFall(dog, start, finish)
        end)
    end

    task.wait(4.5)
    for _, dog in dogs do
        if dog.Parent then
            dog:Destroy()
        end
    end

    local character = player.Character
    local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
    if character and humanoid and humanoid.Health > 0 then
        local tableBounds, tableSize = diningTable:GetBoundingBox()
        local destination = CFrame.lookAt(
            tableBounds.Position
                + grass.CFrame.LookVector * math.max(14, tableSize.Z * 0.8)
                + grass.CFrame.UpVector * 4,
            tableBounds.Position
        )
        character:PivotTo(destination)
        local backpack = player:WaitForChild("Backpack")
        createMeatTool(player, "Rambo", "yummalicious").Parent = backpack
        createMeatTool(player, "Gigi", "this is so good").Parent = backpack
    end
    player:SetAttribute(MEMORY_TOUR_RIDING_ATTRIBUTE, false)
    remotes.MemoryFinaleFeastCinematic:FireClient(player, "dining", scene)
    busy[player] = nil
end

function MemoryFeastService.initialize()
    if initialized then
        return
    end
    initialized = true
    local remotes = Remotes.get()
    remotes.MemoryFinaleEatDogs.OnServerEvent:Connect(function(player: Player)
        local now = os.clock()
        if busy[player] or now - (lastRequest[player] or 0) < REQUEST_COOLDOWN_SECONDS then
            return
        end
        if player:GetAttribute(GigiDialogue.QUEST_COMPLETE_ATTRIBUTE) ~= true then
            return
        end
        busy[player] = true
        lastRequest[player] = now
        task.spawn(runFeast, player)
    end)
    Players.PlayerRemoving:Connect(function(player: Player)
        busy[player] = nil
        lastRequest[player] = nil
    end)
    task.spawn(ensureTemplates)
end

return table.freeze(MemoryFeastService)
