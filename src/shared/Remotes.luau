--!strict

--[[
    Single place to create remotes. Gameplay code should call Remotes.get(),
    never Instance.new("RemoteEvent") elsewhere.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

export type RemoteSet = {
    folder: Folder,
    Ping: RemoteEvent,
    ButterCountUpdated: RemoteEvent,
    BurgerCountUpdated: RemoteEvent,
    RamboDialogueStart: RemoteEvent,
    RamboDialogueEnd: RemoteEvent,
    RamboDialogueChoice: RemoteEvent,
    GigiDialogueStart: RemoteEvent,
    GigiDialogueEnd: RemoteEvent,
    GigiFatCinematic: RemoteEvent,
    MemoryTourDialogue: RemoteEvent,
    MemoryTourLetterShow: RemoteEvent,
    MemoryTourLetterDismissed: RemoteEvent,
    MemoryFinaleReveal: RemoteEvent,
    MemoryFinalePlayAgain: RemoteEvent,
    MemoryFinaleEatDogs: RemoteEvent,
    MemoryFinaleFeastCinematic: RemoteEvent,
    MemoryMeatReaction: RemoteEvent,
    MemoryTourCameraFocus: RemoteEvent,
}

local folderName = "GameRemotes"
local cached: RemoteSet? = nil

local Remotes = {}

function Remotes.get(): RemoteSet
    local existingCache = cached
    if existingCache then
        return existingCache
    end

    local existing = ReplicatedStorage:FindFirstChild(folderName)
    local folder: Folder
    if existing and existing:IsA("Folder") then
        folder = existing
    elseif RunService:IsServer() then
        folder = Instance.new("Folder")
        folder.Name = folderName
        folder.Parent = ReplicatedStorage
    else
        folder = ReplicatedStorage:WaitForChild(folderName) :: Folder
    end

    local function ensureEvent(name: string): RemoteEvent
        local child = folder:FindFirstChild(name)
        if child and child:IsA("RemoteEvent") then
            return child
        end

        if not RunService:IsServer() then
            return folder:WaitForChild(name) :: RemoteEvent
        end

        local remote = Instance.new("RemoteEvent")
        remote.Name = name
        remote.Parent = folder
        return remote
    end

    local remotes: RemoteSet = {
        folder = folder,
        Ping = ensureEvent("Ping"),
        ButterCountUpdated = ensureEvent("ButterCountUpdated"),
        BurgerCountUpdated = ensureEvent("BurgerCountUpdated"),
        RamboDialogueStart = ensureEvent("RamboDialogueStart"),
        RamboDialogueEnd = ensureEvent("RamboDialogueEnd"),
        RamboDialogueChoice = ensureEvent("RamboDialogueChoice"),
        GigiDialogueStart = ensureEvent("GigiDialogueStart"),
        GigiDialogueEnd = ensureEvent("GigiDialogueEnd"),
        GigiFatCinematic = ensureEvent("GigiFatCinematic"),
        MemoryTourDialogue = ensureEvent("MemoryTourDialogue"),
        MemoryTourLetterShow = ensureEvent("MemoryTourLetterShow"),
        MemoryTourLetterDismissed = ensureEvent("MemoryTourLetterDismissed"),
        MemoryFinaleReveal = ensureEvent("MemoryFinaleReveal"),
        MemoryFinalePlayAgain = ensureEvent("MemoryFinalePlayAgain"),
        MemoryFinaleEatDogs = ensureEvent("MemoryFinaleEatDogs"),
        MemoryFinaleFeastCinematic = ensureEvent("MemoryFinaleFeastCinematic"),
        MemoryMeatReaction = ensureEvent("MemoryMeatReaction"),
        MemoryTourCameraFocus = ensureEvent("MemoryTourCameraFocus"),
    }
    cached = remotes
    return remotes
end

return Remotes
