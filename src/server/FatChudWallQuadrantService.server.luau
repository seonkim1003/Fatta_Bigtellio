--!strict

-- Third grass quadrant (-X, -Z): shape-painted birthday-girl gallery.
-- Every reference is rebuilt from native UI shapes; this scene uses no image uploads.
-- A center pathway is kept clear for a future hop-on photo train.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ShapePortraits =
    require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ShapePortraits"))

local WALL_PORTRAIT_STYLES: { ShapePortraits.Style } = {
    "HotDog",
    "Snack",
    "BigHead",
    "Hoodie",
    "Duo",
}

local FOLDER_NAME = "FatChudWallQuadrant"
local LAYOUT_VERSION = 6

local CREAM = Color3.fromRGB(255, 236, 214)
local FRAME_HOT = Color3.fromRGB(255, 72, 128)
local WALL_PINK = Color3.fromRGB(255, 186, 210)
local FLOOR = Color3.fromRGB(62, 38, 58)
local NAVY = Color3.fromRGB(42, 28, 55)

local WALL_COUNT = 6
local WALL_THICKNESS = 1.6
-- Open span removed from each wall where it crosses the center pathway.
local PATH_GAP_WIDTH = 28

type PartOptions = {
    color: Color3?,
    material: Enum.Material?,
    transparency: number?,
    canCollide: boolean?,
}

local world = workspace:WaitForChild("World")
local grass = world:FindFirstChild("Grassplate", true)
assert(
    grass and grass:IsA("BasePart"),
    "World.Grassplate is required for the fat-chud wall quadrant"
)

local previous = world:FindFirstChild(FOLDER_NAME)
if previous then
    previous:Destroy()
end

local folder = Instance.new("Folder")
folder.Name = FOLDER_NAME
folder:SetAttribute("Quadrant", "NegativeXNegativeZ")
folder:SetAttribute("Theme", "WallOfFatChuds")
folder:SetAttribute("LayoutVersion", LAYOUT_VERSION)
folder:SetAttribute("PathGapWidth", PATH_GAP_WIDTH)
folder.Parent = world

local quadrantSize = math.min(grass.Size.X, grass.Size.Z) / 2
local floorY = grass.Size.Y / 2
local pathCenterX = -quadrantSize / 2
local slotIndex = 0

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
    item.Transparency = if options and options.transparency then options.transparency else 0
    item.Parent = parent
    return item
end

local function addText(facePart: BasePart, face: Enum.NormalId, text: string, color: Color3?)
    local surface = Instance.new("SurfaceGui")
    surface.Name = "ChudLabel"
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

local function fillWallFace(wallPart: BasePart)
    slotIndex += 1
    local index = slotIndex
    local styles = WALL_PORTRAIT_STYLES
    local portraitStyle = styles[((index - 1) % #styles) + 1] :: ShapePortraits.Style

    wallPart:SetAttribute("PhotoSlot", index)
    wallPart:SetAttribute("IsPhotoPlaceholder", false)
    wallPart:SetAttribute("ArtMode", "NativeShapes")
    wallPart:SetAttribute("PortraitStyle", portraitStyle)

    local surface = Instance.new("SurfaceGui")
    surface.Name = "PhotoSurface"
    surface.Face = Enum.NormalId.Back
    surface.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
    surface.PixelsPerStud = 40
    surface.LightInfluence = 0.15
    surface.Parent = wallPart

    local canvas = Instance.new("Frame")
    canvas.Name = "WallCanvas"
    canvas.Size = UDim2.fromScale(1, 1)
    canvas.BorderSizePixel = 0
    canvas.ClipsDescendants = true
    canvas.Parent = surface

    local portrait = ShapePortraits.render(canvas, portraitStyle)
    portrait.Name = "WallPortrait"
end

-- Split a full-width wall into left/right wings with a gap on the center pathway.
local function placeWallWithPathGap(
    wallModel: Model,
    wallWidth: number,
    wallHeight: number,
    wallCenterX: number,
    wallCenterZ: number,
    yaw: number
)
    local halfGap = PATH_GAP_WIDTH / 2
    local halfWidth = wallWidth / 2
    -- Walls use yaw 0 or 180: local +X matches world +X, or flips for 180.
    local facing = if math.abs(yaw) < 0.01 then 1 else -1
    local gapCenterLocalX = facing * (pathCenterX - wallCenterX)

    local gapMin = gapCenterLocalX - halfGap
    local gapMax = gapCenterLocalX + halfGap
    local wallMin = -halfWidth
    local wallMax = halfWidth

    type Wing = { minX: number, maxX: number, name: string }
    local wings: { Wing } = {}
    if gapMax <= wallMin or gapMin >= wallMax then
        table.insert(wings, { minX = wallMin, maxX = wallMax, name = "WallBoard" })
    else
        if gapMin > wallMin + 1 then
            table.insert(wings, {
                minX = wallMin,
                maxX = math.min(gapMin, wallMax),
                name = "WallBoard_Left",
            })
        end
        if gapMax < wallMax - 1 then
            table.insert(wings, {
                minX = math.max(gapMax, wallMin),
                maxX = wallMax,
                name = "WallBoard_Right",
            })
        end
    end

    for _, wing in wings do
        local wingWidth = wing.maxX - wing.minX
        if wingWidth >= 1 then
            local localCenterX = (wing.minX + wing.maxX) / 2
            local wallPart = part(
                wallModel,
                wing.name,
                Vector3.new(wingWidth, wallHeight, WALL_THICKNESS),
                at(wallCenterX, wallHeight / 2 + 0.5, wallCenterZ)
                    * CFrame.Angles(0, yaw, 0)
                    * CFrame.new(localCenterX, 0, 0),
                {
                    color = WALL_PINK,
                    material = Enum.Material.SmoothPlastic,
                }
            )
            fillWallFace(wallPart)
        end
    end
end

part(
    folder,
    "ChudFloor",
    Vector3.new(quadrantSize, 0.35, quadrantSize),
    at(-quadrantSize / 2, 0.18, -quadrantSize / 2),
    {
        color = FLOOR,
        material = Enum.Material.Slate,
    }
)

part(
    folder,
    "MagentaCarpet",
    Vector3.new(PATH_GAP_WIDTH, 0.3, quadrantSize * 0.9),
    at(pathCenterX, 0.4, -quadrantSize / 2),
    {
        color = FRAME_HOT,
        material = Enum.Material.Neon,
    }
)

do
    local title = part(
        folder,
        "TitleBoard",
        Vector3.new(58, 12, 1.4),
        at(-quadrantSize / 2, 9, -quadrantSize * 0.08),
        {
            color = Color3.fromRGB(255, 210, 230),
            material = Enum.Material.Neon,
            canCollide = false,
        }
    )
    addText(title, Enum.NormalId.Front, "WALL OF FAT CHUDS", NAVY)
    addText(title, Enum.NormalId.Back, "BIRTHDAY GIRL ARCHIVE", NAVY)
end

local wallWidth = math.clamp(quadrantSize * 0.72, 70, 110)
local wallHeight = 52
local aisleZ = {
    -quadrantSize * 0.22,
    -quadrantSize * 0.38,
    -quadrantSize * 0.54,
    -quadrantSize * 0.70,
    -quadrantSize * 0.86,
}

for wallIndex = 1, WALL_COUNT do
    local wallModel = Instance.new("Model")
    wallModel.Name = string.format("ChudWall_%02d", wallIndex)
    wallModel:SetAttribute("ChudWall", true)
    wallModel.Parent = folder

    local z = aisleZ[((wallIndex - 1) % #aisleZ) + 1]
    local x = if wallIndex % 2 == 1 then -quadrantSize * 0.32 else -quadrantSize * 0.68
    local yaw = math.rad(180)

    placeWallWithPathGap(wallModel, wallWidth, wallHeight, x, z, yaw)
end

-- Perimeter gallery on the outer west edge so the quadrant reads as a full photo room.
do
    local perimeter = Instance.new("Model")
    perimeter.Name = "PerimeterChudWall"
    perimeter:SetAttribute("ChudWall", true)
    perimeter.Parent = folder

    local wallPart = part(
        perimeter,
        "WallBoard",
        Vector3.new(quadrantSize * 0.92, wallHeight, WALL_THICKNESS),
        -- Keep the gallery just inside the hedge rim instead of embedding it in the rim wall.
        at(-quadrantSize + 7, wallHeight / 2 + 0.5, -quadrantSize / 2)
            * CFrame.Angles(0, math.rad(90), 0),
        {
            color = WALL_PINK,
            material = Enum.Material.SmoothPlastic,
        }
    )

    fillWallFace(wallPart)
end

folder:SetAttribute("PhotoSlotCount", slotIndex)
folder:SetAttribute("FilledPhotoCount", slotIndex)
folder:SetAttribute("ReferencePortraitCount", #WALL_PORTRAIT_STYLES)
folder:SetAttribute("ArtMode", "NativeShapesOnly")
