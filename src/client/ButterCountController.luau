--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

local localPlayer = Players.LocalPlayer
local started = false

local ButterCountController = {}

local function createCounter(): TextLabel
    local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui
    local previous = playerGui:FindFirstChild("ButterCountGui")
    if previous then
        previous:Destroy()
    end

    local screenGui = Instance.new("ScreenGui")
    screenGui.Name = "ButterCountGui"
    screenGui.ResetOnSpawn = false
    screenGui.IgnoreGuiInset = true
    screenGui.DisplayOrder = 20
    screenGui.Parent = playerGui

    local label = Instance.new("TextLabel")
    label.Name = "ButterCount"
    label.AnchorPoint = Vector2.new(1, 0)
    label.Position = UDim2.new(1, -24, 0, 140)
    label.Size = UDim2.fromOffset(210, 54)
    label.BackgroundColor3 = Color3.fromRGB(255, 211, 72)
    label.BorderSizePixel = 0
    label.Font = Enum.Font.GothamBold
    label.Text = "Butter Count: 0"
    label.TextColor3 = Color3.fromRGB(74, 48, 15)
    label.TextSize = 20
    label.TextXAlignment = Enum.TextXAlignment.Center
    label.Parent = screenGui

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 14)
    corner.Parent = label

    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(255, 248, 205)
    stroke.Transparency = 0.2
    stroke.Thickness = 2
    stroke.Parent = label

    return label
end

function ButterCountController.start()
    if started then
        return
    end
    started = true

    local counter = createCounter()
    local remotes = Remotes.get()
    remotes.ButterCountUpdated.OnClientEvent:Connect(function(count: number)
        counter.Text = string.format("Butter Count: %d", count)
    end)
end

return table.freeze(ButterCountController)
