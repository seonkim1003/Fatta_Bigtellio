--!strict

-- Authoritative butter wallet. All count mutations go through here.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

local ATTRIBUTE = "ButterCount"

local ButterCountService = {}
local initialized = false
local counts: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any

local function publish(player: Player, amount: number)
    counts[player] = amount
    player:SetAttribute(ATTRIBUTE, amount)
    Remotes.get().ButterCountUpdated:FireClient(player, amount)
end

function ButterCountService.get(player: Player): number
    local cached = counts[player]
    if typeof(cached) == "number" then
        return cached
    end

    local attribute = player:GetAttribute(ATTRIBUTE)
    if typeof(attribute) == "number" then
        counts[player] = attribute
        return attribute
    end

    return 0
end

function ButterCountService.set(player: Player, amount: number)
    publish(player, math.max(0, math.floor(amount)))
end

function ButterCountService.add(player: Player, delta: number): number
    local nextCount = ButterCountService.get(player) + delta
    ButterCountService.set(player, nextCount)
    return ButterCountService.get(player)
end

function ButterCountService.trySpend(player: Player, amount: number): boolean
    local cost = math.max(0, math.floor(amount))
    local current = ButterCountService.get(player)
    if current < cost then
        return false
    end
    ButterCountService.set(player, current - cost)
    return true
end

function ButterCountService.initialize()
    if initialized then
        return
    end
    initialized = true

    local function prepare(player: Player)
        if counts[player] == nil then
            ButterCountService.set(player, Config.TEST_STARTING_BUTTERS)
        end
    end

    for _, player in Players:GetPlayers() do
        prepare(player)
    end
    Players.PlayerAdded:Connect(prepare)
    Players.PlayerRemoving:Connect(function(player: Player)
        counts[player] = nil
    end)
end

return table.freeze(ButterCountService)
