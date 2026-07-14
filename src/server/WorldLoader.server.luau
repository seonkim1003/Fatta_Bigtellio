--!strict

-- The world is stored in the Studio place as Workspace.World. This loader is a
-- recovery path for a place built from Rojo source without the Studio-native
-- model. It also strips executable content before parenting a loaded asset.

local InsertService = game:GetService("InsertService")

local WORLD_ASSET_ID = 8056208650
local WORLD_NAME = "World"
local SPAWN_POSITION_RATIO = 0.2
local BUTTER_SURFACE_OFFSET = 1

local function stripMapBorders(world: Instance)
    -- The catalog world is "Grass Baseplate With Surrounding Border". Drop the
    -- stacked grass BarrierWall rings so only Grassplate remains as play space.
    local toDestroy = {}
    for _, child in world:GetChildren() do
        if child.Name == "BarrierWall" then
            table.insert(toDestroy, child)
        end
    end
    for _, instance in toDestroy do
        instance:Destroy()
    end
end

local function sanitizeWorld(world: Instance)
    stripMapBorders(world)

    for _, descendant in world:GetDescendants() do
        if descendant:IsA("LuaSourceContainer") or descendant:IsA("Camera") then
            descendant:Destroy()
        elseif descendant:IsA("BasePart") then
            descendant.Anchored = true
        end
    end
end

local function ensureSpawn(world: Instance)
    local grass = world:FindFirstChild("Grassplate", true)
    if not grass or not grass:IsA("BasePart") then
        warn("World is missing Grassplate; a spawn could not be positioned")
        return
    end

    local existing = workspace:FindFirstChild("BirthdaySpawn")
    local spawn: SpawnLocation
    if existing and existing:IsA("SpawnLocation") then
        spawn = existing
    else
        if existing then
            existing:Destroy()
        end
        spawn = Instance.new("SpawnLocation")
    end

    local quadrantSize = math.min(grass.Size.X, grass.Size.Z) / 2
    spawn.Name = "BirthdaySpawn"
    spawn.Size = Vector3.new(12, 1, 12)
    spawn.CFrame = grass.CFrame
        * CFrame.new(
            quadrantSize * SPAWN_POSITION_RATIO,
            grass.Size.Y / 2 + BUTTER_SURFACE_OFFSET + spawn.Size.Y / 2,
            quadrantSize * SPAWN_POSITION_RATIO
        )
    spawn.Anchored = true
    spawn.CanCollide = true
    spawn.Transparency = 0.15
    spawn.Material = Enum.Material.Neon
    spawn.Color = Color3.fromRGB(255, 164, 62)
    spawn.Neutral = true
    spawn.Duration = 0
    spawn.Parent = workspace
end

local existingWorld = workspace:FindFirstChild(WORLD_NAME)
if existingWorld then
    sanitizeWorld(existingWorld)
    ensureSpawn(existingWorld)
    return
end

local success, result = pcall(function()
    return InsertService:LoadAsset(WORLD_ASSET_ID)
end)

if not success then
    error(string.format("Unable to load world asset %d: %s", WORLD_ASSET_ID, tostring(result)))
end

local container = result :: Model
local importedWorld = container:FindFirstChildWhichIsA("Model")
local world: Instance

if importedWorld then
    world = importedWorld
else
    world = container
end

sanitizeWorld(world)
world.Name = WORLD_NAME
world:SetAttribute("SourceAssetId", WORLD_ASSET_ID)
world:SetAttribute("SourceAssetName", "Grass Baseplate With Surrounding Border")

if world ~= container then
    world.Parent = workspace
    container:Destroy()
else
    container.Parent = workspace
end

ensureSpawn(world)
