--!strict

local InsertService = game:GetService("InsertService")

local FOLDER_NAME = "SharedGamesQuadrant"
local LAYOUT_VERSION = 4
local KEYBOARD_ESCAPE_ASSET_ID = 76028156071390
local KEYBOARD_TARGET_WIDTH = 36

local CREAM = Color3.fromRGB(255, 238, 201)
local GOLD = Color3.fromRGB(255, 190, 65)
local NAVY = Color3.fromRGB(31, 43, 75)
local PINK = Color3.fromRGB(255, 111, 156)
local RED = Color3.fromRGB(222, 65, 75)
local BLUE = Color3.fromRGB(65, 155, 255)
local GREEN = Color3.fromRGB(79, 184, 116)
local YELLOW = Color3.fromRGB(255, 218, 65)
local BROWN = Color3.fromRGB(105, 66, 45)

type PartOptions = {
    color: Color3?,
    material: Enum.Material?,
    shape: Enum.PartType?,
    transparency: number?,
    canCollide: boolean?,
}

local world = workspace:WaitForChild("World")
local grass = world:FindFirstChild("Grassplate", true)
assert(
    grass and grass:IsA("BasePart"),
    "World.Grassplate is required for the shared-games quadrant"
)

local previous = world:FindFirstChild(FOLDER_NAME)
if previous then
    previous:Destroy()
end

local folder = Instance.new("Folder")
folder.Name = FOLDER_NAME
folder:SetAttribute("Quadrant", "PositiveXNegativeZ")
folder:SetAttribute("Theme", "GamesWePlayedTogether")
folder:SetAttribute("LayoutVersion", LAYOUT_VERSION)
folder.Parent = world

local quadrantSize = math.min(grass.Size.X, grass.Size.Z) / 2
local floorY = grass.Size.Y / 2

local function at(x: number, y: number, z: number): CFrame
    return grass.CFrame * CFrame.new(x, floorY + y, z)
end

local function part(
    parent: Instance,
    name: string,
    size: Vector3,
    cframe: CFrame,
    options: PartOptions?
): Part
    local item = Instance.new("Part")
    item.Name = name
    item.Size = size
    item.CFrame = cframe
    item.Anchored = true
    item.CanCollide = if options and options.canCollide ~= nil then options.canCollide else true
    item.CanTouch = false
    item.CanQuery = item.CanCollide
    item.Color = if options and options.color then options.color else CREAM
    item.Material = if options and options.material
        then options.material
        else Enum.Material.SmoothPlastic
    item.Shape = if options and options.shape then options.shape else Enum.PartType.Block
    item.Transparency = if options and options.transparency then options.transparency else 0
    item.Parent = parent
    return item
end

local function makeModel(name: string): Model
    local model = Instance.new("Model")
    model.Name = name
    model:SetAttribute("MemoryVignette", true)
    model.Parent = folder
    return model
end

local function addText(facePart: BasePart, face: Enum.NormalId, text: string, color: Color3?)
    local surface = Instance.new("SurfaceGui")
    surface.Name = "MemoryLabel"
    surface.Face = face
    surface.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
    surface.PixelsPerStud = 30
    surface.LightInfluence = 0
    surface.AlwaysOnTop = false
    surface.Parent = facePart

    local label = Instance.new("TextLabel")
    label.Size = UDim2.fromScale(1, 1)
    label.BackgroundTransparency = 1
    label.Text = text
    label.TextColor3 = color or NAVY
    label.TextScaled = true
    label.TextWrapped = true
    label.Font = Enum.Font.GothamBold
    label.Parent = surface
end

local function sign(model: Model, title: string, x: number, z: number, width: number)
    local board = part(model, "MemorySign", Vector3.new(width, 5, 0.8), at(x, 3.2, z), {
        color = CREAM,
        material = Enum.Material.SmoothPlastic,
        canCollide = false,
    })
    addText(board, Enum.NormalId.Front, title, NAVY)
    addText(board, Enum.NormalId.Back, title, NAVY)
end

local function loadCleanModel(assetId: number, name: string): Model?
    local success, result = pcall(function()
        return InsertService:LoadAsset(assetId)
    end)
    if not success then
        warn(string.format("Unable to load %s asset %d: %s", name, assetId, tostring(result)))
        return nil
    end

    local container = result :: Model
    local nested = container:FindFirstChildWhichIsA("Model")
    local model: Model
    if nested then
        nested.Parent = nil
        container:Destroy()
        model = nested
    else
        model = container
    end

    model.Name = name
    model:SetAttribute("SourceAssetId", assetId)

    for _, descendant in model:GetDescendants() do
        if descendant:IsA("LuaSourceContainer") or descendant:IsA("Camera") then
            descendant:Destroy()
        elseif descendant:IsA("BasePart") then
            descendant.Anchored = true
            descendant.CanCollide = true
            descendant.CanTouch = false
            descendant.CanQuery = true
        end
    end

    return model
end

local function placeModelFlat(model: Model, targetCenter: Vector3, yawRadians: number)
    local boundsCF, size = model:GetBoundingBox()
    local upright = CFrame.new(targetCenter) * CFrame.Angles(0, yawRadians, 0)
    local pivot = model:GetPivot()
    local pivotToBounds = pivot:ToObjectSpace(boundsCF)
    model:PivotTo(upright * pivotToBounds:Inverse())

    local nextBounds = model:GetBoundingBox()
    model:PivotTo(model:GetPivot() + (targetCenter - nextBounds.Position))
    model:SetAttribute("PlacedSize", string.format("%.1fx%.1fx%.1f", size.X, size.Y, size.Z))
end

local function cylinder(
    parent: Instance,
    name: string,
    size: Vector3,
    cframe: CFrame,
    color: Color3
): Part
    return part(parent, name, size, cframe * CFrame.Angles(0, 0, math.rad(90)), {
        color = color,
        shape = Enum.PartType.Cylinder,
        canCollide = false,
    })
end

local vignetteWidth = math.clamp(quadrantSize * 0.23, 42, 70)
local vignetteDepth = math.clamp(quadrantSize * 0.18, 38, 56)
local leftX = quadrantSize * 0.28
local rightX = quadrantSize * 0.72
local rowZ = {
    -quadrantSize * 0.18,
    -quadrantSize * 0.39,
    -quadrantSize * 0.60,
    -quadrantSize * 0.79,
}

local underlay = part(
    folder,
    "MemoryGardenUnderlay",
    Vector3.new(quadrantSize, 0.35, quadrantSize),
    at(quadrantSize / 2, 0.18, -quadrantSize / 2),
    {
        color = Color3.fromRGB(38, 55, 80),
        material = Enum.Material.Slate,
    }
)
underlay.CanTouch = false

part(
    folder,
    "GoldenMemoryPath",
    Vector3.new(10, 0.3, quadrantSize * 0.92),
    at(quadrantSize / 2, 0.38, -quadrantSize * 0.52),
    {
        color = GOLD,
        material = Enum.Material.SmoothPlastic,
    }
)

do
    local model = makeModel("Welcome")
    local board = part(
        model,
        "GamesWePlayedTogether",
        Vector3.new(62, 13, 1.2),
        at(quadrantSize / 2, 9, -quadrantSize * 0.055),
        {
            color = Color3.fromRGB(255, 221, 137),
            material = Enum.Material.SmoothPlastic,
            canCollide = false,
        }
    )
    addText(board, Enum.NormalId.Front, "GAMES WE PLAYED\nTOGETHER", NAVY)
    addText(board, Enum.NormalId.Back, "OUR LITTLE GAME NIGHTS", NAVY)
end

local function addPad(model: Model, x: number, z: number, color: Color3)
    part(model, "DioramaPad", Vector3.new(vignetteWidth, 0.7, vignetteDepth), at(x, 0.72, z), {
        color = color,
        material = Enum.Material.SmoothPlastic,
    })
end

do
    local x, z = leftX, rowZ[1]
    local model = makeModel("AnimalHospital")
    addPad(model, x, z, Color3.fromRGB(177, 231, 223))
    part(model, "Clinic", Vector3.new(28, 15, 14), at(x, 8.55, z + 5), { color = CREAM })
    part(model, "Door", Vector3.new(6, 9, 0.7), at(x, 5.25, z - 2.35), { color = BLUE })
    part(model, "CrossVertical", Vector3.new(3, 9, 0.8), at(x - 8, 10, z - 2.4), {
        color = PINK,
        material = Enum.Material.SmoothPlastic,
        canCollide = false,
    })
    part(model, "CrossHorizontal", Vector3.new(8, 3, 0.8), at(x - 8, 10, z - 2.45), {
        color = PINK,
        material = Enum.Material.SmoothPlastic,
        canCollide = false,
    })
    part(model, "ExamTable", Vector3.new(14, 2, 7), at(x + 5, 3, z - 8), { color = BLUE })
    part(model, "LittlePatient", Vector3.new(7, 4, 4), at(x + 5, 5, z - 8), {
        color = BROWN,
        shape = Enum.PartType.Ball,
        canCollide = false,
    })
    sign(model, "ANIMAL HOSPITAL", x, z - vignetteDepth / 2 + 1, 29)
end

do
    local x, z = rightX, rowZ[1]
    local model = makeModel("CleanTheSupermarket")
    addPad(model, x, z, Color3.fromRGB(209, 231, 255))
    for shelfIndex = -1, 1 do
        local shelfX = x + shelfIndex * 12
        part(model, "Shelf", Vector3.new(8, 11, 3), at(shelfX, 6.55, z + 5), { color = BLUE })
        for itemIndex = -1, 1 do
            part(
                model,
                "Groceries",
                Vector3.new(1.8, 2.5, 1.8),
                at(shelfX + itemIndex * 2.3, 7, z + 3.1),
                { color = if itemIndex == 0 then YELLOW else PINK, canCollide = false }
            )
        end
    end
    part(model, "Spill", Vector3.new(11, 0.2, 7), at(x + 8, 1.18, z - 7), {
        color = BLUE,
        material = Enum.Material.SmoothPlastic,
        transparency = 0.25,
        canCollide = false,
    })
    part(
        model,
        "MopHandle",
        Vector3.new(0.8, 13, 0.8),
        at(x + 13, 7.5, z - 7) * CFrame.Angles(0, 0, -0.3),
        {
            color = BROWN,
            canCollide = false,
        }
    )
    part(model, "MopHead", Vector3.new(7, 1, 2), at(x + 11, 1.8, z - 7), { color = CREAM })
    sign(model, "CLEAN THE SUPERMARKET", x, z - vignetteDepth / 2 + 1, 38)
end

do
    local x, z = leftX, rowZ[2]
    local model = makeModel("KeyboardEscape")
    addPad(model, x, z, Color3.fromRGB(80, 91, 125))

    local keyboard = loadCleanModel(KEYBOARD_ESCAPE_ASSET_ID, "Keyboard")
    if keyboard then
        local _, size = keyboard:GetBoundingBox()
        local longest = math.max(size.X, size.Z)
        if longest > 0.01 then
            keyboard:ScaleTo(keyboard:GetScale() * (KEYBOARD_TARGET_WIDTH / longest))
        end
        _, size = keyboard:GetBoundingBox()
        local target = at(x, 1.2 + size.Y / 2, z).Position
        placeModelFlat(keyboard, target, 0)
        keyboard.Parent = model
    else
        warn("KeyboardEscape fell back to placeholder keys")
        for row = 0, 2 do
            for column = 0, 5 do
                local key = part(
                    model,
                    "KeyboardKey",
                    Vector3.new(5.5, 1.5, 5.5),
                    at(x - 15 + column * 6, 1.85, z - 4 + row * 6),
                    {
                        color = if row == 2 and column == 0 then RED else CREAM,
                        material = Enum.Material.SmoothPlastic,
                    }
                )
                if row == 2 and column == 0 then
                    addText(key, Enum.NormalId.Top, "ESC", Color3.new(1, 1, 1))
                end
            end
        end
    end

    part(model, "EscapeBeam", Vector3.new(4, 18, 4), at(x - 15, 10.5, z + 8), {
        color = RED,
        material = Enum.Material.SmoothPlastic,
        transparency = 0.35,
        canCollide = false,
    })
    sign(model, "KEYBOARD ESCAPE", x, z - vignetteDepth / 2 + 1, 31)
end

do
    local x, z = rightX, rowZ[2]
    local model = makeModel("MurderMystery")
    addPad(model, x, z, Color3.fromRGB(83, 63, 92))
    part(model, "MysteryTable", Vector3.new(22, 2, 13), at(x, 5, z + 2), { color = BROWN })
    for chairIndex = -1, 1, 2 do
        part(
            model,
            "Chair",
            Vector3.new(5, 8, 5),
            at(x + chairIndex * 15, 5, z + 2),
            { color = NAVY }
        )
    end
    local evidence =
        cylinder(model, "EvidenceMarker", Vector3.new(1, 8, 8), at(x - 3, 6.5, z - 5), YELLOW)
    addText(evidence, Enum.NormalId.Right, "?", NAVY)
    part(
        model,
        "MagnifyingGlassHandle",
        Vector3.new(1.2, 11, 1.2),
        at(x + 8, 8, z - 7) * CFrame.Angles(0, 0, -0.7),
        {
            color = GOLD,
            material = Enum.Material.Metal,
            canCollide = false,
        }
    )
    cylinder(model, "MagnifyingGlass", Vector3.new(1, 9, 9), at(x + 5, 12, z - 7), GOLD)
    sign(model, "MURDER MYSTERY", x, z - vignetteDepth / 2 + 1, 29)
end

do
    local x, z = leftX, rowZ[3]
    local model = makeModel("MurderersVsSheriffs")
    addPad(model, x, z, Color3.fromRGB(224, 194, 151))
    part(
        model,
        "MurdererSide",
        Vector3.new(vignetteWidth / 2 - 3, 12, 5),
        at(x - vignetteWidth / 4, 7.05, z + 6),
        { color = RED }
    )
    part(
        model,
        "SheriffSide",
        Vector3.new(vignetteWidth / 2 - 3, 12, 5),
        at(x + vignetteWidth / 4, 7.05, z + 6),
        { color = BLUE }
    )
    part(model, "Versus", Vector3.new(8, 8, 1), at(x, 9, z + 3.1), {
        color = YELLOW,
        material = Enum.Material.SmoothPlastic,
        canCollide = false,
    })
    local versus = model:FindFirstChild("Versus")
    if versus and versus:IsA("BasePart") then
        addText(versus, Enum.NormalId.Front, "VS", NAVY)
    end
    for side = -1, 1, 2 do
        part(model, "Player", Vector3.new(6, 9, 4), at(x + side * 13, 5.55, z - 6), {
            color = if side < 0 then RED else BLUE,
            canCollide = false,
        })
        part(model, "PlayerHead", Vector3.new(5, 5, 5), at(x + side * 13, 12.5, z - 6), {
            color = CREAM,
            shape = Enum.PartType.Ball,
            canCollide = false,
        })
    end
    sign(model, "MURDERERS VS SHERIFFS", x, z - vignetteDepth / 2 + 1, 39)
end

do
    local x, z = rightX, rowZ[3]
    local model = makeModel("Pool")
    addPad(model, x, z, Color3.fromRGB(55, 87, 71))
    part(model, "PoolTable", Vector3.new(34, 3, 20), at(x, 6, z), { color = GREEN })
    for cornerX = -1, 1, 2 do
        for cornerZ = -1, 1, 2 do
            part(
                model,
                "TableLeg",
                Vector3.new(3, 5, 3),
                at(x + cornerX * 13, 3.05, z + cornerZ * 6),
                { color = BROWN }
            )
            part(
                model,
                "Pocket",
                Vector3.new(3, 0.4, 3),
                at(x + cornerX * 15, 7.75, z + cornerZ * 8),
                {
                    color = NAVY,
                    shape = Enum.PartType.Ball,
                    canCollide = false,
                }
            )
        end
    end
    local ballColors = { CREAM, RED, YELLOW, BLUE, PINK }
    for index, color in ballColors do
        part(model, "PoolBall", Vector3.new(2.8, 2.8, 2.8), at(x - 8 + index * 3, 9, z), {
            color = color,
            shape = Enum.PartType.Ball,
            canCollide = false,
        })
    end
    part(model, "Cue", Vector3.new(1, 1, 31), at(x, 9, z) * CFrame.Angles(0, 0.4, 0), {
        color = CREAM,
        canCollide = false,
    })
    sign(model, "POOL", x, z - vignetteDepth / 2 + 1, 18)
end

do
    local x, z = rightX, rowZ[4]
    local model = makeModel("ConnectFour")
    addPad(model, x, z, Color3.fromRGB(255, 224, 132))
    part(model, "ConnectFourFrame", Vector3.new(34, 20, 2.5), at(x, 12, z + 3), {
        color = BLUE,
    })
    for column = 1, 7 do
        for row = 1, 6 do
            local filled = row <= ((column * 3) % 5)
            local color = if filled then (if (column + row) % 2 == 0 then RED else YELLOW) else NAVY
            cylinder(
                model,
                "ConnectFourSlot",
                Vector3.new(0.8, 3.3, 3.3),
                at(x - 16.8 + column * 4.2, 3.8 + row * 2.7, z + 1.5)
                    * CFrame.Angles(0, math.rad(90), 0),
                color
            )
        end
    end
    part(model, "FrameFoot", Vector3.new(40, 1.5, 6), at(x, 1.6, z + 3), { color = BLUE })
    sign(model, "CONNECT 4", x, z - vignetteDepth / 2 + 2, 20)
end

do
    local x, z = leftX, rowZ[4]
    local model = makeModel("Roblox")
    addPad(model, x, z, Color3.fromRGB(174, 214, 255))

    -- A tiny classic Roblox obby: spawn pad, studded stepping blocks, and a
    -- blocky avatar reaching for the finish flag.
    local spawnPad = part(model, "SpawnPad", Vector3.new(12, 1, 12), at(x - 16, 1.55, z + 5), {
        color = GREEN,
        material = Enum.Material.SmoothPlastic,
    })
    addText(spawnPad, Enum.NormalId.Top, "SPAWN", NAVY)

    for index = 1, 4 do
        local height = 2 + index * 1.6
        part(
            model,
            string.format("ObbyStep_%02d", index),
            Vector3.new(7, height, 7),
            at(x - 9 + index * 7, 0.9 + height / 2, z + 5 - (index % 2) * 7),
            {
                color = if index % 2 == 0 then RED else YELLOW,
            }
        )
    end

    part(model, "AvatarTorso", Vector3.new(5, 7, 3), at(x - 8, 7, z - 7), {
        color = BLUE,
        canCollide = false,
    })
    part(model, "AvatarHead", Vector3.new(4, 4, 4), at(x - 8, 12.5, z - 7), {
        color = YELLOW,
        shape = Enum.PartType.Ball,
        canCollide = false,
    })
    for side = -1, 1, 2 do
        part(model, "AvatarArm", Vector3.new(2, 7, 2), at(x - 8 + side * 4, 7, z - 7), {
            color = YELLOW,
            canCollide = false,
        })
        part(model, "AvatarLeg", Vector3.new(2, 6, 2), at(x - 8 + side * 1.5, 1.8, z - 7), {
            color = GREEN,
            canCollide = false,
        })
    end

    part(model, "FinishPole", Vector3.new(1, 16, 1), at(x + 18, 9, z - 5), {
        color = CREAM,
        material = Enum.Material.Metal,
        canCollide = false,
    })
    local flag = part(model, "FinishFlag", Vector3.new(10, 6, 0.8), at(x + 13.5, 14, z - 5), {
        color = RED,
        material = Enum.Material.SmoothPlastic,
        canCollide = false,
    })
    addText(flag, Enum.NormalId.Front, "R", CREAM)
    addText(flag, Enum.NormalId.Back, "R", CREAM)
    sign(model, "ROBLOX", x, z - vignetteDepth / 2 + 2, 20)
end

folder:SetAttribute("VignetteCount", 8)
