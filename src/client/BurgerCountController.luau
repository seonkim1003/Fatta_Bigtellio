--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

local localPlayer = Players.LocalPlayer
local started = false

local BurgerCountController = {}

local function createCounter(): TextLabel
    local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui
    local previous = playerGui:FindFirstChild("BurgerCountGui")
    if previous then
        previous:Destroy()
    end

    local screenGui = Instance.new("ScreenGui")
    screenGui.Name = "BurgerCountGui"
    screenGui.ResetOnSpawn = false
    screenGui.IgnoreGuiInset = true
    screenGui.DisplayOrder = 20
    screenGui.Parent = playerGui

    local label = Instance.new("TextLabel")
    label.Name = "BurgerCount"
    label.AnchorPoint = Vector2.new(1, 0)
    label.Position = UDim2.new(1, -24, 0, 202)
    label.Size = UDim2.fromOffset(210, 54)
    label.BackgroundColor3 = Color3.fromRGB(194, 91, 46)
    label.BorderSizePixel = 0
    label.Font = Enum.Font.GothamBold
    label.Text = "Burger Count: 0"
    label.TextColor3 = Color3.fromRGB(255, 245, 204)
    label.TextSize = 20
    label.TextXAlignment = Enum.TextXAlignment.Center
    label.Parent = screenGui

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 14)
    corner.Parent = label

    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(255, 221, 120)
    stroke.Transparency = 0.2
    stroke.Thickness = 2
    stroke.Parent = label

    return label
end

function BurgerCountController.start()
    if started then
        return
    end
    started = true

    local counter = createCounter()
    local initial = localPlayer:GetAttribute("BurgerCount")
    if typeof(initial) == "number" then
        counter.Text = string.format("Burger Count: %d", initial)
    end

    Remotes.get().BurgerCountUpdated.OnClientEvent:Connect(function(count: number)
        counter.Text = string.format("Burger Count: %d", count)
    end)
end

return table.freeze(BurgerCountController)
