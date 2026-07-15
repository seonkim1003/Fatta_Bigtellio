--!strict

-- The first half of the fourth chunk (-X, +Z) is a deliberately dense classroom.
-- Everything is sized from the grass plate so the room survives a world rescale.

local FOLDER_NAME = "FourthChunkClassroom"
local LAYOUT_VERSION = 4

local CREAM = Color3.fromRGB(244, 232, 205)
local WALL_GREEN = Color3.fromRGB(174, 201, 177)
local DARK_GREEN = Color3.fromRGB(43, 82, 63)
local WOOD = Color3.fromRGB(137, 88, 55)
local DARK_WOOD = Color3.fromRGB(83, 53, 38)
local METAL = Color3.fromRGB(91, 105, 115)
local NAVY = Color3.fromRGB(35, 53, 78)
local GOLD = Color3.fromRGB(239, 184, 63)
local RED = Color3.fromRGB(196, 72, 68)
local BLUE = Color3.fromRGB(67, 133, 190)
local PAPER = Color3.fromRGB(255, 249, 224)

type PartOptions = {
    color: Color3?,
    material: Enum.Material?,
    transparency: number?,
    canCollide: boolean?,
}

local world = workspace:WaitForChild("World")
local grass = world:FindFirstChild("Grassplate", true)
assert(grass and grass:IsA("BasePart"), "World.Grassplate is required for the classroom")

local previous = world:FindFirstChild(FOLDER_NAME)
if previous then
    previous:Destroy()
end

local folder = Instance.new("Folder")
folder.Name = FOLDER_NAME
folder:SetAttribute("Quadrant", "NegativeXPositiveZ")
folder:SetAttribute("ChunkPart", 1)
folder:SetAttribute("Theme", "Classroom")
folder:SetAttribute("LayoutVersion", LAYOUT_VERSION)
folder.Parent = world

local quadrantSize = math.min(grass.Size.X, grass.Size.Z) / 2
local floorY = grass.Size.Y / 2
local roomMinX = -quadrantSize + 5
local roomMaxX = -5
local roomMinZ = 5
local roomMaxZ = quadrantSize / 2 - 5
local roomWidth = roomMaxX - roomMinX
local roomDepth = roomMaxZ - roomMinZ
local roomCenterX = (roomMinX + roomMaxX) / 2
local roomCenterZ = (roomMinZ + roomMaxZ) / 2
local wallHeight = math.clamp(roomDepth * 0.27, 28, 38)
local wallThickness = 2
local wallDecorGap = 0.1
local westWallThickness = 0.4
local westWallCenterX = roomMinX + wallThickness / 2 + 0.25
local westWallInteriorX = westWallCenterX + westWallThickness / 2
local eastWallInteriorX = roomMaxX - wallThickness / 2
local frontWallInteriorZ = roomMinZ + wallThickness / 2
local backWallInteriorZ = roomMaxZ - wallThickness / 2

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
    item.TopSurface = Enum.SurfaceType.Smooth
    item.BottomSurface = Enum.SurfaceType.Smooth
    item.Parent = parent
    return item
end

local function model(name: string): Model
    local result = Instance.new("Model")
    result.Name = name
    result.Parent = folder
    return result
end

local function addText(target: BasePart, face: Enum.NormalId, text: string, color: Color3)
    local surface = Instance.new("SurfaceGui")
    surface.Name = "ClassroomText"
    surface.Face = face
    surface.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
    surface.PixelsPerStud = 32
    surface.LightInfluence = 0.1
    surface.Parent = target

    local label = Instance.new("TextLabel")
    label.Size = UDim2.fromScale(1, 1)
    label.BackgroundTransparency = 1
    label.Text = text
    label.TextColor3 = color
    label.TextScaled = true
    label.TextWrapped = true
    label.Font = Enum.Font.GothamBold
    label.Parent = surface
end

local floor = part(
    folder,
    "ClassroomFloor",
    Vector3.new(roomWidth, 0.5, roomDepth),
    at(roomCenterX, 0.25, roomCenterZ),
    { color = Color3.fromRGB(198, 170, 121), material = Enum.Material.WoodPlanks }
)
floor:SetAttribute("ClassroomFloor", true)

part(
    folder,
    "Ceiling",
    Vector3.new(roomWidth, 1, roomDepth),
    at(roomCenterX, wallHeight, roomCenterZ),
    { color = CREAM, material = Enum.Material.Plaster }
)

-- The perimeter nearly fills the entire first half. The east wall has a broad entry.
part(
    folder,
    "FrontWall",
    Vector3.new(roomWidth, wallHeight, wallThickness),
    at(roomCenterX, wallHeight / 2, roomMinZ),
    { color = WALL_GREEN, material = Enum.Material.Plaster }
)
part(
    folder,
    "BackWall",
    Vector3.new(roomWidth, wallHeight, wallThickness),
    at(roomCenterX, wallHeight / 2, roomMaxZ),
    { color = WALL_GREEN, material = Enum.Material.Plaster }
)
part(
    folder,
    "WestWall",
    Vector3.new(westWallThickness, wallHeight, roomDepth),
    at(westWallCenterX, wallHeight / 2, roomCenterZ),
    {
        color = WALL_GREEN,
        material = Enum.Material.Plaster,
        canCollide = false,
    }
)

-- Put the entrance behind the final desk row so a straight, full-width route stays open.
local entranceCenterZ = roomMinZ + roomDepth * 0.86
local entranceWidth = math.clamp(roomDepth * 0.18, 16, 24)
local eastFrontDepth = entranceCenterZ - entranceWidth / 2 - roomMinZ
local eastBackDepth = roomMaxZ - (entranceCenterZ + entranceWidth / 2)
part(
    folder,
    "EastWallFront",
    Vector3.new(wallThickness, wallHeight, eastFrontDepth),
    at(roomMaxX, wallHeight / 2, roomMinZ + eastFrontDepth / 2),
    { color = WALL_GREEN, material = Enum.Material.Plaster }
)
part(
    folder,
    "EastWallBack",
    Vector3.new(wallThickness, wallHeight, eastBackDepth),
    at(roomMaxX, wallHeight / 2, roomMaxZ - eastBackDepth / 2),
    { color = WALL_GREEN, material = Enum.Material.Plaster }
)
part(
    folder,
    "EntryHeader",
    Vector3.new(wallThickness, wallHeight - 14, entranceWidth),
    at(roomMaxX, 14 + (wallHeight - 14) / 2, entranceCenterZ),
    { color = WALL_GREEN, material = Enum.Material.Plaster }
)

-- Open doors and a bright runner make the entrance readable from the neighboring quadrant.
part(
    folder,
    "ExteriorWelcomeMat",
    Vector3.new(28, 0.25, entranceWidth - 4),
    at(roomMaxX + 1, 0.65, entranceCenterZ),
    { color = GOLD, material = Enum.Material.Fabric, canCollide = false }
)
part(
    folder,
    "EntranceRunner",
    Vector3.new(roomWidth * 0.42, 0.2, entranceWidth - 6),
    at(roomMaxX - roomWidth * 0.21, 0.65, entranceCenterZ),
    { color = RED, material = Enum.Material.Fabric, canCollide = false }
)
for side = -1, 1, 2 do
    local edgeZ = entranceCenterZ + side * (entranceWidth / 2 - 0.8)
    part(
        folder,
        "DoorFrame",
        Vector3.new(3, 14, 1.6),
        at(roomMaxX, 7, edgeZ),
        { color = DARK_WOOD, material = Enum.Material.Wood }
    )
    part(
        folder,
        "OpenDoor",
        Vector3.new(10, 12, 1),
        at(roomMaxX - 4.5, 6, edgeZ - side * 4.4),
        { color = WOOD, material = Enum.Material.Wood, canCollide = false }
    )
end

do
    local sign = part(
        folder,
        "ClassroomSign",
        Vector3.new(1, 6, entranceWidth - 2),
        at(eastWallInteriorX - 0.5 - wallDecorGap, wallHeight - 5, entranceCenterZ),
        { color = GOLD, material = Enum.Material.Neon, canCollide = false }
    )
    addText(sign, Enum.NormalId.Right, "CLASSROOM 4-A", NAVY)
end

-- Teaching wall: layered chalkboard, ledge, writing, clock, and teacher station.
do
    local boardWidth = math.min(roomWidth * 0.58, 108)
    local board = part(
        folder,
        "Chalkboard",
        Vector3.new(boardWidth, 15, 1),
        at(roomCenterX, 16, frontWallInteriorZ + 0.5 + wallDecorGap),
        { color = DARK_GREEN, material = Enum.Material.Slate, canCollide = false }
    )
    addText(board, Enum.NormalId.Back, "WELCOME, CLASS!\nTODAY: BIG IDEAS + BIGGER BURGERS", CREAM)
    part(
        folder,
        "ChalkLedge",
        Vector3.new(boardWidth + 3, 0.8, 2.2),
        at(roomCenterX, 8.2, frontWallInteriorZ + 1.1 + wallDecorGap),
        { color = DARK_WOOD }
    )
    for index, color in { CREAM, GOLD, BLUE, RED } do
        part(
            folder,
            "Chalk",
            Vector3.new(2.3, 0.35, 0.35),
            at(roomCenterX - 7 + index * 3, 8.8, frontWallInteriorZ + 1.1),
            { color = color, canCollide = false }
        )
    end

    local clock = part(
        folder,
        "Clock",
        Vector3.new(9, 9, 0.8),
        at(
            roomCenterX + boardWidth / 2 + 9,
            wallHeight - 7,
            frontWallInteriorZ + 0.4 + wallDecorGap
        ),
        { color = PAPER, material = Enum.Material.Neon, canCollide = false }
    )
    addText(clock, Enum.NormalId.Back, "10:10", NAVY)

    local teacher = model("TeacherStation")
    local teacherZ = roomMinZ + roomDepth * 0.18
    part(
        teacher,
        "TeacherDeskTop",
        Vector3.new(math.min(30, roomWidth * 0.18), 2, 10),
        at(roomCenterX, 7, teacherZ),
        { color = WOOD, material = Enum.Material.Wood }
    )
    for side = -1, 1, 2 do
        part(
            teacher,
            "TeacherDeskLeg",
            Vector3.new(2, 6, 8),
            at(roomCenterX + side * 12, 3.5, teacherZ),
            { color = DARK_WOOD }
        )
    end
    part(
        teacher,
        "Apple",
        Vector3.new(2.4, 2.4, 2.4),
        at(roomCenterX - 8, 9.2, teacherZ),
        { color = RED, material = Enum.Material.SmoothPlastic, canCollide = false }
    ).Shape =
        Enum.PartType.Ball
    part(
        teacher,
        "LessonBook",
        Vector3.new(8, 0.8, 6),
        at(roomCenterX + 5, 8.4, teacherZ),
        { color = BLUE, canCollide = false }
    )
end

local function createStudentDesk(row: number, column: number, x: number, z: number)
    local desk = model(string.format("StudentDesk_%02d_%02d", row, column))
    desk:SetAttribute("DeskRow", row)
    desk:SetAttribute("DeskColumn", column)

    part(desk, "Desktop", Vector3.new(15, 1.3, 7.5), at(x, 6.8, z), {
        color = WOOD,
        material = Enum.Material.Wood,
    })
    for side = -1, 1, 2 do
        part(desk, "DeskLeg", Vector3.new(1.2, 6, 1.2), at(x + side * 5.5, 3.5, z), {
            color = METAL,
            material = Enum.Material.Metal,
        })
    end

    local chairZ = z + 6.5
    local seat = Instance.new("Seat")
    seat.Name = "StudentSeat"
    seat.Size = Vector3.new(6, 1.2, 6)
    seat.CFrame = at(x, 4.3, chairZ)
    seat.Anchored = true
    seat.CanCollide = true
    seat.CanTouch = true
    seat.CanQuery = true
    seat.Color = NAVY
    seat.Material = Enum.Material.SmoothPlastic
    seat.TopSurface = Enum.SurfaceType.Smooth
    seat.BottomSurface = Enum.SurfaceType.Smooth
    seat.Parent = desk
    part(desk, "ChairBack", Vector3.new(6, 7, 1), at(x, 7.4, chairZ + 2.6), {
        color = NAVY,
    })
    for side = -1, 1, 2 do
        part(desk, "ChairLeg", Vector3.new(0.9, 4, 0.9), at(x + side * 2.1, 2.1, chairZ), {
            color = METAL,
            material = Enum.Material.Metal,
        })
    end

    local accent = if (row + column) % 3 == 0 then RED elseif column % 2 == 0 then BLUE else GOLD
    part(desk, "Notebook", Vector3.new(6, 0.35, 4.5), at(x - 2, 7.65, z), {
        color = accent,
        canCollide = false,
    })
    part(
        desk,
        "Pencil",
        Vector3.new(0.35, 0.35, 5),
        at(x + 3.6, 7.8, z) * CFrame.Angles(0, 0.25, 0),
        { color = GOLD, canCollide = false }
    )
end

-- Six columns and four rows read as a full classroom while the middle aisle stays generous.
local deskColumns = math.clamp(math.floor(roomWidth / 27), 6, 9)
local deskRows = math.clamp(math.floor(roomDepth / 23), 4, 5)
local deskAreaMinX = roomMinX + 42
local deskAreaMaxX = roomMaxX - 20
local deskAreaMinZ = roomMinZ + roomDepth * 0.31
local deskAreaMaxZ = roomMinZ + roomDepth * 0.7
local deskStepX = (deskAreaMaxX - deskAreaMinX) / (deskColumns - 1)
local deskStepZ = (deskAreaMaxZ - deskAreaMinZ) / (deskRows - 1)

for row = 1, deskRows do
    for column = 1, deskColumns do
        local x = deskAreaMinX + (column - 1) * deskStepX
        local z = deskAreaMinZ + (row - 1) * deskStepZ
        local aisleShift = if column <= deskColumns / 2 then -3 else 3
        createStudentDesk(row, column, x + aisleShift, z)
    end
end

-- West-side library wall with colorful books and low cubbies.
do
    local library = model("ClassLibrary")
    local shelfZ = roomCenterZ + roomDepth * 0.17
    local shelfWidth = math.min(roomDepth * 0.46, 58)
    part(
        library,
        "BookcaseBack",
        Vector3.new(3, 22, shelfWidth),
        at(westWallInteriorX + 1.5 + wallDecorGap, 11.5, shelfZ),
        { color = DARK_WOOD, material = Enum.Material.Wood }
    )
    for shelf = 0, 3 do
        part(
            library,
            "Shelf",
            Vector3.new(6, 1, shelfWidth),
            at(westWallInteriorX + 3 + wallDecorGap, 2.5 + shelf * 6, shelfZ),
            { color = WOOD, material = Enum.Material.Wood }
        )
    end
    local bookColors = { RED, BLUE, GOLD, DARK_GREEN, CREAM }
    for index = 1, 20 do
        local shelf = (index - 1) % 3
        local slot = math.floor((index - 1) / 3)
        local z = shelfZ - shelfWidth / 2 + 5 + slot * 7
        part(
            library,
            "Book",
            Vector3.new(1.4, 4.2, 4.8),
            at(roomMinX + 5.1, 5 + shelf * 6, z),
            { color = bookColors[((index - 1) % #bookColors) + 1], canCollide = false }
        )
    end
end

-- Bright windows and wall displays make the long room feel authored from every angle.
local windowPositions = { 0.18, 0.34, 0.5, 0.68 }
for _, position in windowPositions do
    local z = roomMinZ + roomDepth * position
    local window = part(
        folder,
        "Window",
        Vector3.new(0.8, 12, math.max(10, roomDepth * 0.1)),
        at(eastWallInteriorX - 0.4 - wallDecorGap, wallHeight - 10, z),
        {
            color = Color3.fromRGB(129, 211, 244),
            material = Enum.Material.Glass,
            transparency = 0.2,
            canCollide = false,
        }
    )
    window.Reflectance = 0.08
end

local posterMessages = {
    "BE KIND",
    "STAY CURIOUS",
    "READ MORE",
    "YOU GOT THIS!",
    "ASK BIG QUESTIONS",
}
for index, message in posterMessages do
    local posterWidth = math.min(24, roomWidth * 0.12)
    local x = roomMinX + roomWidth * (index / (#posterMessages + 1))
    local poster = part(
        folder,
        "ClassPoster",
        Vector3.new(posterWidth, 9, 0.6),
        at(x, wallHeight - 8, backWallInteriorZ - 0.3 - wallDecorGap),
        {
            color = if index % 2 == 0 then GOLD else BLUE,
            material = Enum.Material.Neon,
            canCollide = false,
        }
    )
    addText(poster, Enum.NormalId.Front, message, if index % 2 == 0 then NAVY else PAPER)
end

-- A soft reading corner occupies the otherwise empty back-west corner.
do
    local reading = model("ReadingCorner")
    local centerX = roomMinX + 22
    local centerZ = roomMaxZ - 14
    part(reading, "ReadingRug", Vector3.new(34, 0.35, 20), at(centerX, 0.7, centerZ), {
        color = RED,
        material = Enum.Material.Fabric,
    })
    for index = 1, 3 do
        local cushion = part(
            reading,
            "FloorCushion",
            Vector3.new(8, 3, 8),
            at(centerX - 12 + index * 7, 2.2, centerZ),
            {
                color = if index == 1 then GOLD elseif index == 2 then BLUE else DARK_GREEN,
                material = Enum.Material.Fabric,
            }
        )
        cushion.Shape = Enum.PartType.Ball
    end
end

-- Ceiling fixtures provide real interior light, not just bright geometry.
for row = 1, 2 do
    for column = 1, 5 do
        local x = roomMinX + roomWidth * (column / 6)
        local z = roomMinZ + roomDepth * (row / 3)
        local fixture = part(
            folder,
            "CeilingLight",
            Vector3.new(math.min(18, roomWidth * 0.09), 0.7, 4),
            at(x, wallHeight - 1, z),
            {
                color = Color3.fromRGB(255, 244, 194),
                material = Enum.Material.Neon,
                canCollide = false,
            }
        )
        local light = Instance.new("PointLight")
        light.Name = "ClassroomLight"
        light.Color = Color3.fromRGB(255, 238, 190)
        light.Brightness = 0.8
        light.Range = math.min(38, roomDepth * 0.25)
        light.Shadows = false
        light.Parent = fixture
    end
end

folder:SetAttribute("StudentDeskCount", deskRows * deskColumns)
folder:SetAttribute("SeatCount", deskRows * deskColumns)
