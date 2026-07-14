--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local BurgerCountService = require(script.Parent.BurgerCountService)
local GigiFollowerService = require(script.Parent.GigiFollowerService)
local PeachesFollowerService = require(script.Parent.PeachesFollowerService)
local SectionBarrierService = require(script.Parent.SectionBarrierService)
local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))
local GigiDialogue = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GigiDialogue"))
local RamboDialogue =
    require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RamboDialogue"))

local PROMPT_NAME = "GigiTalkPrompt"
local COOLDOWN_SECONDS = 1.25
local CINEMATIC_LEAD_IN = 0.35

export type DialogueStartPayload = {
    lines: { string },
    keepOpen: boolean?,
    holdForCinematic: boolean?,
}

local GigiDialogueService = {}
local initialized = false
local busyPlayers: { [Player]: boolean } = {}
local cinematicAfterDialogue: { [Player]: boolean } = {}
local lastEndClock: { [Player]: number } = {}
local promptRef: ProximityPrompt? = nil

local function getGigiModel(): Model?
    local world = Workspace:FindFirstChild("World")
    if not world then
        return nil
    end

    local display = world:FindFirstChild("GigiDisplay")
    if not display then
        return nil
    end

    local dog = display:FindFirstChild("Gigi")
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

local function playerNearGigi(player: Player, dog: Model): boolean
    local character = player.Character
    local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
    if not root or not root:IsA("BasePart") then
        return false
    end

    local boundsCF = dog:GetBoundingBox()
    return (root.Position - boundsCF.Position).Magnitude <= GigiDialogue.MAX_DISTANCE + 6
end

local function hasMission(player: Player): boolean
    return player:GetAttribute(GigiDialogue.MISSION_ATTRIBUTE) == true
end

local function setMission(player: Player, enabled: boolean)
    player:SetAttribute(GigiDialogue.MISSION_ATTRIBUTE, enabled)
end

local function isQuestComplete(player: Player): boolean
    return player:GetAttribute(GigiDialogue.QUEST_COMPLETE_ATTRIBUTE) == true
end

local function ramboFinished(player: Player): boolean
    return player:GetAttribute(RamboDialogue.QUEST_COMPLETE_ATTRIBUTE) == true
end

local function ensurePrompt(dog: Model): ProximityPrompt?
    local part = getInteractPart(dog)
    if not part then
        warn("Gigi has no BasePart for a ProximityPrompt")
        return nil
    end

    local existing = part:FindFirstChild(PROMPT_NAME)
    if existing and existing:IsA("ProximityPrompt") then
        promptRef = existing
        return existing
    end

    local prompt = Instance.new("ProximityPrompt")
    prompt.Name = PROMPT_NAME
    prompt.ActionText = GigiDialogue.PROMPT_ACTION
    prompt.ObjectText = GigiDialogue.PROMPT_OBJECT
    prompt.HoldDuration = 0
    prompt.MaxActivationDistance = GigiDialogue.MAX_DISTANCE
    prompt.RequiresLineOfSight = false
    prompt.KeyboardKeyCode = Enum.KeyCode.E
    prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
    prompt.Style = Enum.ProximityPromptStyle.Default
    prompt.Parent = part
    promptRef = prompt
    return prompt
end

local function refreshPromptEnabled()
    local prompt = promptRef
    if not prompt or not prompt.Parent then
        return
    end

    -- Prompt is world-shared; keep it on and gate per-player in Triggered.
    prompt.Enabled = true
end

local function progressLines(player: Player): { string }
    local count = BurgerCountService.get(player)
    local remaining = math.max(0, GigiDialogue.MISSION_GOAL - count)
    local lines = table.clone(GigiDialogue.PROGRESS_LINES) :: { string }
    table.insert(lines, string.format("You've got %d. I still need %d more.", count, remaining))
    return lines
end

local function startPayload(player: Player): DialogueStartPayload
    if not hasMission(player) then
        setMission(player, true)
        return {
            lines = table.clone(GigiDialogue.INTRO_LINES) :: { string },
        }
    end

    local count = BurgerCountService.get(player)
    if count >= GigiDialogue.MISSION_GOAL then
        local spent = BurgerCountService.trySpend(player, GigiDialogue.MISSION_GOAL)
        if spent then
            cinematicAfterDialogue[player] = true
            return {
                lines = table.clone(GigiDialogue.COMPLETE_LINES) :: { string },
                holdForCinematic = true,
            }
        end
    end

    return {
        lines = progressLines(player),
    }
end

local function unlockMemoryLane(player: Player)
    player:SetAttribute(GigiDialogue.QUEST_COMPLETE_ATTRIBUTE, true)
    SectionBarrierService.setNextSectionUnlocked(true)
    promptRef = nil
    if not GigiFollowerService.replaceStatueWithFollower(player) then
        warn("Gigi statue could not be replaced with a follower")
        local world = Workspace:FindFirstChild("World")
        local display = if world then world:FindFirstChild("GigiDisplay") else nil
        if display then
            display:Destroy()
        end
    end
end

local function runFatalCinematic(player: Player)
    local remotes = Remotes.get()
    remotes.GigiFatCinematic:FireClient(player, "start")

    task.wait(CINEMATIC_LEAD_IN)
    local played = PeachesFollowerService.playFatalFatScene(player)
    if not played then
        warn("Gigi finale could not play Fattiello fat death scene")
    else
        -- Hold while Lego pieces keep tumbling after the detach sequence.
        task.wait(3.2)
    end

    remotes.GigiFatCinematic:FireClient(player, "end")
    unlockMemoryLane(player)
    busyPlayers[player] = nil
    lastEndClock[player] = os.clock()
end

local function finishDialogue(player: Player)
    if not busyPlayers[player] then
        return
    end

    if cinematicAfterDialogue[player] then
        cinematicAfterDialogue[player] = nil
        task.spawn(function()
            runFatalCinematic(player)
        end)
        return
    end

    busyPlayers[player] = nil
    lastEndClock[player] = os.clock()
end

function GigiDialogueService.initialize()
    if initialized then
        return
    end
    initialized = true

    BurgerCountService.initialize()
    local remotes = Remotes.get()

    task.spawn(function()
        local dog: Model? = nil
        for _ = 1, 60 do
            dog = getGigiModel()
            if dog then
                break
            end
            task.wait(0.5)
        end

        if not dog then
            warn("GigiDialogueService could not find World.GigiDisplay.Gigi")
            return
        end

        local prompt = ensurePrompt(dog)
        if not prompt then
            return
        end
        refreshPromptEnabled()

        prompt.Triggered:Connect(function(player: Player)
            if busyPlayers[player] or isQuestComplete(player) then
                return
            end
            if not ramboFinished(player) then
                return
            end

            local now = os.clock()
            if now - (lastEndClock[player] or 0) < COOLDOWN_SECONDS then
                return
            end

            if not playerNearGigi(player, dog :: Model) then
                return
            end

            busyPlayers[player] = true
            remotes.GigiDialogueStart:FireClient(player, startPayload(player))
        end)
    end)

    remotes.GigiDialogueEnd.OnServerEvent:Connect(function(player: Player)
        finishDialogue(player)
    end)

    local function preparePlayer(player: Player)
        if player:GetAttribute(GigiDialogue.MISSION_ATTRIBUTE) == nil then
            setMission(player, false)
        end
        if player:GetAttribute(GigiDialogue.QUEST_COMPLETE_ATTRIBUTE) == nil then
            player:SetAttribute(GigiDialogue.QUEST_COMPLETE_ATTRIBUTE, false)
        end
    end

    for _, player in Players:GetPlayers() do
        preparePlayer(player)
    end
    Players.PlayerAdded:Connect(preparePlayer)

    Players.PlayerRemoving:Connect(function(player: Player)
        busyPlayers[player] = nil
        cinematicAfterDialogue[player] = nil
        lastEndClock[player] = nil
    end)
end

return table.freeze(GigiDialogueService)
