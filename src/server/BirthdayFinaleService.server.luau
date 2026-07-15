--!strict

-- Fourth grass quadrant, second half (-X, far +Z past FourthChunkDivider):
-- quiet scenery for the final heartfelt birthday message.
-- Paste your message into FINAL_BIRTHDAY_MESSAGE below (use newlines freely).

local FOLDER_NAME = "BirthdayFinale"
local LAYOUT_VERSION = 2

-- =============================================================================
-- Your final message goes here. Keep line breaks for readability on the board.
-- =============================================================================
local FINAL_BIRTHDAY_MESSAGE = [[
Dear Bella,

I hope this letter does not find you well. I always call you a fat friggin chud and i hate you and all, but you've been one of the real ones that were there for me lately.

You fr two of the four friends that I do have yet you eat as much as like eight people which is crazy. But anyways, you always call, play roblox, and yap with me even though you be throwing strays a bit too much.

Believe it or not Bella, I am grateful. Thank You fat chud.

Sincerely.
Isaac Kim
]]

local TITLE_LINE = "HAPPY BIRTHDAY"
local SUBTITLE_LINE = "a little place just for you"

local ROSE = Color3.fromRGB(255, 140, 170)
local BLUSH = Color3.fromRGB(255, 198, 214)
local CREAM = Color3.fromRGB(255, 244, 230)
local GOLD = Color3.fromRGB(255, 210, 120)
local LAVENDER = Color3.fromRGB(170, 150, 220)
local DEEP_NIGHT = Color3.fromRGB(38, 32, 58)
local SOFT_GREEN = Color3.fromRGB(95, 140, 110)
local WARM_WHITE = Color3.fromRGB(255, 248, 230)
local NAVY = Color3.fromRGB(40, 34, 62)

type PartOptions = {
    color: Color3?,
    material: Enum.Material?,
    shape: Enum.PartType?,
    transparency: number?,
    canCollide: boolean?,
}

local world = workspace:WaitForChild("World")
local grass = world:FindFirstChild("Grassplate", true)
assert(grass and grass:IsA("BasePart"), "World.Grassplate is required for the birthday finale")

local previous = world:FindFirstChild(FOLDER_NAME)
if previous then
    previous:Destroy()
end

local folder = Instance.new("Folder")
folder.Name = FOLDER_NAME
folder:SetAttribute("Quadrant", "NegativeXPositiveZFar")
folder:SetAttribute("Theme", "FinalBirthdayMessage")
folder:SetAttribute("LayoutVersion", LAYOUT_VERSION)
folder.Parent = world

local quadrantSize = math.min(grass.Size.X, grass.Size.Z) / 2
local halfDepth = quadrantSize / 2
local floorY = grass.Size.Y / 2
-- Center of the second half of the fourth chunk (beyond FourthChunkDivider).
local centerX = -quadrantSize / 2
local centerZ = quadrantSize * 0.75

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
    item.CastShadow = true
    item.Parent = parent
    return item
end

local function addPointLight(parent: BasePart, color: Color3, brightness: number, range: number)
    local light = Instance.new("PointLight")
    light.Color = color
    light.Brightness = brightness
    light.Range = range
    light.Shadows = false
    light.Parent = parent
end

local function addWrappedText(
    facePart: BasePart,
    face: Enum.NormalId,
    text: string,
    color: Color3,
    font: Enum.Font,
    paddingScale: number?
)
    local surface = Instance.new("SurfaceGui")
    surface.Name = "MessageSurface"
    surface.Face = face
    surface.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
    surface.PixelsPerStud = 40
    surface.LightInfluence = 0
    surface.AlwaysOnTop = false
    surface.Parent = facePart

    local pad = paddingScale or 0.06
    local label = Instance.new("TextLabel")
    label.Size = UDim2.fromScale(1 - pad * 2, 1 - pad * 2)
    label.Position = UDim2.fromScale(pad, pad)
    label.BackgroundTransparency = 1
    label.Text = text
    label.TextColor3 = color
    label.TextScaled = true
    label.TextWrapped = true
    label.Font = font
    label.Parent = surface
end

local function softSparkles(parent: BasePart)
    local attachment = Instance.new("Attachment")
    attachment.Name = "SparkleAnchor"
    attachment.Parent = parent

    local emitter = Instance.new("ParticleEmitter")
    emitter.Name = "SoftSparkles"
    emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
    emitter.Rate = 6
    emitter.Lifetime = NumberRange.new(1.4, 2.4)
    emitter.Speed = NumberRange.new(0.4, 1.2)
    emitter.SpreadAngle = Vector2.new(30, 30)
    emitter.Rotation = NumberRange.new(0, 360)
    emitter.RotSpeed = NumberRange.new(-20, 20)
    emitter.LightEmission = 0.7
    emitter.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, BLUSH),
        ColorSequenceKeypoint.new(0.5, GOLD),
        ColorSequenceKeypoint.new(1, LAVENDER),
    })
    emitter.Size = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.2),
        NumberSequenceKeypoint.new(0.5, 0.55),
        NumberSequenceKeypoint.new(1, 0),
    })
    emitter.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.2),
        NumberSequenceKeypoint.new(1, 1),
    })
    emitter.Parent = attachment
end

-- Floor for this half only (does not spill into the first half of chunk 4).
part(
    folder,
    "FinaleMeadow",
    Vector3.new(quadrantSize, 0.35, halfDepth),
    at(centerX, 0.18, centerZ),
    {
        color = Color3.fromRGB(55, 70, 78),
        material = Enum.Material.Grass,
    }
)

part(
    folder,
    "SoftMistRug",
    Vector3.new(quadrantSize * 0.82, 0.2, halfDepth * 0.78),
    at(centerX, 0.42, centerZ),
    {
        color = Color3.fromRGB(70, 52, 82),
        material = Enum.Material.Fabric,
    }
)

-- Path from the divider toward the message plaza.
part(
    folder,
    "LanternPath",
    Vector3.new(10, 0.28, halfDepth * 0.72),
    at(centerX, 0.5, centerZ - halfDepth * 0.08),
    {
        color = Color3.fromRGB(210, 180, 140),
        material = Enum.Material.SmoothPlastic,
    }
)

-- Entrance arch near the divider (south edge of this half).
do
    local archZ = quadrantSize / 2 + 8
    local pillarL = part(
        folder,
        "ArchPillarL",
        Vector3.new(3, 18, 3),
        at(centerX - 10, 9.2, archZ),
        { color = BLUSH, material = Enum.Material.SmoothPlastic }
    )
    local pillarR = part(
        folder,
        "ArchPillarR",
        Vector3.new(3, 18, 3),
        at(centerX + 10, 9.2, archZ),
        { color = BLUSH, material = Enum.Material.SmoothPlastic }
    )
    local beam = part(
        folder,
        "ArchBeam",
        Vector3.new(26, 3.2, 3),
        at(centerX, 19.2, archZ),
        { color = ROSE, material = Enum.Material.Neon, canCollide = false }
    )
    addWrappedText(beam, Enum.NormalId.Front, TITLE_LINE, NAVY, Enum.Font.GothamBold, 0.08)
    addWrappedText(beam, Enum.NormalId.Back, TITLE_LINE, NAVY, Enum.Font.GothamBold, 0.08)
    addPointLight(pillarL, BLUSH, 0.75, 20)
    addPointLight(pillarR, BLUSH, 0.75, 20)
    addPointLight(beam, GOLD, 0.85, 24)
end

-- Raised plaza.
local plaza = part(
    folder,
    "MessagePlaza",
    Vector3.new(54, 1.2, 42),
    at(centerX, 0.95, centerZ + halfDepth * 0.08),
    {
        color = Color3.fromRGB(250, 230, 235),
        material = Enum.Material.Marble,
    }
)

part(folder, "PlazaRing", Vector3.new(60, 0.6, 48), at(centerX, 0.55, centerZ + halfDepth * 0.08), {
    color = GOLD,
    material = Enum.Material.Neon,
    canCollide = false,
})

-- Message monument.
do
    local boardZ = centerZ + halfDepth * 0.22
    local pedestal = part(
        folder,
        "MessagePedestal",
        Vector3.new(40, 2.5, 4),
        at(centerX, 2.4, boardZ),
        { color = LAVENDER, material = Enum.Material.SmoothPlastic }
    )

    local board =
        part(folder, "FinalMessageBoard", Vector3.new(48, 28, 1.6), at(centerX, 18, boardZ), {
            color = CREAM,
            material = Enum.Material.SmoothPlastic,
            canCollide = false,
        })
    board:SetAttribute("IsFinalBirthdayMessage", true)
    board:SetAttribute("MessageText", FINAL_BIRTHDAY_MESSAGE)

    local frame =
        part(folder, "MessageFrame", Vector3.new(52, 32, 1.2), at(centerX, 18, boardZ + 0.9), {
            color = ROSE,
            material = Enum.Material.Neon,
            canCollide = false,
        })

    local titleBar =
        part(folder, "MessageTitleBar", Vector3.new(44, 5, 0.8), at(centerX, 30.5, boardZ - 0.2), {
            color = GOLD,
            material = Enum.Material.Neon,
            canCollide = false,
        })

    addWrappedText(titleBar, Enum.NormalId.Front, TITLE_LINE, NAVY, Enum.Font.GothamBold, 0.1)
    addWrappedText(titleBar, Enum.NormalId.Back, TITLE_LINE, NAVY, Enum.Font.GothamBold, 0.1)
    -- Leave the board blank: the heartfelt message is delivered only by the
    -- ScreenGui typewriter, so players are not spoiled by world text first.

    local subtitle =
        part(folder, "SubtitleRibbon", Vector3.new(36, 3.2, 0.7), at(centerX, 5.2, boardZ - 2.2), {
            color = BLUSH,
            material = Enum.Material.Neon,
            canCollide = false,
        })
    addWrappedText(subtitle, Enum.NormalId.Front, SUBTITLE_LINE, NAVY, Enum.Font.Gotham, 0.1)
    addWrappedText(subtitle, Enum.NormalId.Back, SUBTITLE_LINE, NAVY, Enum.Font.Gotham, 0.1)

    addPointLight(board, WARM_WHITE, 1, 32)
    addPointLight(frame, ROSE, 0.45, 24)
    softSparkles(pedestal)
    softSparkles(board)
end

-- Sitting spots facing the message.
for _, side in { -1, 1 } do
    local bench = part(
        folder,
        if side < 0 then "BenchLeft" else "BenchRight",
        Vector3.new(12, 1.2, 3.2),
        at(centerX + side * 18, 1.9, centerZ - 4),
        { color = Color3.fromRGB(160, 110, 90), material = Enum.Material.Wood }
    )
    part(
        folder,
        bench.Name .. "Back",
        Vector3.new(12, 4, 0.8),
        at(centerX + side * 18, 4.2, centerZ - 2.6),
        { color = Color3.fromRGB(140, 95, 80), material = Enum.Material.Wood, canCollide = false }
    )
end

-- Lantern ring around the plaza.
local lanternCount = 8
for index = 1, lanternCount do
    local angle = (index - 1) * (math.pi * 2 / lanternCount)
    local radius = 28
    local lx = centerX + math.cos(angle) * radius
    local lz = centerZ + halfDepth * 0.08 + math.sin(angle) * (radius * 0.72)
    local pole = part(
        folder,
        string.format("LanternPole_%02d", index),
        Vector3.new(1.2, 12, 1.2),
        at(lx, 6.4, lz),
        { color = DEEP_NIGHT, material = Enum.Material.Metal }
    )
    local globe = part(
        folder,
        string.format("LanternGlobe_%02d", index),
        Vector3.new(3.2, 3.2, 3.2),
        at(lx, 13.2, lz),
        {
            color = if index % 2 == 0 then GOLD else BLUSH,
            material = Enum.Material.Neon,
            shape = Enum.PartType.Ball,
            canCollide = false,
        }
    )
    addPointLight(globe, globe.Color, 0.65, 20)
    -- Keep poles collide-on so the space feels anchored.
    pole.CanCollide = true
end

-- Flower clusters lining the path (simple, low-part set decoration).
local function flowerBush(name: string, x: number, z: number, petal: Color3)
    local model = Instance.new("Model")
    model.Name = name
    model.Parent = folder

    part(model, "Foliage", Vector3.new(6, 4, 6), at(x, 2.4, z), {
        color = SOFT_GREEN,
        material = Enum.Material.Grass,
        shape = Enum.PartType.Ball,
        canCollide = false,
    })
    part(model, "Bloom", Vector3.new(3.4, 3.4, 3.4), at(x, 4.8, z), {
        color = petal,
        material = Enum.Material.Neon,
        shape = Enum.PartType.Ball,
        canCollide = false,
    })
end

local flowerColors = { ROSE, BLUSH, LAVENDER, GOLD, Color3.fromRGB(255, 160, 120) }
for index = 1, 10 do
    local side = if index % 2 == 0 then 1 else -1
    local along = (index - 1) / 9
    flowerBush(
        string.format("Flower_%02d", index),
        centerX + side * (9 + (index % 3) * 2.5),
        quadrantSize / 2 + 10 + along * (halfDepth * 0.55),
        flowerColors[((index - 1) % #flowerColors) + 1]
    )
end

-- Soft floating hearts (decorative, non-colliding).
local heartOffsets = {
    Vector3.new(-16, 16, 6),
    Vector3.new(16, 18, 4),
    Vector3.new(-8, 22, 14),
    Vector3.new(10, 20, 12),
    Vector3.new(0, 26, 8),
}
for index, offset in heartOffsets do
    local heart = part(
        folder,
        string.format("HeartAccent_%02d", index),
        Vector3.new(4.5, 4, 1.2),
        at(centerX + offset.X, offset.Y, centerZ + offset.Z)
            * CFrame.Angles(0, math.rad(index * 24), math.rad(18)),
        {
            color = if index % 2 == 0 then ROSE else BLUSH,
            material = Enum.Material.Neon,
            canCollide = false,
        }
    )
    heart.Transparency = 0.15
    addPointLight(heart, heart.Color, 0.3, 12)
end

-- Tiny gift boxes near the plaza front.
for index, side in { -1, 1 } do
    local box = part(
        folder,
        string.format("GiftBox_%d", index),
        Vector3.new(5, 5, 5),
        at(centerX + side * 14, 3.8, centerZ - 10),
        {
            color = if side < 0 then LAVENDER else ROSE,
            material = Enum.Material.SmoothPlastic,
        }
    )
    part(
        folder,
        box.Name .. "Ribbon",
        Vector3.new(5.4, 1.1, 1.1),
        at(centerX + side * 14, 5.2, centerZ - 10),
        { color = GOLD, material = Enum.Material.Neon, canCollide = false }
    )
    part(
        folder,
        box.Name .. "Bow",
        Vector3.new(2.4, 2.4, 2.4),
        at(centerX + side * 14, 7.1, centerZ - 10),
        {
            color = GOLD,
            material = Enum.Material.Neon,
            shape = Enum.PartType.Ball,
            canCollide = false,
        }
    )
end

softSparkles(plaza)

folder:SetAttribute(
    "HasCustomMessage",
    string.find(FINAL_BIRTHDAY_MESSAGE, "%[ Paste", 1, true) == nil
)
