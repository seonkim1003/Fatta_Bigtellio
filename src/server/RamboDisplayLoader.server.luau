--!strict

local InsertService = game:GetService("InsertService")

local RAMBO_ASSET_ID = 83207028792779
local GIGI_ASSET_ID = 15505720935
local PLATFORM_ASSET_ID = 78715347499412
local RAMBO_SCALE = 3
-- Yaw relative to grass.CFrame. Negative = clockwise when viewed from above.
local RAMBO_YAW_DEGREES = 80
local GIGI_YAW_DEGREES = -20
local LAYOUT_VERSION = 13
local GIGI_SIZE_FACTOR = 0.5
local PLATFORM_GAP = 10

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
            descendant.CanTouch = true
            descendant.CanQuery = true
        end
    end

    return model
end

local function extentAlong(model: Model, direction: Vector3): number
    local boundsCF, size = model:GetBoundingBox()
    local axis = direction.Unit
    return math.abs(size.X * boundsCF.RightVector:Dot(axis))
        + math.abs(size.Y * boundsCF.UpVector:Dot(axis))
        + math.abs(size.Z * boundsCF.LookVector:Dot(axis))
end

local function flattenOntoGround(model: Model, upVector: Vector3)
    local boundsCF, size = model:GetBoundingBox()
    local thinAxis = boundsCF.RightVector
    local thinSize = size.X
    if size.Y < thinSize then
        thinAxis = boundsCF.UpVector
        thinSize = size.Y
    end
    if size.Z < thinSize then
        thinAxis = boundsCF.LookVector
    end

    local up = upVector.Unit
    local alignment = thinAxis:Dot(up)
    if alignment > 0.98 then
        return
    end
    if alignment < -0.98 then
        local pivot = model:GetPivot()
        model:PivotTo(CFrame.fromAxisAngle(pivot.RightVector, math.pi) * pivot)
        return
    end

    model:PivotTo(CFrame.fromRotationBetweenVectors(thinAxis, up) * model:GetPivot())
end

local function moveBoundsCenterTo(model: Model, targetCenter: Vector3)
    local boundsCF = model:GetBoundingBox()
    model:PivotTo(model:GetPivot() + (targetCenter - boundsCF.Position))
end

local function computeScaleToMatchHeight(assetId: number, targetHeight: number): number
    local probe = loadCleanModel(assetId, "HeightProbe")
    if not probe then
        return 1
    end
    local _, size = probe:GetBoundingBox()
    probe:Destroy()
    if size.Y <= 0.01 or targetHeight <= 0.01 then
        return 1
    end
    return targetHeight / size.Y
end

local function placeDogOnPlatform(
    display: Model,
    grass: BasePart,
    platform: Model,
    dog: Model,
    localX: number,
    localZ: number,
    yawDegrees: number,
    scale: number
)
    local up = grass.CFrame.UpVector
    flattenOntoGround(platform, up)

    local butterSurfaceLocalY = grass.Size.Y / 2 + 1.1
    local height = extentAlong(platform, up)
    local targetCenter = (grass.CFrame * CFrame.new(
        localX,
        butterSurfaceLocalY + height / 2,
        localZ
    )).Position
    moveBoundsCenterTo(platform, targetCenter)
    platform.Parent = display

    local platformBounds = platform:GetBoundingBox()
    local platformTopY = platformBounds.Position.Y + extentAlong(platform, up) / 2

    dog:ScaleTo(dog:GetScale() * scale)
    dog:SetAttribute("ScaleMultiplier", scale)
    dog:SetAttribute("YawDegrees", yawDegrees)

    -- Match grass upright orientation, then apply yaw and sit on the platform top.
    local dogBoundsCF, dogSize = dog:GetBoundingBox()
    local upright = (grass.CFrame - grass.CFrame.Position)
        * CFrame.Angles(0, math.rad(yawDegrees), 0)
    local currentPivot = dog:GetPivot()
    local pivotToBounds = currentPivot:ToObjectSpace(dogBoundsCF)
    dog:PivotTo(upright * pivotToBounds:Inverse())

    dogBoundsCF, dogSize = dog:GetBoundingBox()
    local dogCenter = Vector3.new(
        platformBounds.Position.X,
        platformTopY + dogSize.Y / 2,
        platformBounds.Position.Z
    )
    moveBoundsCenterTo(dog, dogCenter)
    dog.Parent = display
end

local function createDisplay(
    world: Instance,
    grass: BasePart,
    displayName: string,
    dogName: string,
    dogAssetId: number,
    localX: number,
    localZ: number,
    yawDegrees: number,
    scale: number
): Model?
    local platform = loadCleanModel(PLATFORM_ASSET_ID, "Platform")
    local dog = loadCleanModel(dogAssetId, dogName)
    if not platform or not dog then
        if platform then
            platform:Destroy()
        end
        if dog then
            dog:Destroy()
        end
        return nil
    end

    local display = Instance.new("Model")
    display.Name = displayName
    display:SetAttribute("DogAssetId", dogAssetId)
    display:SetAttribute("PlatformAssetId", PLATFORM_ASSET_ID)
    display:SetAttribute("LayoutVersion", LAYOUT_VERSION)
    display.Parent = world

    placeDogOnPlatform(display, grass, platform, dog, localX, localZ, yawDegrees, scale)

    -- Giant Gigi statue must not block burgers / crush Fattiello.
    if dogName == "Gigi" then
        for _, descendant in dog:GetDescendants() do
            if descendant:IsA("BasePart") then
                descendant.CanCollide = false
                descendant.CanTouch = false
            end
        end
    end

    return display
end

local world = workspace:WaitForChild("World")
local grass = world:FindFirstChild("Grassplate", true)
if not grass or not grass:IsA("BasePart") then
    warn("World.Grassplate is required to place Rambo and Gigi")
    return
end

local centerX = grass.Size.X / 4
local centerZ = grass.Size.Z / 4

local spacing = 36
do
    local probe = loadCleanModel(PLATFORM_ASSET_ID, "PlatformProbe")
    if probe then
        flattenOntoGround(probe, grass.CFrame.UpVector)
        local width = math.max(
            extentAlong(probe, grass.CFrame.RightVector),
            extentAlong(probe, grass.CFrame.LookVector)
        )
        spacing = width + PLATFORM_GAP
        probe:Destroy()
    end
end

local ramboX = centerX - spacing / 2
local gigiX = centerX + spacing / 2

for _, displayName in { "RamboDisplay", "GigiDisplay" } do
    local existing = world:FindFirstChild(displayName)
    if existing then
        existing:Destroy()
    end
end

local ramboDisplay = createDisplay(
    world,
    grass,
    "RamboDisplay",
    "Rambo",
    RAMBO_ASSET_ID,
    ramboX,
    centerZ,
    RAMBO_YAW_DEGREES,
    RAMBO_SCALE
)

local gigiScale = 1
if ramboDisplay then
    local rambo = ramboDisplay:FindFirstChild("Rambo")
    if rambo and rambo:IsA("Model") then
        local _, ramboSize = rambo:GetBoundingBox()
        gigiScale = computeScaleToMatchHeight(GIGI_ASSET_ID, ramboSize.Y * GIGI_SIZE_FACTOR)
    end
end

createDisplay(
    world,
    grass,
    "GigiDisplay",
    "Gigi",
    GIGI_ASSET_ID,
    gigiX,
    centerZ,
    GIGI_YAW_DEGREES,
    gigiScale
)
