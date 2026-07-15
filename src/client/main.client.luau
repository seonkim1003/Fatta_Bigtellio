--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))
local BackgroundMusicController = require(script.Parent.BackgroundMusicController)
local ButterCountController = require(script.Parent.ButterCountController)
local BurgerCountController = require(script.Parent.BurgerCountController)
local FlightController = require(script.Parent.FlightController)
local GigiDialogueController = require(script.Parent.GigiDialogueController)
local MemoryFinaleController = require(script.Parent.MemoryFinaleController)
local MemoryTourCameraController = require(script.Parent.MemoryTourCameraController)
local MemoryTourDialogueController = require(script.Parent.MemoryTourDialogueController)
local MemoryTourLetterController = require(script.Parent.MemoryTourLetterController)
local ObjectiveHintController = require(script.Parent.ObjectiveHintController)
local RamboDialogueController = require(script.Parent.RamboDialogueController)
local RamboQuestPortalController = require(script.Parent.RamboQuestPortalController)
local SprintController = require(script.Parent.SprintController)

local remotes = Remotes.get()
local localPlayer = Players.LocalPlayer

BackgroundMusicController.start()
FlightController.start()
SprintController.start()
ButterCountController.start()
BurgerCountController.start()
ObjectiveHintController.start()
-- Portal hide must wire even if a later dialogue controller errors.
RamboQuestPortalController.start()
RamboDialogueController.start()
GigiDialogueController.start()
MemoryTourCameraController.start()
MemoryTourDialogueController.start()
MemoryTourLetterController.start()
MemoryFinaleController.start()

remotes.Ping.OnClientEvent:Connect(function(_serverClock: number)
    -- Reserved for latency / connection proof during the vertical slice.
end)

-- Prove remotes are wired; remove once the first-minute loop exists.
remotes.Ping:FireServer()

print(
    string.format(
        "[%s] client ready (v%s, %s)",
        Config.GAME_NAME,
        Config.DEVELOPMENT_VERSION,
        localPlayer.Name
    )
)
