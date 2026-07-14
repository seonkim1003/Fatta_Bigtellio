--!strict

local InsertService = game:GetService("InsertService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local BurgerCountService = require(script.Parent.BurgerCountService)
local PeachesFollowerService = require(script.Parent.PeachesFollowerService)

local ASSET_ID = 110237846649864
local FOLDER_NAME = "BurgerCollectibles"
local COLLECTIBLE_COUNT = 25
local COLLECT_SOUND_ID = "rbxassetid://93529351909119"
local RANDOM_SEED = 1102378466
local FLOAT_HEIGHT = 5
local DISPLAY_SCALE = 3
local BOB_HEIGHT = 0.55
local BOB_SPEED = 2
local SPIN_SPEED = math.rad(70)
local RESPAWN_SECONDS = 12
local HUNGER_REWARD = 10
local WEIGHT_REWARD = 10
local SPAWN_POSITION_RATIO = 0.2

type BurgerState = {
    part: Part,
    baseCFrame: CFrame,
    phase: number,
    available: boolean,
}

local BurgerCollectibleService = {}
local initialized = false
local states: { BurgerState } = {}

local function loadTemplate(): Part?
    local success, result = pcall(function()
        return InsertService:LoadAsset(ASSET_ID)
    end)
    if not success then
        warn(string.format("Unable to load burger asset %d: %s", ASSET_ID, tostring(result)))
        return nil
    end

    local container = result :: Model
    for _, descendant in container:GetDescendants() do
        if descendant:IsA("LuaSourceContainer") or descendant:IsA("Camera") then
            descendant:Destroy()
        end
    end

    local handle = container:FindFirstChild("Handle", true)
    if not handle or not handle:IsA("Part") then
        container:Destroy()
        warn("Burger asset did not contain its expected Handle part")
        return nil
    end

    local template = handle:Clone()
    for _, child in template:GetChildren() do
        if not child:IsA("SpecialMesh") then
            child:Destroy()
        end
    end
    template.Name = "BurgerCollectible"
    template.Size *= DISPLAY_SCALE
    template.Anchored = true
    template.CanCollide = false
    template.CanTouch = true
    template.CanQuery = false
    template.CastShadow = true
    template:SetAttribute("SourceAssetId", ASSET_ID)

    local sound = Instance.new("Sound")
    sound.Name = "CollectSound"
    sound.SoundId = COLLECT_SOUND_ID
    sound.Volume = 1.3
    sound.RollOffMinDistance = 8
    sound.RollOffMaxDistance = 75
    sound.Parent = template

    container:Destroy()
    return template
end

local function playerFromTouch(otherPart: BasePart): Player?
    local character = otherPart:FindFirstAncestorOfClass("Model")
    return if character then Players:GetPlayerFromCharacter(character) else nil
end

local function setVisible(state: BurgerState, visible: boolean)
    state.available = visible
    state.part.Transparency = if visible then 0 else 1
    state.part.CanTouch = visible
end

local function collect(state: BurgerState, player: Player)
    if not state.available then
        return
    end
    state.available = false

    -- Keep Fattiello alive for the feed juice; never soft-lock burger progress on her.
    PeachesFollowerService.ensureFollower(player)
    PeachesFollowerService.feed(player, HUNGER_REWARD, WEIGHT_REWARD)
    BurgerCountService.add(player, 1)
    local sound = state.part:FindFirstChild("CollectSound")
    if sound and sound:IsA("Sound") then
        sound.TimePosition = 0
        sound:Play()
    end
    setVisible(state, false)
    task.delay(RESPAWN_SECONDS, function()
        if state.part.Parent then
            setVisible(state, true)
        end
    end)
end

local function randomPositions(quadrantSize: number): { Vector2 }
    local random = Random.new(RANDOM_SEED)
    local margin = quadrantSize * 0.08
    local minimumSpacing = quadrantSize * 0.1
    local spawnPosition =
        Vector2.new(quadrantSize * SPAWN_POSITION_RATIO, quadrantSize * SPAWN_POSITION_RATIO)
    local spawnClearance = math.max(18, quadrantSize * 0.08)
    local positions: { Vector2 } = {}

    for _ = 1, COLLECTIBLE_COUNT do
        local selected: Vector2? = nil
        for _ = 1, 150 do
            local candidate = Vector2.new(
                random:NextNumber(margin, quadrantSize - margin),
                random:NextNumber(margin, quadrantSize - margin)
            )
            local clear = (candidate - spawnPosition).Magnitude >= spawnClearance
            if clear then
                for _, existing in positions do
                    if (candidate - existing).Magnitude < minimumSpacing then
                        clear = false
                        break
                    end
                end
            end

            if clear then
                selected = candidate
                break
            end
        end

        if selected then
            table.insert(positions, selected)
        else
            warn("Unable to find a spaced random position for every burger collectible")
            break
        end
    end

    return positions
end

local function createCollectibles(template: Part, grass: BasePart)
    local world = grass:FindFirstAncestor("World") or Workspace
    local previous = world:FindFirstChild(FOLDER_NAME)
    if previous then
        previous:Destroy()
    end

    local folder = Instance.new("Folder")
    folder.Name = FOLDER_NAME
    folder:SetAttribute("SourceAssetId", ASSET_ID)
    folder:SetAttribute("CollectibleCount", COLLECTIBLE_COUNT)
    folder:SetAttribute("Placement", "SeededRandom")
    folder.Parent = world

    local quadrantSize = math.min(grass.Size.X, grass.Size.Z) / 2
    for index, position in randomPositions(quadrantSize) do
        local part = template:Clone()
        part.Name = string.format("Burger_%02d", index)
        part:SetAttribute("PlacementIndex", index)

        local localY = grass.Size.Y / 2 + FLOAT_HEIGHT
        local baseCFrame = grass.CFrame * CFrame.new(position.X, localY, position.Y)
        part.CFrame = baseCFrame
        part.Parent = folder

        local state: BurgerState = {
            part = part,
            baseCFrame = baseCFrame,
            phase = index * 0.7,
            available = true,
        }
        table.insert(states, state)
        part.Touched:Connect(function(otherPart: BasePart)
            local player = playerFromTouch(otherPart)
            if player then
                collect(state, player)
            end
        end)
    end
end

function BurgerCollectibleService.initialize()
    if initialized then
        return
    end
    initialized = true

    BurgerCountService.initialize()
    local world = Workspace:WaitForChild("World")
    local grass = world:FindFirstChild("Grassplate", true)
    if not grass or not grass:IsA("BasePart") then
        warn("World.Grassplate is required to place burger collectibles")
        return
    end

    local template = loadTemplate()
    if not template then
        return
    end
    createCollectibles(template, grass)
    template:Destroy()

    RunService.Heartbeat:Connect(function()
        local now = Workspace:GetServerTimeNow()
        for _, state in states do
            if not state.part.Parent then
                continue
            end
            local bob = math.sin(now * BOB_SPEED + state.phase) * BOB_HEIGHT
            local spin = now * SPIN_SPEED + state.phase
            state.part.CFrame = state.baseCFrame * CFrame.new(0, bob, 0) * CFrame.Angles(0, spin, 0)
        end
    end)
end

return table.freeze(BurgerCollectibleService)
