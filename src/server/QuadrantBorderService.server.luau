--!strict

-- Cute tall section walls that fully isolate each scene so the next area stays secret.

local FOLDER_NAME = "QuadrantBorders"
local LAYOUT_VERSION = 5

local HEDGE = Color3.fromRGB(118, 172, 120)
local HEDGE_DARK = Color3.fromRGB(86, 140, 96)
local FLOWER_PINK = Color3.fromRGB(255, 158, 188)
local FLOWER_YELLOW = Color3.fromRGB(255, 220, 120)
local FLOWER_LAVENDER = Color3.fromRGB(198, 168, 228)
local CREAM = Color3.fromRGB(255, 240, 214)
local GOLD = Color3.fromRGB(255, 198, 110)
local ROSE = Color3.fromRGB(255, 176, 196)
local FLOWER_COLORS = { FLOWER_PINK, FLOWER_YELLOW, FLOWER_LAVENDER, ROSE, GOLD }

local WALL_HEIGHT = 120
local WALL_THICKNESS = 8
local BASE_TRIM_HEIGHT = 3.6
local OUTER_INSET = 2
local TOPPER_SPACING = 10

local world = workspace:WaitForChild("World")
local grass = world:FindFirstChild("Grassplate", true)
assert(grass and grass:IsA("BasePart"), "World.Grassplate is required for quadrant borders")

local previous = world:FindFirstChild(FOLDER_NAME)
if previous then
    previous:Destroy()
end

local folder = Instance.new("Folder")
folder.Name = FOLDER_NAME
folder:SetAttribute("LayoutVersion", LAYOUT_VERSION)
folder:SetAttribute("BlocksSight", true)
folder:SetAttribute("FullyIsolating", true)
folder.Parent = world

local quadrantSize = math.min(grass.Size.X, grass.Size.Z) / 2
local floorY = grass.Size.Y / 2

local function at(x: number, y: number, z: number): CFrame
    return grass.CFrame * CFrame.new(x, floorY + y, z)
end

local function makePart(
    parent: Instance,
    name: string,
    size: Vector3,
    cframe: CFrame,
    color: Color3,
    material: Enum.Material,
    canCollide: boolean
): Part
    local item = Instance.new("Part")
    item.Name = name
    item.Size = size
    item.CFrame = cframe
    item.Anchored = true
    item.CanCollide = canCollide
    item.CanTouch = false
    item.CanQuery = canCollide
    item.CastShadow = true
    item.Color = color
    item.Material = material
    item.Parent = parent
    return item
end

local function flowerColor(index: number): Color3
    local count = 5
    return FLOWER_COLORS[((index - 1) % count) + 1]
end

local function addToppers(
    parent: Instance,
    axis: string,
    fixed: number,
    fromValue: number,
    toValue: number
)
    local startValue = math.min(fromValue, toValue)
    local endValue = math.max(fromValue, toValue)
    local index = 1
    local cursor = startValue + TOPPER_SPACING * 0.5
    while cursor <= endValue - 2 do
        local x = if axis == "x" then fixed else cursor
        local z = if axis == "x" then cursor else fixed
        local topperColor = HEDGE
        if index % 2 ~= 0 then
            topperColor = HEDGE_DARK
        end

        local topper = makePart(
            parent,
            "HedgeTopper",
            Vector3.new(WALL_THICKNESS + 2, 5, WALL_THICKNESS + 2),
            at(x, WALL_HEIGHT + 1.8, z),
            topperColor,
            Enum.Material.Grass,
            false
        )
        topper.Shape = Enum.PartType.Ball

        local flower = makePart(
            parent,
            "RoofFlower",
            Vector3.new(1.6, 1.6, 1.6),
            at(x, WALL_HEIGHT + 4.2, z),
            flowerColor(index),
            Enum.Material.SmoothPlastic,
            false
        )
        flower.Shape = Enum.PartType.Ball

        index += 1
        cursor += TOPPER_SPACING
    end
end

local function placeSolidWall(
    parent: Instance,
    axis: string,
    fixed: number,
    fromValue: number,
    toValue: number
)
    local length = math.abs(toValue - fromValue)
    if length < 1.5 then
        return
    end
    local mid = (fromValue + toValue) * 0.5

    local wallSize: Vector3
    local wallCFrame: CFrame
    local trimSize: Vector3
    local trimCFrame: CFrame
    local stripeSize: Vector3
    local stripeCFrame: CFrame

    if axis == "x" then
        wallSize = Vector3.new(WALL_THICKNESS, WALL_HEIGHT, length)
        wallCFrame = at(fixed, WALL_HEIGHT / 2, mid)
        trimSize = Vector3.new(WALL_THICKNESS + 2, BASE_TRIM_HEIGHT, length)
        trimCFrame = at(fixed, BASE_TRIM_HEIGHT / 2, mid)
        stripeSize = Vector3.new(WALL_THICKNESS + 0.6, 1.4, length)
        stripeCFrame = at(fixed, 14, mid)
    else
        wallSize = Vector3.new(length, WALL_HEIGHT, WALL_THICKNESS)
        wallCFrame = at(mid, WALL_HEIGHT / 2, fixed)
        trimSize = Vector3.new(length, BASE_TRIM_HEIGHT, WALL_THICKNESS + 2)
        trimCFrame = at(mid, BASE_TRIM_HEIGHT / 2, fixed)
        stripeSize = Vector3.new(length, 1.4, WALL_THICKNESS + 0.6)
        stripeCFrame = at(mid, 14, fixed)
    end

    makePart(parent, "SightWall", wallSize, wallCFrame, HEDGE, Enum.Material.Grass, true)
    makePart(parent, "CreamTrim", trimSize, trimCFrame, CREAM, Enum.Material.SmoothPlastic, true)
    makePart(
        parent,
        "RoseRibbon",
        stripeSize,
        stripeCFrame,
        ROSE,
        Enum.Material.SmoothPlastic,
        false
    )
    addToppers(parent, axis, fixed, fromValue, toValue)
end

local function addCornerTower(parent: Instance, x: number, z: number, name: string)
    local tower = makePart(
        parent,
        name,
        Vector3.new(WALL_THICKNESS + 4, WALL_HEIGHT + 10, WALL_THICKNESS + 4),
        at(x, (WALL_HEIGHT + 10) / 2, z),
        CREAM,
        Enum.Material.SmoothPlastic,
        true
    )
    makePart(
        parent,
        name .. "Cap",
        Vector3.new(WALL_THICKNESS + 6.5, 2.6, WALL_THICKNESS + 6.5),
        tower.CFrame * CFrame.new(0, (WALL_HEIGHT + 10) / 2 + 0.7, 0),
        GOLD,
        Enum.Material.SmoothPlastic,
        false
    )
    local bloom = makePart(
        parent,
        name .. "Bloom",
        Vector3.new(3.8, 3.8, 3.8),
        tower.CFrame * CFrame.new(0, (WALL_HEIGHT + 10) / 2 + 3.2, 0),
        FLOWER_PINK,
        Enum.Material.SmoothPlastic,
        false
    )
    bloom.Shape = Enum.PartType.Ball
end

local rimMin = -quadrantSize + OUTER_INSET
local rimMax = quadrantSize - OUTER_INSET

local crossAxis = Instance.new("Folder")
crossAxis.Name = "CrossSectionBorders"
crossAxis.Parent = folder

-- Fat Chud (-X,-Z): keep left/right closed, open front/back along the magenta path.
placeSolidWall(crossAxis, "x", 0, rimMin, rimMax)
placeSolidWall(crossAxis, "z", 0, 0, rimMax)

local demi = Instance.new("Folder")
demi.Name = "ClassroomFinaleBorder"
demi.Parent = folder
placeSolidWall(demi, "z", quadrantSize * 0.5, rimMin, -OUTER_INSET)

local rim = Instance.new("Folder")
rim.Name = "OuterMemoryRim"
rim.Parent = folder
placeSolidWall(rim, "z", rimMax, rimMin, rimMax)
placeSolidWall(rim, "z", rimMin, 0, rimMax)
placeSolidWall(rim, "x", rimMax, rimMin, rimMax)
placeSolidWall(rim, "x", rimMin, rimMin, rimMax)

local corners = Instance.new("Folder")
corners.Name = "CornerTowers"
corners.Parent = folder
addCornerTower(corners, 0, 0, "CenterTower")
addCornerTower(corners, rimMax, rimMax, "CornerNE")
addCornerTower(corners, rimMin, rimMax, "CornerNW")
addCornerTower(corners, rimMax, rimMin, "CornerSE")
addCornerTower(corners, rimMin, rimMin, "CornerSW")
addCornerTower(corners, -quadrantSize * 0.5, quadrantSize * 0.5, "FinaleTower")
