--!strict

-- Authoritative burger wallet. All count mutations go through here.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

local ATTRIBUTE = "BurgerCount"

local BurgerCountService = {}
local initialized = false
local counts: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any

local function publish(player: Player, amount: number)
    counts[player] = amount
    player:SetAttribute(ATTRIBUTE, amount)
    Remotes.get().BurgerCountUpdated:FireClient(player, amount)
end

function BurgerCountService.get(player: Player): number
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

function BurgerCountService.set(player: Player, amount: number)
    publish(player, math.max(0, math.floor(amount)))
end

function BurgerCountService.add(player: Player, delta: number): number
    local nextCount = BurgerCountService.get(player) + math.floor(delta)
    BurgerCountService.set(player, nextCount)
    return BurgerCountService.get(player)
end

function BurgerCountService.trySpend(player: Player, amount: number): boolean
    local cost = math.max(0, math.floor(amount))
    local current = BurgerCountService.get(player)
    if current < cost then
        return false
    end
    BurgerCountService.set(player, current - cost)
    return true
end

function BurgerCountService.initialize()
    if initialized then
        return
    end
    initialized = true

    local function prepare(player: Player)
        if counts[player] == nil then
            BurgerCountService.set(player, Config.TEST_STARTING_BURGERS)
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

return table.freeze(BurgerCountService)
