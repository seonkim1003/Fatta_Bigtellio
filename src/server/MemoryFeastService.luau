--!strict

local AssetService = game:GetService("AssetService")
local Debris = game:GetService("Debris")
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
local OVEN_TARGET_SIZE = 30
local TABLE_TARGET_SIZE = 42
local DOG_TARGET_HEIGHT = 8
local DINING_INTRO_SECONDS = 3
local BITES_REQUIRED = 3
local BITE_COOLDOWN_SECONDS = 0.45
local LOAD_SOUND_ID = "rbxasset://sounds/Rocket whoosh 01.wav"
local DOOR_SOUND_ID = "rbxasset://sounds/collide.wav"
local OVEN_SOUND_ID = "rbxasset://sounds/Rocket whoosh 01.wav"
local DING_SOUND_ID = "rbxasset://sounds/electronicpingshort.wav"
local BITE_SOUND_ID = "rbxassetid://137096768206416"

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

local function scaleModelToLargestDimension(model: Model, targetSize: number)
    local size = model:GetExtentsSize()
    local largest = math.max(size.X, size.Y, size.Z)
    if largest > 0.05 then
        model:ScaleTo(model:GetScale() * targetSize / largest)
    end
end

local function scaleModelToHeight(model: Model, targetHeight: number)
    local height = model:GetExtentsSize().Y
    if height > 0.05 then
        model:ScaleTo(model:GetScale() * targetHeight / height)
    end
end

local function cinematicPart(
    parent: Instance,
    name: string,
    size: Vector3,
    cframe: CFrame,
    color: Color3,
    material: Enum.Material
): Part
    local item = Instance.new("Part")
    item.Name = name
    item.Size = size
    item.CFrame = cframe
    item.Color = color
    item.Material = material
    item.Anchored = true
    item.CanCollide = false
    item.CanTouch = false
    item.CanQuery = false
    item.Parent = parent
    return item
end

local function playSound(
    parent: Instance,
    name: string,
    soundId: string,
    volume: number,
    playbackSpeed: number,
    looped: boolean?
): Sound
    local sound = Instance.new("Sound")
    sound.Name = name
    sound.SoundId = soundId
    sound.Volume = volume
    sound.PlaybackSpeed = playbackSpeed
    sound.Looped = looped == true
    sound.RollOffMinDistance = 12
    sound.RollOffMaxDistance = 150
    sound.Parent = parent
    sound:Play()
    return sound
end

local function createFallbackDog(name: string, color: Color3): Model
    local model = Instance.new("Model")
    model.Name = name
    local body = cinematicPart(
        model,
        "Body",
        Vector3.new(5.5, 3.5, 7),
        CFrame.new(0, 3.5, 0),
        color,
        Enum.Material.SmoothPlastic
    )
    model.PrimaryPart = body
    cinematicPart(
        model,
        "Head",
        Vector3.new(4.5, 4, 4.5),
        CFrame.new(0, 5.5, -4.6),
        color,
        Enum.Material.SmoothPlastic
    )
    for side = -1, 1, 2 do
        for front = -1, 1, 2 do
            cinematicPart(
                model,
                "Leg",
                Vector3.new(1.2, 3.5, 1.2),
                CFrame.new(side * 2, 1.5, front * 2.2),
                color,
                Enum.Material.SmoothPlastic
            )
        end
    end
    return model
end

local function acquireDog(
    world: Instance,
    player: Player,
    dogName: string,
    followerFolderName: string,
    displayName: string,
    fallbackColor: Color3
): Model
    local dog = findFollower(world, followerFolderName, player)
    if not dog then
        local display = world:FindFirstChild(displayName)
        local displayDog = if display then display:FindFirstChild(dogName) else nil
        if displayDog and displayDog:IsA("Model") then
            dog = displayDog:Clone()
        end
    end
    local resolvedDog: Model
    if dog then
        resolvedDog = dog
    else
        resolvedDog = createFallbackDog(dogName, fallbackColor)
    end
    resolvedDog.Name = dogName
    sanitize(resolvedDog)
    scaleModelToHeight(resolvedDog, DOG_TARGET_HEIGHT)
    return resolvedDog
end

local function attachDogLabel(model: Model, text: string)
    local adorn = model:FindFirstChild("Head", true)
        or model:FindFirstChildWhichIsA("BasePart", true)
    if not adorn or not adorn:IsA("BasePart") then
        return
    end

    local label = Instance.new("BillboardGui")
    label.Name = "FeastDogLabel"
    label.Size = UDim2.fromOffset(180, 44)
    label.StudsOffsetWorldSpace = Vector3.new(0, 4.5, 0)
    label.AlwaysOnTop = true
    label.Adornee = adorn
    label.Parent = adorn

    local textLabel = Instance.new("TextLabel")
    textLabel.Size = UDim2.fromScale(1, 1)
    textLabel.BackgroundColor3 = Color3.fromRGB(45, 30, 24)
    textLabel.BackgroundTransparency = 0.15
    textLabel.BorderSizePixel = 0
    textLabel.Text = text
    textLabel.TextColor3 = Color3.fromRGB(255, 235, 190)
    textLabel.TextScaled = true
    textLabel.Font = Enum.Font.GothamBlack
    textLabel.Parent = label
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

local function pivotForTargetBounds(model: Model, targetBounds: CFrame): CFrame
    local pivot = model:GetPivot()
    local bounds = model:GetBoundingBox()
    return targetBounds * pivot:ToObjectSpace(bounds):Inverse()
end

local function animateModel(model: Model, targetCFrame: CFrame, duration: number)
    local startCFrame = model:GetPivot()
    local value = Instance.new("CFrameValue")
    value.Value = startCFrame
    local connection = value:GetPropertyChangedSignal("Value"):Connect(function()
        if model.Parent then
            model:PivotTo(value.Value)
        end
    end)

    local tween = TweenService:Create(
        value,
        TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut),
        { Value = targetCFrame }
    )
    tween:Play()
    tween.Completed:Wait()
    connection:Disconnect()
    value:Destroy()
end

local function createMeatTool(player: Player, dogName: string, reaction: string): Tool
    local tool = Instance.new("Tool")
    tool.Name = dogName .. " Meat"
    tool.ToolTip = "Take 3 bites of " .. dogName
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
    local largest = math.max(handle.Size.X, handle.Size.Y, handle.Size.Z)
    if largest > 0.05 then
        handle.Size *= 4.5 / largest
    end
    handle.Parent = tool

    local biteSound = Instance.new("Sound")
    biteSound.Name = "BiteSound"
    biteSound.SoundId = BITE_SOUND_ID
    biteSound.Volume = 1.5
    biteSound.RollOffMinDistance = 8
    biteSound.RollOffMaxDistance = 80
    biteSound.Parent = handle

    local crumbs = Instance.new("ParticleEmitter")
    crumbs.Name = "BiteCrumbs"
    crumbs.Texture = "rbxasset://textures/particles/sparkles_main.dds"
    crumbs.Rate = 0
    crumbs.Lifetime = NumberRange.new(0.25, 0.55)
    crumbs.Speed = NumberRange.new(3, 7)
    crumbs.SpreadAngle = Vector2.new(70, 70)
    crumbs.Color = ColorSequence.new(Color3.fromRGB(170, 70, 55))
    crumbs.Size = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.3),
        NumberSequenceKeypoint.new(1, 0),
    })
    crumbs.Parent = handle

    local bites = 0
    local lastBite = 0
    tool.Activated:Connect(function()
        local now = os.clock()
        if now - lastBite < BITE_COOLDOWN_SECONDS or tool.Parent ~= player.Character then
            return
        end
        lastBite = now
        bites += 1
        biteSound.PlaybackSpeed = 0.92 + bites * 0.05
        biteSound.TimePosition = 0
        biteSound:Play()
        crumbs:Emit(12)
        handle.Size *= 0.76
        tool.ToolTip =
            string.format("%d bite%s left", BITES_REQUIRED - bites, if bites == 2 then "" else "s")

        if bites >= BITES_REQUIRED then
            Remotes.get().MemoryMeatReaction:FireClient(player, reaction)
            task.delay(0.2, function()
                if tool.Parent then
                    tool:Destroy()
                end
            end)
        end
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

local function createMealPlatter(
    scene: Instance,
    dogName: string,
    cframe: CFrame,
    meatColor: Color3
): Model
    local platter = Instance.new("Model")
    platter.Name = dogName .. "Platter"
    platter.Parent = scene

    cinematicPart(
        platter,
        "Plate",
        Vector3.new(12, 0.5, 8),
        cframe,
        Color3.fromRGB(205, 205, 215),
        Enum.Material.Metal
    )
    local meat = cinematicPart(
        platter,
        "Roast",
        Vector3.new(7, 2.2, 4.5),
        cframe * CFrame.new(0, 1.35, 0),
        meatColor,
        Enum.Material.SmoothPlastic
    )

    local label = Instance.new("BillboardGui")
    label.Name = "MealLabel"
    label.Size = UDim2.fromOffset(210, 44)
    label.StudsOffsetWorldSpace = Vector3.new(0, 3.5, 0)
    label.AlwaysOnTop = true
    label.Adornee = meat
    label.Parent = meat

    local text = Instance.new("TextLabel")
    text.Size = UDim2.fromScale(1, 1)
    text.BackgroundColor3 = Color3.fromRGB(52, 35, 28)
    text.BackgroundTransparency = 0.12
    text.BorderSizePixel = 0
    text.Text = "ROAST " .. string.upper(dogName)
    text.TextColor3 = Color3.fromRGB(255, 225, 180)
    text.TextScaled = true
    text.Font = Enum.Font.GothamBlack
    text.Parent = label
    return platter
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
    scaleModelToLargestDimension(oven, OVEN_TARGET_SIZE)
    placeOnGrass(oven, grass, -quadrantSize * 0.24, quadrantSize * 0.68, 0)

    local diningTable = (tableTemplate :: Model):Clone()
    diningTable.Name = "DiningTable"
    diningTable.Parent = scene
    scaleModelToLargestDimension(diningTable, TABLE_TARGET_SIZE)
    placeOnGrass(diningTable, grass, -quadrantSize * 0.75, quadrantSize * 0.78, 0)

    local ovenBounds, ovenSize = oven:GetBoundingBox()
    local right = grass.CFrame.RightVector
    local up = grass.CFrame.UpVector
    local forward = grass.CFrame.LookVector
    local rotation = grass.CFrame.Rotation
    local ovenFloor = ovenBounds.Position - up * (ovenSize.Y / 2)

    local closedDoorCFrame = CFrame.new(ovenBounds.Position + forward * (ovenSize.Z / 2 + 0.55))
        * rotation
    local doorHeight = ovenSize.Y * 0.68
    local openDoorCFrame = closedDoorCFrame
        * CFrame.new(0, -doorHeight / 2, 0)
        * CFrame.Angles(math.rad(-90), 0, 0)
        * CFrame.new(0, doorHeight / 2, 0)
    local door = cinematicPart(
        scene,
        "OvenDoor",
        Vector3.new(ovenSize.X * 0.78, doorHeight, 0.9),
        openDoorCFrame,
        Color3.fromRGB(45, 48, 55),
        Enum.Material.Metal
    )
    local doorFace = Instance.new("SurfaceGui")
    doorFace.Name = "OvenWindow"
    doorFace.Face = Enum.NormalId.Front
    doorFace.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
    doorFace.PixelsPerStud = 24
    doorFace.LightInfluence = 0.35
    doorFace.Parent = door

    local window = Instance.new("Frame")
    window.Name = "Glass"
    window.Position = UDim2.fromScale(0.12, 0.18)
    window.Size = UDim2.fromScale(0.76, 0.52)
    window.BackgroundColor3 = Color3.fromRGB(21, 26, 34)
    window.BackgroundTransparency = 0.1
    window.BorderSizePixel = 0
    window.Parent = doorFace

    local handle = Instance.new("Frame")
    handle.Name = "Handle"
    handle.AnchorPoint = Vector2.new(0.5, 1)
    handle.Position = UDim2.fromScale(0.5, 0.92)
    handle.Size = UDim2.fromScale(0.7, 0.08)
    handle.BackgroundColor3 = Color3.fromRGB(150, 155, 165)
    handle.BorderSizePixel = 0
    handle.Parent = doorFace

    local fireAttachment = Instance.new("Attachment")
    fireAttachment.Name = "FireAttachment"
    fireAttachment.Position = Vector3.new(0, 0, -0.55)
    fireAttachment.Parent = door
    local glow = cinematicPart(
        scene,
        "OvenGlow",
        Vector3.new(ovenSize.X * 0.7, ovenSize.Y * 0.6, 0.35),
        CFrame.new(ovenBounds.Position + forward * (ovenSize.Z / 2 + 0.08)) * rotation,
        Color3.fromRGB(255, 112, 45),
        Enum.Material.Neon
    )
    glow.Transparency = 0.42

    local fire = Instance.new("ParticleEmitter")
    fire.Name = "CookingFire"
    fire.Texture = "rbxasset://textures/particles/fire_main.dds"
    fire.Rate = 0
    fire.Lifetime = NumberRange.new(0.35, 0.7)
    fire.Speed = NumberRange.new(2, 5)
    fire.SpreadAngle = Vector2.new(25, 25)
    fire.LightEmission = 0.8
    fire.Color = ColorSequence.new(Color3.fromRGB(255, 175, 60), Color3.fromRGB(255, 55, 25))
    fire.Size = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1.4),
        NumberSequenceKeypoint.new(1, 0),
    })
    fire.Parent = fireAttachment

    local ovenLight = Instance.new("PointLight")
    ovenLight.Name = "OvenLight"
    ovenLight.Color = Color3.fromRGB(255, 105, 45)
    ovenLight.Brightness = 0
    ovenLight.Range = 38
    ovenLight.Shadows = true
    ovenLight.Parent = glow

    local ovenCameraPosition = ovenBounds.Position
        + forward * math.max(38, ovenSize.Z * 1.5)
        + right * (ovenSize.X * 0.72)
        + up * (ovenSize.Y * 0.26)
    cameraMarker(scene, "OvenCamera", CFrame.lookAt(ovenCameraPosition, ovenBounds.Position, up))
    local ovenClosePosition = ovenCameraPosition + up * 2 - right * 2
    cameraMarker(
        scene,
        "OvenCloseCamera",
        CFrame.lookAt(ovenClosePosition, ovenBounds.Position, up)
    )

    local tableBounds, tableSize = diningTable:GetBoundingBox()
    local diningCameraPosition = tableBounds.Position
        + forward * math.max(27, tableSize.Z * 1.35)
        + right * 13
        + up * 12
    cameraMarker(
        scene,
        "DiningCamera",
        CFrame.lookAt(diningCameraPosition, tableBounds.Position + up * 3, up)
    )

    player:SetAttribute(MEMORY_TOUR_RIDING_ATTRIBUTE, true)
    local dogs: { { model: Model, side: number } } = {
        {
            model = acquireDog(
                world,
                player,
                "Rambo",
                "RamboFollowers",
                "RamboDisplay",
                Color3.fromRGB(190, 135, 80)
            ),
            side = -1,
        },
        {
            model = acquireDog(
                world,
                player,
                "Gigi",
                "GigiFollowers",
                "GigiDisplay",
                Color3.fromRGB(240, 145, 180)
            ),
            side = 1,
        },
    }

    for _, dogState in dogs do
        local dog = dogState.model
        dog.Parent = scene
        attachDogLabel(dog, dog.Name)
        local dogSize = dog:GetExtentsSize()
        local startPosition = ovenFloor
            + up * (dogSize.Y / 2 + 0.35)
            + forward * (ovenSize.Z / 2 + 9)
            + right * dogState.side * (ovenSize.X * 0.28)
        local startBounds = CFrame.lookAt(startPosition, startPosition - forward, up)
        dog:PivotTo(pivotForTargetBounds(dog, startBounds))

        cinematicPart(
            scene,
            dog.Name .. "LoadingPad",
            Vector3.new(math.max(7, dogSize.X * 1.2), 0.45, math.max(7, dogSize.Z * 1.1)),
            CFrame.new(
                ovenFloor
                    + forward * (ovenSize.Z / 2 + 9)
                    + right * dogState.side * (ovenSize.X * 0.28)
                    + up * 0.22
            ) * rotation,
            if dogState.side < 0
                then Color3.fromRGB(225, 170, 95)
                else Color3.fromRGB(245, 155, 190),
            Enum.Material.Neon
        )
    end

    local remotes = Remotes.get()
    remotes.MemoryFinaleFeastCinematic:FireClient(player, "oven", scene)
    task.wait(1.2)

    for _, dogState in dogs do
        local dog = dogState.model
        if dog.Parent then
            playSound(glow, dog.Name .. "LoadSound", LOAD_SOUND_ID, 1.35, 1.05, false)
            local targetPosition = ovenBounds.Position
                + right * dogState.side * (ovenSize.X * 0.17)
                - up * (ovenSize.Y * 0.04)
            local targetBounds = CFrame.lookAt(targetPosition, targetPosition - forward, up)
            animateModel(dog, pivotForTargetBounds(dog, targetBounds), 1.15)
            task.wait(0.22)
        end
    end

    remotes.MemoryFinaleFeastCinematic:FireClient(player, "oven_close", scene)
    playSound(door, "DoorCloseSound", DOOR_SOUND_ID, 1.8, 0.72, false)
    local doorTween = TweenService:Create(
        door,
        TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut),
        { CFrame = closedDoorCFrame }
    )
    doorTween:Play()
    doorTween.Completed:Wait()

    fire.Rate = 58
    ovenLight.Brightness = 2.8
    glow.Transparency = 0.08
    window.BackgroundColor3 = Color3.fromRGB(255, 90, 28)
    window.BackgroundTransparency = 0.22
    local ovenSound = playSound(glow, "OvenRumble", OVEN_SOUND_ID, 1.15, 0.42, true)
    task.wait(2.4)
    ovenSound:Stop()
    fire.Rate = 0
    ovenLight.Brightness = 0.4
    window.BackgroundColor3 = Color3.fromRGB(21, 26, 34)
    window.BackgroundTransparency = 0.1
    playSound(glow, "OvenDing", DING_SOUND_ID, 2, 1, false)

    for _, dogState in dogs do
        if dogState.model.Parent then
            dogState.model:Destroy()
        end
    end

    local character = player.Character
    local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
    if character and humanoid and humanoid.Health > 0 then
        local playerPosition = tableBounds.Position
            + forward * math.max(12, tableSize.Z * 0.72)
            + up * 3
        local destination = CFrame.lookAt(playerPosition, playerPosition - forward, up)
        character:PivotTo(destination)
    end

    local tableTop = tableBounds.Position + up * (tableSize.Y / 2 + 0.35)
    createMealPlatter(
        scene,
        "Rambo",
        CFrame.new(tableTop - right * math.min(9, tableSize.X * 0.22)) * rotation,
        Color3.fromRGB(155, 70, 52)
    )
    createMealPlatter(
        scene,
        "Gigi",
        CFrame.new(tableTop + right * math.min(9, tableSize.X * 0.22)) * rotation,
        Color3.fromRGB(185, 85, 78)
    )

    remotes.MemoryFinaleFeastCinematic:FireClient(player, "dining", scene)
    task.wait(DINING_INTRO_SECONDS)

    character = player.Character
    humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
    if character and humanoid and humanoid.Health > 0 then
        local backpack = player:WaitForChild("Backpack")
        local ramboMeat = createMeatTool(player, "Rambo", "yummalicious")
        ramboMeat.Parent = backpack
        createMeatTool(player, "Gigi", "this is so good").Parent = backpack
        humanoid:EquipTool(ramboMeat)
    end

    player:SetAttribute(MEMORY_TOUR_RIDING_ATTRIBUTE, false)
    remotes.MemoryFinaleFeastCinematic:FireClient(player, "dining_ready", scene)
    Debris:AddItem(scene, 90)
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
