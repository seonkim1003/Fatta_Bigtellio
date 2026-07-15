--!strict

-- Circular dialogue portraits backed by the actual local Rambo and Gigi photos.
-- The RGBA pixels are embedded in Rojo modules and displayed with EditableImage,
-- so these portraits do not require a Roblox image upload or asset ID.

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ShapePortraits =
    require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ShapePortraits"))

export type PortraitWidgets = {
    frame: Frame,
    image: Frame,
    stroke: UIStroke,
}

export type Corner = "TopLeft" | "BottomLeft" | "TopRight" | "BottomRight"

local ICON_SIZE = 96
local RING_PAD = 4
local STICK_OUT = 28
local BASE64_ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

local DialoguePortrait = {}
local base64Lookup: { [string]: number }? = nil
local cachedContent: { [string]: Content } = {}
local cachedEditable: { [string]: EditableImage } = {}

type PhotoData = {
    width: number,
    height: number,
    chunks: { string },
}

local function getBase64Lookup(): { [string]: number }
    local existing = base64Lookup
    if existing then
        return existing
    end

    local lookup: { [string]: number } = {}
    for index = 1, #BASE64_ALPHABET do
        lookup[string.sub(BASE64_ALPHABET, index, index)] = index - 1
    end
    base64Lookup = lookup
    return lookup
end

local function decodeBase64ToBuffer(encoded: string): buffer
    local lookup = getBase64Lookup()
    local cleaned = string.gsub(encoded, "%s+", "")
    local bytes: { number } = {}
    local cursor = 1

    while cursor <= #cleaned do
        local first = lookup[string.sub(cleaned, cursor, cursor)] or 0
        local second = lookup[string.sub(cleaned, cursor + 1, cursor + 1)] or 0
        local thirdCharacter = string.sub(cleaned, cursor + 2, cursor + 2)
        local fourthCharacter = string.sub(cleaned, cursor + 3, cursor + 3)
        local third = if thirdCharacter ~= "=" then (lookup[thirdCharacter] or 0) else 0
        local fourth = if fourthCharacter ~= "=" then (lookup[fourthCharacter] or 0) else 0
        local packed = bit32.lshift(first, 18)
            + bit32.lshift(second, 12)
            + bit32.lshift(third, 6)
            + fourth

        table.insert(bytes, bit32.rshift(bit32.band(packed, 0xFF0000), 16))
        if thirdCharacter ~= "=" then
            table.insert(bytes, bit32.rshift(bit32.band(packed, 0x00FF00), 8))
        end
        if fourthCharacter ~= "=" then
            table.insert(bytes, bit32.band(packed, 0x0000FF))
        end
        cursor += 4
    end

    local pixels = buffer.create(#bytes)
    for index, value in bytes do
        buffer.writeu8(pixels, index - 1, value)
    end
    return pixels
end

local function buildPhotoContent(style: ShapePortraits.Style): Content?
    local existingContent = cachedContent[style]
    local existingEditable = cachedEditable[style]
    if existingContent and existingEditable then
        return existingContent
    end

    local ok, result = pcall(function(): Content
        local moduleName = style .. "PortraitPixels"
        local data = require(script.Parent:WaitForChild(moduleName)) :: PhotoData
        local rgba = decodeBase64ToBuffer(table.concat(data.chunks))
        assert(
            buffer.len(rgba) == data.width * data.height * 4,
            style .. " portrait RGBA size mismatch"
        )

        local editable = AssetService:CreateEditableImage({
            Size = Vector2.new(data.width, data.height),
        })
        editable:WritePixelsBuffer(Vector2.zero, Vector2.new(data.width, data.height), rgba)

        local content = Content.fromObject(editable)
        cachedEditable[style] = editable
        cachedContent[style] = content
        return content
    end)

    if ok then
        return result :: Content
    end

    warn(string.format("[DialoguePortrait] %s photo unavailable: %s", style, tostring(result)))
    return nil
end

local function applyPhoto(widgets: PortraitWidgets, style: ShapePortraits.Style)
    widgets.image:ClearAllChildren()

    local iconCorner = Instance.new("UICorner")
    iconCorner.CornerRadius = UDim.new(1, 0)
    iconCorner.Parent = widgets.image

    local content = buildPhotoContent(style)
    if content then
        local photo = Instance.new("ImageLabel")
        photo.Name = style .. "ActualPhoto"
        photo.Size = UDim2.fromScale(1, 1)
        photo.BackgroundTransparency = 1
        photo.BorderSizePixel = 0
        photo.ImageContent = content
        photo.ScaleType = Enum.ScaleType.Crop
        photo.ZIndex = widgets.image.ZIndex + 1
        photo.Parent = widgets.image
        return
    end

    -- Keep dialogue usable on clients where EditableImage is unavailable.
    ShapePortraits.render(widgets.image, style)
end

local function mount(parent: GuiObject, accent: Color3, corner: Corner?): PortraitWidgets
    local chosen: Corner = corner or "TopLeft"

    local frame = Instance.new("Frame")
    frame.Name = "Portrait"
    frame.BackgroundColor3 = accent
    frame.BorderSizePixel = 0
    frame.Size = UDim2.fromOffset(ICON_SIZE, ICON_SIZE)
    frame.ZIndex = 6
    frame.ClipsDescendants = false
    frame.Parent = parent

    if chosen == "TopLeft" then
        frame.AnchorPoint = Vector2.new(0, 0)
        frame.Position = UDim2.fromOffset(-STICK_OUT, -STICK_OUT)
    elseif chosen == "BottomLeft" then
        frame.AnchorPoint = Vector2.new(0, 1)
        frame.Position = UDim2.new(0, -STICK_OUT, 1, STICK_OUT)
    elseif chosen == "TopRight" then
        frame.AnchorPoint = Vector2.new(1, 0)
        frame.Position = UDim2.new(1, STICK_OUT, 0, -STICK_OUT)
    else
        frame.AnchorPoint = Vector2.new(1, 1)
        frame.Position = UDim2.new(1, STICK_OUT, 1, STICK_OUT)
    end

    local frameCorner = Instance.new("UICorner")
    frameCorner.CornerRadius = UDim.new(1, 0)
    frameCorner.Parent = frame

    local stroke = Instance.new("UIStroke")
    stroke.Color = accent
    stroke.Thickness = 3
    stroke.Transparency = 0.08
    stroke.Parent = frame

    local icon = Instance.new("Frame")
    icon.Name = "PhotoFace"
    icon.BackgroundColor3 = Color3.fromRGB(18, 18, 24)
    icon.BorderSizePixel = 0
    icon.Position = UDim2.fromOffset(RING_PAD, RING_PAD)
    icon.Size = UDim2.new(1, -RING_PAD * 2, 1, -RING_PAD * 2)
    icon.ClipsDescendants = true
    icon.ZIndex = 7
    icon.Parent = frame

    local iconCorner = Instance.new("UICorner")
    iconCorner.CornerRadius = UDim.new(1, 0)
    iconCorner.Parent = icon

    return {
        frame = frame,
        image = icon,
        stroke = stroke,
    }
end

function DialoguePortrait.mountRambo(
    parent: GuiObject,
    accent: Color3,
    corner: Corner?
): PortraitWidgets
    local widgets = mount(parent, accent, corner)
    applyPhoto(widgets, "Rambo")
    return widgets
end

function DialoguePortrait.mountGigi(
    parent: GuiObject,
    accent: Color3,
    corner: Corner?
): PortraitWidgets
    local widgets = mount(parent, accent, corner)
    applyPhoto(widgets, "Gigi")
    return widgets
end

function DialoguePortrait.contentLeftOffset(): number
    return math.max(18, ICON_SIZE - STICK_OUT + 16)
end

function DialoguePortrait.setRambo(widgets: PortraitWidgets, accent: Color3?)
    applyPhoto(widgets, "Rambo")
    if accent then
        widgets.frame.BackgroundColor3 = accent
        widgets.stroke.Color = accent
    end
end

function DialoguePortrait.setGigi(widgets: PortraitWidgets, accent: Color3?)
    applyPhoto(widgets, "Gigi")
    if accent then
        widgets.frame.BackgroundColor3 = accent
        widgets.stroke.Color = accent
    end
end

return table.freeze(DialoguePortrait)
