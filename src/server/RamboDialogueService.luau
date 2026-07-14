--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ButterCountService = require(script.Parent.ButterCountService)
local RamboFollowerService = require(script.Parent.RamboFollowerService)
local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))
local RamboDialogue =
    require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RamboDialogue"))

local PROMPT_NAME = "RamboTalkPrompt"
local COOLDOWN_SECONDS = 1.25
local FAT_WIDTH_PER_STACK = 0.2
local FAT_DEPTH_PER_STACK = 0.2
local FAT_HEIGHT_PER_STACK = 0.05
local MAX_FAT_WIDTH = 2.6
local MAX_FAT_DEPTH = 2.6
local MAX_FAT_HEIGHT = 1.5

export type DialogueStartPayload = {
    lines: { string },
    burp: boolean?,
    awaitChoice: boolean?,
    showPaper: boolean?,
    keepOpen: boolean?,
}

local RamboDialogueService = {}
local initialized = false
local busyPlayers: { [Player]: boolean } = {}
local awaitingChoice: { [Player]: boolean } = {}
local unlockAfterDialogue: { [Player]: boolean } = {}
local lastEndClock: { [Player]: number } = {}

local function getRamboModel(): Model?
    local world = Workspace:FindFirstChild("World")
    if not world then
        return nil
    end

    local display = world:FindFirstChild("RamboDisplay")
    if not display then
        return nil
    end

    local dog = display:FindFirstChild("Rambo")
    if dog and dog:IsA("Model") then
        return dog
    end

    return nil
end

local function getInteractPart(dog: Model): BasePart?
    if dog.PrimaryPart then
        return dog.PrimaryPart
    end

    local part = dog:FindFirstChildWhichIsA("BasePart", true)
    if part then
        dog.PrimaryPart = part
        return part
    end

    return nil
end

local function playerNearRambo(player: Player, dog: Model): boolean
    local character = player.Character
    local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
    if not root or not root:IsA("BasePart") then
        return false
    end

    local boundsCF = dog:GetBoundingBox()
    return (root.Position - boundsCF.Position).Magnitude <= RamboDialogue.MAX_DISTANCE + 4
end

local function ensurePrompt(dog: Model): ProximityPrompt?
    local part = getInteractPart(dog)
    if not part then
        warn("Rambo has no BasePart for a ProximityPrompt")
        return nil
    end

    local existing = part:FindFirstChild(PROMPT_NAME)
    if existing and existing:IsA("ProximityPrompt") then
        return existing
    end

    local prompt = Instance.new("ProximityPrompt")
    prompt.Name = PROMPT_NAME
    prompt.ActionText = RamboDialogue.PROMPT_ACTION
    prompt.ObjectText = RamboDialogue.PROMPT_OBJECT
    prompt.HoldDuration = 0
    prompt.MaxActivationDistance = RamboDialogue.MAX_DISTANCE
    prompt.RequiresLineOfSight = false
    prompt.KeyboardKeyCode = Enum.KeyCode.E
    prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
    prompt.Style = Enum.ProximityPromptStyle.Default
    prompt.Parent = part
    return prompt
end

local function hasMission(player: Player): boolean
    return player:GetAttribute(RamboDialogue.MISSION_ATTRIBUTE) == true
end

local function setMission(player: Player, enabled: boolean)
    player:SetAttribute(RamboDialogue.MISSION_ATTRIBUTE, enabled)
end

local function hasSecretPending(player: Player): boolean
    return player:GetAttribute(RamboDialogue.SECRET_PENDING_ATTRIBUTE) == true
end

local function setSecretPending(player: Player, enabled: boolean)
    player:SetAttribute(RamboDialogue.SECRET_PENDING_ATTRIBUTE, enabled)
end

local function getFatLevel(player: Player): number
    local value = player:GetAttribute(RamboDialogue.FAT_LEVEL_ATTRIBUTE)
    if typeof(value) == "number" then
        return math.max(0, math.floor(value))
    end
    return 0
end

local function applyFatToCharacter(player: Player)
    local character = player.Character
    if not character then
        return
    end
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    if not humanoid then
        return
    end

    local stacks = getFatLevel(player)
    if stacks <= 0 then
        return
    end

    local ok, description = pcall(function()
        return humanoid:GetAppliedDescription()
    end)
    if ok and description then
        description.WidthScale = math.clamp(1 + stacks * FAT_WIDTH_PER_STACK, 1, MAX_FAT_WIDTH)
        description.DepthScale = math.clamp(1 + stacks * FAT_DEPTH_PER_STACK, 1, MAX_FAT_DEPTH)
        description.HeightScale = math.clamp(1 + stacks * FAT_HEIGHT_PER_STACK, 1, MAX_FAT_HEIGHT)
        pcall(function()
            humanoid:ApplyDescriptionAsync(description)
        end)
        return
    end

    if character:IsA("Model") then
        pcall(function()
            character:ScaleTo(math.clamp(1 + stacks * 0.12, 1, 2.4))
        end)
    end
end

local function fattenPlayer(player: Player)
    local nextLevel = getFatLevel(player) + 1
    player:SetAttribute(RamboDialogue.FAT_LEVEL_ATTRIBUTE, nextLevel)
    applyFatToCharacter(player)
end

local function killPlayer(player: Player)
    local character = player.Character
    if not character then
        return
    end
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    if humanoid and humanoid.Health > 0 then
        humanoid.Health = 0
    end
end

local function makeLightningBolt(fromPosition: Vector3, toPosition: Vector3, parent: Instance): Part
    local mid = (fromPosition + toPosition) * 0.5
    local length = math.max(4, (fromPosition - toPosition).Magnitude)

    local bolt = Instance.new("Part")
    bolt.Name = "RamboLightningBolt"
    bolt.Anchored = true
    bolt.CanCollide = false
    bolt.CanTouch = false
    bolt.CanQuery = false
    bolt.CastShadow = false
    bolt.Material = Enum.Material.Neon
    bolt.Color = Color3.fromRGB(210, 235, 255)
    bolt.Size = Vector3.new(1.1, length, 1.1)
    bolt.CFrame = CFrame.lookAt(mid, toPosition) * CFrame.Angles(math.rad(90), 0, 0)
    bolt.Parent = parent

    local light = Instance.new("PointLight")
    light.Brightness = 10
    light.Range = 48
    light.Color = Color3.fromRGB(200, 230, 255)
    light.Parent = bolt

    return bolt
end

local function strikePlayerWithLightning(player: Player)
    local character = player.Character
    if not character then
        return
    end

    local root = character:FindFirstChild("HumanoidRootPart")
    if not root or not root:IsA("BasePart") then
        killPlayer(player)
        return
    end

    local folder = Instance.new("Folder")
    folder.Name = "RamboLightningStrike"
    folder.Parent = Workspace

    local impact = root.Position
    local sky = impact + Vector3.new(0, 95, 0)
    makeLightningBolt(sky, impact, folder)

    -- Side cracks for a messier strike.
    makeLightningBolt(sky + Vector3.new(4, -20, -3), impact + Vector3.new(1.5, 2, -1), folder)
    makeLightningBolt(sky + Vector3.new(-5, -35, 4), impact + Vector3.new(-1.2, 3, 1.4), folder)

    local flash = Instance.new("Part")
    flash.Name = "LightningFlash"
    flash.Anchored = true
    flash.CanCollide = false
    flash.CanTouch = false
    flash.CanQuery = false
    flash.CastShadow = false
    flash.Material = Enum.Material.Neon
    flash.Color = Color3.fromRGB(255, 255, 255)
    flash.Transparency = 0.35
    flash.Size = Vector3.new(10, 1, 10)
    flash.CFrame = CFrame.new(impact + Vector3.new(0, 0.5, 0))
    flash.Parent = folder

    local sound = Instance.new("Sound")
    sound.Name = "LightningThunder"
    sound.SoundId = RamboDialogue.LIGHTNING_SOUND_ID
    sound.Volume = 1.8
    sound.PlaybackSpeed = 1.05
    sound.RollOffMinDistance = 20
    sound.RollOffMaxDistance = 180
    sound.Parent = root
    sound:Play()

    task.delay(0.12, function()
        if player.Parent then
            killPlayer(player)
        end
    end)

    task.delay(0.55, function()
        if folder.Parent then
            folder:Destroy()
        end
        if sound.Parent then
            sound:Destroy()
        end
    end)
end

local function progressLines(player: Player): { string }
    local count = ButterCountService.get(player)
    local remaining = math.max(0, RamboDialogue.MISSION_GOAL - count)
    return {
        string.format("You've got %d butters.", count),
        string.format("I still need %d more. Keep squishing!", remaining),
    }
end

local function startPayload(player: Player): DialogueStartPayload
    if not hasMission(player) then
        setMission(player, true)
        awaitingChoice[player] = nil
        return {
            lines = table.clone(RamboDialogue.INTRO_LINES) :: { string },
            burp = false,
            awaitChoice = false,
        }
    end

    -- After "you're fat" / "no", keep the secret open until they pick "yes".
    if hasSecretPending(player) then
        awaitingChoice[player] = true
        return {
            lines = table.clone(RamboDialogue.SECRET_LINES) :: { string },
            burp = false,
            awaitChoice = true,
        }
    end

    local count = ButterCountService.get(player)
    if count >= RamboDialogue.MISSION_GOAL then
        local spent = ButterCountService.trySpend(player, RamboDialogue.MISSION_GOAL)
        if spent then
            setSecretPending(player, true)
            awaitingChoice[player] = true
            return {
                lines = table.clone(RamboDialogue.COMPLETE_LINES) :: { string },
                burp = true,
                awaitChoice = true,
            }
        end
    end

    awaitingChoice[player] = nil
    return {
        lines = progressLines(player),
        burp = false,
        awaitChoice = false,
    }
end

local function finishDialogue(player: Player)
    if not busyPlayers[player] then
        return
    end
    busyPlayers[player] = nil
    awaitingChoice[player] = nil
    if unlockAfterDialogue[player] then
        unlockAfterDialogue[player] = nil
        player:SetAttribute(RamboDialogue.QUEST_COMPLETE_ATTRIBUTE, true)
        -- Memory Lane stays locked until the Gigi storyline finishes.
        if not RamboFollowerService.replaceStatueWithFollower(player) then
            warn("Rambo statue could not be replaced with a follower")
        end
    end
    lastEndClock[player] = os.clock()
end

local function isValidChoice(choiceId: string): boolean
    return choiceId == RamboDialogue.CHOICE_FAT
        or choiceId == RamboDialogue.CHOICE_YES
        or choiceId == RamboDialogue.CHOICE_NO
end

local function handleChoice(player: Player, choiceId: string)
    if not busyPlayers[player] or not awaitingChoice[player] then
        return
    end
    if typeof(choiceId) ~= "string" or not isValidChoice(choiceId) then
        return
    end

    local dog = getRamboModel()
    if not dog or not playerNearRambo(player, dog) then
        return
    end

    awaitingChoice[player] = nil
    local remotes = Remotes.get()

    if choiceId == RamboDialogue.CHOICE_FAT then
        -- Keep secret pending so the next talk asks again. Do not reset butter/mission.
        setSecretPending(player, true)
        fattenPlayer(player)
        remotes.RamboDialogueStart:FireClient(
            player,
            {
                lines = table.clone(RamboDialogue.FAT_REPLY_LINES) :: { string },
                burp = false,
                awaitChoice = false,
                keepOpen = true,
            } :: DialogueStartPayload
        )
        return
    end

    if choiceId == RamboDialogue.CHOICE_YES then
        setSecretPending(player, false)
        unlockAfterDialogue[player] = true
        remotes.RamboDialogueStart:FireClient(
            player,
            {
                lines = { "..." },
                burp = false,
                awaitChoice = false,
                showPaper = true,
                keepOpen = true,
            } :: DialogueStartPayload
        )
        return
    end

    -- CHOICE_NO: lightning strike kill, then ask the secret again next talk.
    setSecretPending(player, true)
    remotes.RamboDialogueStart:FireClient(
        player,
        {
            lines = table.clone(RamboDialogue.DIE_LINES) :: { string },
            burp = false,
            awaitChoice = false,
            keepOpen = true,
        } :: DialogueStartPayload
    )

    task.delay(0.85, function()
        if player.Parent then
            strikePlayerWithLightning(player)
        end
    end)
end

function RamboDialogueService.initialize()
    if initialized then
        return
    end
    initialized = true

    ButterCountService.initialize()
    local remotes = Remotes.get()

    task.spawn(function()
        local dog: Model? = nil
        for _ = 1, 60 do
            dog = getRamboModel()
            if dog then
                break
            end
            task.wait(0.5)
        end

        if not dog then
            warn("RamboDialogueService could not find World.RamboDisplay.Rambo")
            return
        end

        local prompt = ensurePrompt(dog)
        if not prompt then
            return
        end

        prompt.Triggered:Connect(function(player: Player)
            if busyPlayers[player] then
                return
            end

            local now = os.clock()
            if now - (lastEndClock[player] or 0) < COOLDOWN_SECONDS then
                return
            end

            if not playerNearRambo(player, dog :: Model) then
                return
            end

            busyPlayers[player] = true
            remotes.RamboDialogueStart:FireClient(player, startPayload(player))
        end)
    end)

    remotes.RamboDialogueChoice.OnServerEvent:Connect(function(player: Player, choiceId: any)
        if typeof(choiceId) ~= "string" then
            return
        end
        handleChoice(player, choiceId)
    end)

    remotes.RamboDialogueEnd.OnServerEvent:Connect(function(player: Player)
        finishDialogue(player)
    end)

    local function preparePlayer(player: Player)
        if player:GetAttribute(RamboDialogue.MISSION_ATTRIBUTE) == nil then
            setMission(player, false)
        end
        if player:GetAttribute(RamboDialogue.SECRET_PENDING_ATTRIBUTE) == nil then
            setSecretPending(player, false)
        end
        if player:GetAttribute(RamboDialogue.FAT_LEVEL_ATTRIBUTE) == nil then
            player:SetAttribute(RamboDialogue.FAT_LEVEL_ATTRIBUTE, 0)
        end
        if player:GetAttribute(RamboDialogue.QUEST_COMPLETE_ATTRIBUTE) == nil then
            player:SetAttribute(RamboDialogue.QUEST_COMPLETE_ATTRIBUTE, false)
        end

        player.CharacterAdded:Connect(function()
            task.defer(function()
                applyFatToCharacter(player)
            end)
        end)
        if player.Character then
            task.defer(function()
                applyFatToCharacter(player)
            end)
        end
    end

    for _, player in Players:GetPlayers() do
        preparePlayer(player)
    end
    Players.PlayerAdded:Connect(preparePlayer)

    Players.PlayerRemoving:Connect(function(player: Player)
        busyPlayers[player] = nil
        awaitingChoice[player] = nil
        unlockAfterDialogue[player] = nil
        lastEndClock[player] = nil
    end)
end

return table.freeze(RamboDialogueService)
