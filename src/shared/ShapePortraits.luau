--!strict

-- Shape-only portraits based on the game's local reference photos.
-- This module deliberately uses Frames, corners, strokes, and gradients only:
-- no uploaded images, textures, decals, EditableImages, or asset IDs.

export type Style = "HotDog" | "Snack" | "BigHead" | "Hoodie" | "Duo" | "Rambo" | "Gigi"

local ShapePortraits = {}

local WALL_STYLES: { Style } = { "HotDog", "Snack", "BigHead", "Hoodie", "Duo" }
ShapePortraits.wallStyles = table.freeze(WALL_STYLES)

local HAIR = Color3.fromRGB(30, 25, 29)
local SKIN = Color3.fromRGB(177, 119, 91)
local SKIN_LIGHT = Color3.fromRGB(205, 148, 113)
local SKIN_SHADOW = Color3.fromRGB(135, 83, 67)
local WHITE = Color3.fromRGB(250, 248, 244)

local function shape(
    parent: Instance,
    name: string,
    x: number,
    y: number,
    width: number,
    height: number,
    color: Color3,
    roundness: number?,
    rotation: number?,
    zIndex: number?
): Frame
    local item = Instance.new("Frame")
    item.Name = name
    item.AnchorPoint = Vector2.new(0.5, 0.5)
    item.Position = UDim2.fromScale(x + width / 2, y + height / 2)
    item.Size = UDim2.fromScale(width, height)
    item.BackgroundColor3 = color
    item.BorderSizePixel = 0
    item.Rotation = rotation or 0
    item.ZIndex = zIndex or 1
    item.Parent = parent

    if roundness and roundness > 0 then
        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(math.clamp(roundness, 0, 1), 0)
        corner.Parent = item
    end

    return item
end

local function gradient(item: GuiObject, top: Color3, bottom: Color3, rotation: number?)
    local fill = Instance.new("UIGradient")
    fill.Color = ColorSequence.new(top, bottom)
    fill.Rotation = rotation or 90
    fill.Parent = item
end

local function outline(item: GuiObject, color: Color3, thickness: number, transparency: number?)
    local stroke = Instance.new("UIStroke")
    stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    stroke.Color = color
    stroke.Thickness = thickness
    stroke.Transparency = transparency or 0
    stroke.Parent = item
end

local function line(
    parent: Instance,
    name: string,
    x1: number,
    y1: number,
    x2: number,
    y2: number,
    thickness: number,
    color: Color3,
    zIndex: number?
): Frame
    local dx = x2 - x1
    local dy = y2 - y1
    local length = math.sqrt(dx * dx + dy * dy)
    return shape(
        parent,
        name,
        (x1 + x2 - length) / 2,
        (y1 + y2 - thickness) / 2,
        length,
        thickness,
        color,
        1,
        math.deg(math.atan2(dy, dx)),
        zIndex
    )
end

local function ring(
    parent: Instance,
    name: string,
    x: number,
    y: number,
    width: number,
    height: number,
    color: Color3,
    thickness: number,
    zIndex: number?
): Frame
    local item = shape(parent, name, x, y, width, height, color, 1, 0, zIndex)
    item.BackgroundTransparency = 1
    outline(item, color, thickness)
    return item
end

local function eye(parent: Instance, x: number, y: number, scale: number, zIndex: number)
    local white = shape(parent, "EyeWhite", x, y, 0.065 * scale, 0.04 * scale, WHITE, 1, 0, zIndex)
    outline(white, Color3.fromRGB(98, 67, 58), 1, 0.35)
    shape(
        parent,
        "Iris",
        x + 0.024 * scale,
        y + 0.008 * scale,
        0.026 * scale,
        0.026 * scale,
        Color3.fromRGB(55, 37, 31),
        1,
        0,
        zIndex + 1
    )
    shape(
        parent,
        "Catchlight",
        x + 0.031 * scale,
        y + 0.011 * scale,
        0.008 * scale,
        0.008 * scale,
        WHITE,
        1,
        0,
        zIndex + 2
    )
end

local function glasses(
    parent: Instance,
    leftX: number,
    rightX: number,
    y: number,
    width: number,
    height: number,
    zIndex: number
)
    ring(parent, "GlassesLeft", leftX, y, width, height, Color3.fromRGB(45, 37, 39), 3, zIndex)
    ring(parent, "GlassesRight", rightX, y, width, height, Color3.fromRGB(45, 37, 39), 3, zIndex)
    line(
        parent,
        "GlassesBridge",
        leftX + width,
        y + height * 0.45,
        rightX,
        y + height * 0.45,
        0.009,
        Color3.fromRGB(45, 37, 39),
        zIndex
    )
end

local function faceDetails(
    parent: Instance,
    x: number,
    y: number,
    scale: number,
    withGlasses: boolean
)
    eye(parent, x + 0.055 * scale, y + 0.095 * scale, scale, 15)
    eye(parent, x + 0.153 * scale, y + 0.095 * scale, scale, 15)
    shape(
        parent,
        "Nose",
        x + 0.119 * scale,
        y + 0.14 * scale,
        0.026 * scale,
        0.038 * scale,
        SKIN_SHADOW,
        1,
        -5,
        16
    )
    local mouth = shape(
        parent,
        "Mouth",
        x + 0.095 * scale,
        y + 0.19 * scale,
        0.085 * scale,
        0.025 * scale,
        Color3.fromRGB(105, 46, 52),
        1,
        3,
        16
    )
    shape(mouth, "LipShine", 0.22, 0.12, 0.56, 0.2, Color3.fromRGB(242, 178, 168), 1, 0, 17)

    if withGlasses then
        glasses(
            parent,
            x + 0.034 * scale,
            x + 0.132 * scale,
            y + 0.073 * scale,
            0.092 * scale,
            0.085 * scale,
            19
        )
    end
end

local function addCloud(parent: Instance, x: number, y: number, scale: number)
    shape(parent, "Cloud", x, y + 0.014 * scale, 0.14 * scale, 0.035 * scale, WHITE, 1, 0, 2)
    shape(parent, "Cloud", x + 0.03 * scale, y, 0.06 * scale, 0.06 * scale, WHITE, 1, 0, 2)
    shape(
        parent,
        "Cloud",
        x + 0.072 * scale,
        y + 0.004 * scale,
        0.05 * scale,
        0.052 * scale,
        WHITE,
        1,
        0,
        2
    )
end

local function addBike(parent: Instance, x: number, y: number, scale: number, color: Color3)
    ring(parent, "BikeWheel", x, y, 0.15 * scale, 0.15 * scale, color, 2, 4)
    ring(parent, "BikeWheel", x + 0.2 * scale, y, 0.15 * scale, 0.15 * scale, color, 2, 4)
    line(
        parent,
        "BikeFrame",
        x + 0.075 * scale,
        y + 0.075 * scale,
        x + 0.17 * scale,
        y + 0.02 * scale,
        0.008,
        color,
        4
    )
    line(
        parent,
        "BikeFrame",
        x + 0.075 * scale,
        y + 0.075 * scale,
        x + 0.2 * scale,
        y + 0.075 * scale,
        0.008,
        color,
        4
    )
    line(
        parent,
        "BikeFrame",
        x + 0.17 * scale,
        y + 0.02 * scale,
        x + 0.2 * scale,
        y + 0.075 * scale,
        0.008,
        color,
        4
    )
end

local function renderHotDog(canvas: Frame)
    canvas.BackgroundColor3 = Color3.fromRGB(77, 113, 164)
    addCloud(canvas, 0.04, 0.12, 0.9)
    addCloud(canvas, 0.58, 0.08, 1.1)
    shape(canvas, "StoreRail", 0, 0.22, 1, 0.035, Color3.fromRGB(224, 219, 205), 0, 0, 3)
    addBike(canvas, 0.03, 0.26, 0.8, Color3.fromRGB(30, 31, 32))
    addBike(canvas, 0.51, 0.25, 0.9, Color3.fromRGB(37, 39, 42))
    shape(canvas, "Floor", 0, 0.43, 1, 0.57, Color3.fromRGB(235, 230, 218), 0, 0, 1)

    line(canvas, "LeftArm", 0.48, 0.58, 0.05, 0.43, 0.07, SKIN_LIGHT, 9)
    shape(canvas, "LeftHand", 0.015, 0.39, 0.09, 0.08, SKIN_LIGHT, 1, -18, 10)
    line(canvas, "LeftLeg", 0.48, 0.84, 0.39, 0.99, 0.07, SKIN, 7)
    line(canvas, "RightLeg", 0.64, 0.84, 0.77, 0.99, 0.07, SKIN, 7)

    local bun =
        shape(canvas, "HotDogBun", 0.36, 0.43, 0.44, 0.48, Color3.fromRGB(204, 137, 79), 0.48, 4, 8)
    gradient(bun, Color3.fromRGB(239, 187, 117), Color3.fromRGB(168, 91, 52), 0)
    local sausage =
        shape(canvas, "Sausage", 0.46, 0.42, 0.25, 0.52, Color3.fromRGB(158, 68, 67), 0.5, 4, 9)
    gradient(sausage, Color3.fromRGB(213, 112, 105), Color3.fromRGB(125, 50, 56), 0)

    for index = 0, 6 do
        shape(
            canvas,
            "Lettuce",
            0.405 + (index % 2) * 0.265,
            0.49 + index * 0.055,
            0.055,
            0.04,
            if index % 2 == 0 then Color3.fromRGB(85, 127, 51) else Color3.fromRGB(119, 157, 62),
            1,
            index * 17,
            10
        )
    end

    for index = 0, 5 do
        line(
            canvas,
            "Mustard",
            0.555 + (if index % 2 == 0 then -0.035 else 0.035),
            0.64 + index * 0.04,
            0.555 + (if index % 2 == 0 then 0.035 else -0.035),
            0.68 + index * 0.04,
            0.026,
            Color3.fromRGB(255, 211, 24),
            12
        )
    end

    local hood = shape(
        canvas,
        "HotDogHood",
        0.435,
        0.42,
        0.28,
        0.26,
        Color3.fromRGB(185, 88, 78),
        0.5,
        3,
        13
    )
    outline(hood, Color3.fromRGB(126, 58, 55), 2, 0.3)
    shape(canvas, "Face", 0.485, 0.47, 0.18, 0.16, SKIN_LIGHT, 1, 2, 14)
    faceDetails(canvas, 0.475, 0.45, 0.66, false)
    line(canvas, "RightArm", 0.68, 0.62, 0.79, 0.74, 0.065, SKIN_LIGHT, 15)
    line(canvas, "RightForearm", 0.79, 0.74, 0.68, 0.59, 0.06, SKIN_LIGHT, 15)
end

local function renderSnack(canvas: Frame)
    canvas.BackgroundColor3 = Color3.fromRGB(247, 245, 239)
    shape(canvas, "Shadow", 0.09, 0.88, 0.82, 0.04, Color3.fromRGB(213, 207, 201), 1, 0, 2)
    local sweater =
        shape(canvas, "Sweater", 0.12, 0.49, 0.76, 0.45, Color3.fromRGB(25, 43, 65), 0.3, 0, 5)
    gradient(sweater, Color3.fromRGB(38, 62, 87), Color3.fromRGB(15, 25, 42), 90)
    shape(canvas, "HairBack", 0.27, 0.19, 0.46, 0.46, HAIR, 0.45, 0, 7)
    shape(canvas, "Face", 0.36, 0.22, 0.28, 0.31, SKIN_LIGHT, 1, 0, 9)
    shape(canvas, "HairTop", 0.33, 0.17, 0.34, 0.14, HAIR, 0.5, -2, 11)
    shape(canvas, "HairSide", 0.31, 0.24, 0.08, 0.35, HAIR, 1, 4, 11)
    shape(canvas, "HairSide", 0.61, 0.24, 0.07, 0.36, HAIR, 1, -5, 11)
    faceDetails(canvas, 0.37, 0.22, 0.92, true)
    shape(
        canvas,
        "SurprisedMouth",
        0.475,
        0.437,
        0.045,
        0.035,
        Color3.fromRGB(91, 40, 42),
        1,
        0,
        20
    )

    line(canvas, "LeftArm", 0.2, 0.69, 0.43, 0.72, 0.12, Color3.fromRGB(32, 51, 73), 8)
    line(canvas, "RightArm", 0.8, 0.69, 0.57, 0.72, 0.12, Color3.fromRGB(32, 51, 73), 8)
    shape(canvas, "LeftHand", 0.36, 0.65, 0.15, 0.13, SKIN_LIGHT, 1, 14, 12)
    shape(canvas, "RightHand", 0.51, 0.65, 0.15, 0.13, SKIN_LIGHT, 1, -14, 12)
    shape(canvas, "Snack", 0.445, 0.65, 0.12, 0.13, Color3.fromRGB(220, 109, 82), 0.35, 0, 14)
    shape(canvas, "Leaf", 0.45, 0.625, 0.07, 0.05, Color3.fromRGB(82, 146, 59), 1, -12, 15)
    shape(canvas, "Leaf", 0.49, 0.62, 0.075, 0.045, Color3.fromRGB(115, 166, 67), 1, 14, 15)
end

local function renderBigHead(canvas: Frame)
    canvas.BackgroundColor3 = Color3.fromRGB(5, 5, 7)
    shape(canvas, "Jeans", 0.38, 0.83, 0.24, 0.19, Color3.fromRGB(75, 92, 101), 0.08, 0, 4)
    local sweater = shape(
        canvas,
        "CableSweater",
        0.2,
        0.55,
        0.6,
        0.4,
        Color3.fromRGB(211, 211, 199),
        0.14,
        0,
        5
    )
    gradient(sweater, Color3.fromRGB(235, 235, 222), Color3.fromRGB(169, 173, 167), 0)
    for index = 0, 5 do
        line(
            canvas,
            "Knit",
            0.27 + index * 0.085,
            0.59,
            0.25 + index * 0.085,
            0.89,
            0.008,
            Color3.fromRGB(150, 154, 149),
            6
        )
    end

    shape(canvas, "HairBack", 0.18, -0.04, 0.64, 0.7, HAIR, 0.4, 0, 7)
    local face = shape(canvas, "BigFace", 0.25, -0.02, 0.5, 0.58, SKIN_LIGHT, 1, 0, 9)
    gradient(face, Color3.fromRGB(222, 164, 124), Color3.fromRGB(162, 101, 82), 0)
    shape(canvas, "ForeheadShine", 0.38, 0.02, 0.16, 0.25, Color3.fromRGB(243, 199, 158), 1, -5, 10).BackgroundTransparency =
        0.58
    shape(canvas, "HairTop", 0.22, -0.06, 0.57, 0.24, HAIR, 0.4, 0, 11)
    shape(canvas, "HairSide", 0.2, 0.12, 0.11, 0.56, HAIR, 1, 3, 12)
    shape(canvas, "HairSide", 0.7, 0.12, 0.1, 0.55, HAIR, 1, -3, 12)
    eye(canvas, 0.315, 0.235, 1.45, 15)
    eye(canvas, 0.545, 0.235, 1.45, 15)
    glasses(canvas, 0.275, 0.515, 0.18, 0.205, 0.19, 20)
    shape(canvas, "Nose", 0.47, 0.34, 0.06, 0.09, SKIN_SHADOW, 1, -4, 18)
    local mouth =
        shape(canvas, "Mouth", 0.39, 0.44, 0.22, 0.06, Color3.fromRGB(91, 38, 43), 1, 2, 19)
    shape(mouth, "Teeth", 0.15, 0.05, 0.7, 0.35, WHITE, 1, 0, 20)
end

local function renderHoodie(canvas: Frame)
    canvas.BackgroundColor3 = Color3.fromRGB(249, 248, 245)
    shape(canvas, "OtherShoulder", 0.73, 0.38, 0.35, 0.62, Color3.fromRGB(32, 30, 33), 0.2, 10, 3)
    shape(canvas, "HoodieBody", 0.08, 0.54, 0.64, 0.48, Color3.fromRGB(204, 207, 199), 0.16, 0, 5)
    line(canvas, "Zipper", 0.4, 0.58, 0.43, 0.98, 0.008, Color3.fromRGB(133, 135, 130), 7)
    shape(canvas, "Collar", 0.31, 0.5, 0.23, 0.11, Color3.fromRGB(228, 229, 219), 0.3, 0, 8)
    shape(canvas, "HairBack", 0.2, 0.12, 0.43, 0.58, HAIR, 0.35, 8, 7)
    shape(canvas, "Face", 0.27, 0.17, 0.3, 0.34, SKIN_LIGHT, 1, 8, 9)
    shape(canvas, "HairTop", 0.235, 0.1, 0.4, 0.16, HAIR, 0.5, 8, 11)
    shape(canvas, "HairSide", 0.2, 0.2, 0.09, 0.48, HAIR, 1, 9, 12)
    shape(canvas, "HairSide", 0.54, 0.2, 0.09, 0.52, HAIR, 1, 6, 12)
    faceDetails(canvas, 0.275, 0.18, 0.98, true)
end

local function banner(parent: Instance, x: number, text: string)
    local pennant =
        shape(parent, "Banner", x, 0.03, 0.14, 0.14, Color3.fromRGB(236, 222, 196), 0.08, 0, 4)
    local label = Instance.new("TextLabel")
    label.Name = "BannerText"
    label.Size = UDim2.fromScale(1, 1)
    label.BackgroundTransparency = 1
    label.Font = Enum.Font.GothamBold
    label.Text = text
    label.TextColor3 = Color3.fromRGB(105, 62, 50)
    label.TextScaled = true
    label.ZIndex = 5
    label.Parent = pennant
end

local function renderDuo(canvas: Frame)
    canvas.BackgroundColor3 = Color3.fromRGB(194, 188, 175)
    shape(canvas, "Ceiling", 0, 0, 1, 0.12, Color3.fromRGB(237, 235, 223), 0, 0, 1)
    shape(canvas, "BackWall", 0, 0.12, 1, 0.45, Color3.fromRGB(144, 128, 110), 0, 0, 1)
    shape(canvas, "Door", 0.02, 0.18, 0.22, 0.37, Color3.fromRGB(125, 89, 61), 0.02, 0, 2)
    shape(canvas, "Cabinet", 0.71, 0.16, 0.25, 0.38, Color3.fromRGB(209, 202, 181), 0.02, 0, 2)
    banner(canvas, 0.28, "2024")
    banner(canvas, 0.45, "CHAMP")
    banner(canvas, 0.62, "2024")

    shape(canvas, "LeftShirt", -0.05, 0.63, 0.63, 0.42, Color3.fromRGB(222, 211, 187), 0.25, 0, 5)
    shape(canvas, "RightJacket", 0.48, 0.59, 0.62, 0.46, Color3.fromRGB(35, 35, 37), 0.2, 0, 5)
    line(canvas, "JacketZip", 0.74, 0.62, 0.78, 1, 0.009, Color3.fromRGB(151, 151, 148), 7)

    shape(canvas, "LeftHair", 0.12, 0.28, 0.36, 0.4, HAIR, 0.45, -6, 7)
    shape(canvas, "LeftFace", 0.16, 0.31, 0.28, 0.3, SKIN_LIGHT, 1, -6, 9)
    shape(canvas, "LeftHairTop", 0.13, 0.25, 0.34, 0.14, HAIR, 0.5, -6, 11)
    faceDetails(canvas, 0.165, 0.305, 0.88, false)

    shape(canvas, "RightHair", 0.5, 0.25, 0.39, 0.48, HAIR, 0.4, 7, 7)
    shape(canvas, "RightFace", 0.57, 0.3, 0.27, 0.31, SKIN, 1, 7, 9)
    shape(canvas, "RightHairTop", 0.52, 0.23, 0.36, 0.15, HAIR, 0.5, 7, 11)
    shape(canvas, "RightHairSide", 0.52, 0.36, 0.07, 0.36, HAIR, 1, 8, 12)
    shape(canvas, "RightHairSide", 0.82, 0.33, 0.07, 0.39, HAIR, 1, 5, 12)
    faceDetails(canvas, 0.57, 0.3, 0.88, true)
end

local function dogEye(parent: Instance, x: number, y: number, scale: number, zIndex: number)
    local outer = shape(
        parent,
        "DogEye",
        x,
        y,
        0.12 * scale,
        0.14 * scale,
        Color3.fromRGB(28, 23, 20),
        1,
        0,
        zIndex
    )
    outline(outer, Color3.fromRGB(111, 76, 53), 2, 0.25)
    shape(
        parent,
        "DogIris",
        x + 0.03 * scale,
        y + 0.032 * scale,
        0.06 * scale,
        0.075 * scale,
        Color3.fromRGB(67, 48, 38),
        1,
        0,
        zIndex + 1
    )
    shape(
        parent,
        "DogGlint",
        x + 0.045 * scale,
        y + 0.042 * scale,
        0.024 * scale,
        0.027 * scale,
        WHITE,
        1,
        0,
        zIndex + 2
    )
end

local function renderRambo(canvas: Frame)
    canvas.BackgroundColor3 = Color3.fromRGB(202, 211, 207)
    shape(canvas, "Window", 0.65, 0.08, 0.35, 0.37, Color3.fromRGB(226, 239, 238), 0, 0, 1)
    shape(canvas, "Couch", 0, 0.68, 1, 0.32, Color3.fromRGB(73, 75, 78), 0.1, 0, 2)
    shape(canvas, "LeftEar", -0.03, 0.12, 0.32, 0.42, Color3.fromRGB(74, 38, 28), 0.6, -32, 5)
    shape(canvas, "LeftEarInner", 0.02, 0.16, 0.2, 0.28, Color3.fromRGB(139, 81, 62), 0.7, -32, 6)
    shape(canvas, "RightEar", 0.72, 0.12, 0.25, 0.43, Color3.fromRGB(15, 15, 17), 0.7, 21, 5)
    local head =
        shape(canvas, "DogHead", 0.18, 0.04, 0.63, 0.78, Color3.fromRGB(20, 20, 21), 0.45, 0, 7)
    gradient(head, Color3.fromRGB(35, 35, 36), Color3.fromRGB(5, 5, 6), 90)
    shape(canvas, "Brow", 0.27, 0.22, 0.13, 0.09, Color3.fromRGB(151, 86, 50), 1, -8, 9)
    shape(canvas, "Brow", 0.61, 0.22, 0.13, 0.09, Color3.fromRGB(151, 86, 50), 1, 8, 9)
    dogEye(canvas, 0.26, 0.3, 1, 10)
    dogEye(canvas, 0.6, 0.3, 1, 10)
    shape(canvas, "MuzzleRust", 0.32, 0.39, 0.36, 0.43, Color3.fromRGB(148, 80, 47), 0.45, 0, 8)
    shape(canvas, "LongMuzzle", 0.36, 0.37, 0.29, 0.47, Color3.fromRGB(103, 61, 46), 0.42, 0, 11)
    shape(canvas, "Nose", 0.34, 0.69, 0.33, 0.2, Color3.fromRGB(27, 25, 26), 0.5, 0, 13)
    shape(canvas, "NoseShine", 0.41, 0.72, 0.11, 0.045, Color3.fromRGB(83, 77, 75), 1, -8, 14)
    shape(canvas, "Tongue", 0.64, 0.77, 0.19, 0.2, Color3.fromRGB(211, 111, 125), 1, 23, 12)
    line(canvas, "Collar", 0.18, 0.69, 0.48, 0.94, 0.045, Color3.fromRGB(49, 49, 53), 15)
end

local function renderGigi(canvas: Frame)
    canvas.BackgroundColor3 = Color3.fromRGB(221, 210, 194)
    shape(canvas, "Blanket", -0.05, 0.62, 1.1, 0.44, Color3.fromRGB(239, 231, 213), 0.25, 0, 1)
    shape(canvas, "LeftEar", 0.02, 0.12, 0.28, 0.52, Color3.fromRGB(45, 31, 25), 0.7, 13, 5)
    shape(canvas, "RightEar", 0.72, 0.12, 0.27, 0.52, Color3.fromRGB(43, 31, 25), 0.7, -13, 5)
    local head =
        shape(canvas, "DogHead", 0.13, 0.02, 0.74, 0.83, Color3.fromRGB(121, 100, 85), 0.48, 0, 7)
    gradient(head, Color3.fromRGB(157, 137, 119), Color3.fromRGB(91, 68, 56), 90)
    for index = 0, 5 do
        line(
            canvas,
            "FurMark",
            0.29 + index * 0.07,
            0.08,
            0.26 + index * 0.08,
            0.42,
            0.016,
            if index % 2 == 0 then Color3.fromRGB(193, 177, 154) else Color3.fromRGB(91, 70, 59),
            8
        ).BackgroundTransparency =
            0.35
    end
    dogEye(canvas, 0.2, 0.25, 1.15, 10)
    dogEye(canvas, 0.64, 0.25, 1.15, 10)
    shape(canvas, "Muzzle", 0.19, 0.38, 0.62, 0.48, Color3.fromRGB(173, 151, 130), 0.48, 0, 9)
    local nose =
        shape(canvas, "BigNose", 0.25, 0.46, 0.5, 0.34, Color3.fromRGB(29, 26, 24), 0.5, 0, 13)
    gradient(nose, Color3.fromRGB(69, 62, 55), Color3.fromRGB(12, 11, 10), 90)
    shape(canvas, "Nostril", 0.31, 0.59, 0.11, 0.075, Color3.fromRGB(5, 5, 5), 1, -8, 14)
    shape(canvas, "Nostril", 0.58, 0.59, 0.11, 0.075, Color3.fromRGB(5, 5, 5), 1, 8, 14)
    shape(canvas, "NoseGlint", 0.36, 0.51, 0.16, 0.05, Color3.fromRGB(115, 106, 94), 1, -8, 15).BackgroundTransparency =
        0.32
    line(canvas, "Mouth", 0.34, 0.82, 0.66, 0.82, 0.018, Color3.fromRGB(54, 37, 31), 12)
end

local RENDERERS: { [string]: (Frame) -> () } = {
    HotDog = renderHotDog,
    Snack = renderSnack,
    BigHead = renderBigHead,
    Hoodie = renderHoodie,
    Duo = renderDuo,
    Rambo = renderRambo,
    Gigi = renderGigi,
}

function ShapePortraits.render(parent: GuiObject, style: string): Frame
    local canvas = Instance.new("Frame")
    canvas.Name = style .. "ShapePortrait"
    canvas.Size = UDim2.fromScale(1, 1)
    canvas.BackgroundColor3 = Color3.fromRGB(238, 232, 222)
    canvas.BorderSizePixel = 0
    canvas.ClipsDescendants = true
    canvas.Parent = parent

    local renderer = RENDERERS[style]
    assert(renderer, string.format("Unknown shape portrait style: %s", style))
    renderer(canvas)
    return canvas
end

return table.freeze(ShapePortraits)
