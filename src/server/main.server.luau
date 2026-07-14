--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))
local ButterCountService = require(script.Parent.ButterCountService)
local BurgerCollectibleService = require(script.Parent.BurgerCollectibleService)
local NightLightingService = require(script.Parent.NightLightingService)
local MemoryFeastService = require(script.Parent.MemoryFeastService)
local PeachesFollowerService = require(script.Parent.PeachesFollowerService)
local GigiDialogueService = require(script.Parent.GigiDialogueService)
local GigiFollowerService = require(script.Parent.GigiFollowerService)
local RamboDialogueService = require(script.Parent.RamboDialogueService)
local RamboFollowerService = require(script.Parent.RamboFollowerService)
local SectionBarrierService = require(script.Parent.SectionBarrierService)

local remotes = Remotes.get()
ButterCountService.initialize()
NightLightingService.initialize()
MemoryFeastService.initialize()
SectionBarrierService.initialize()
PeachesFollowerService.initialize()
RamboFollowerService.initialize()
GigiFollowerService.initialize()
BurgerCollectibleService.initialize()
RamboDialogueService.initialize()
GigiDialogueService.initialize()

-- Echo only. Never trust client payloads for money, progress, or damage.
remotes.Ping.OnServerEvent:Connect(function(player: Player)
    remotes.Ping:FireClient(player, os.clock())
end)

Players.PlayerAdded:Connect(function(player: Player)
    print(string.format("[%s] %s joined", Config.GAME_NAME, player.Name))
end)

print(string.format("[%s] server ready (v%s)", Config.GAME_NAME, Config.DEVELOPMENT_VERSION))
