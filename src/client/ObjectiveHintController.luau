--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local GigiDialogue = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GigiDialogue"))
local RamboDialogue =
    require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RamboDialogue"))

local localPlayer = Players.LocalPlayer
local started = false
local label: TextLabel? = nil
local lastText = ""

local ObjectiveHintController = {}

local function createLabel(): TextLabel
    local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui
    local previous = playerGui:FindFirstChild("ObjectiveHintGui")
    if previous then
        previous:Destroy()
    end

    local screenGui = Instance.new("ScreenGui")
    screenGui.Name = "ObjectiveHintGui"
    screenGui.ResetOnSpawn = false
    screenGui.IgnoreGuiInset = true
    screenGui.DisplayOrder = 25
    screenGui.Parent = playerGui

    local text = Instance.new("TextLabel")
    text.Name = "ObjectiveHint"
    text.AnchorPoint = Vector2.new(0.5, 0)
    text.Position = UDim2.new(0.5, 0, 0, 10)
    text.Size = UDim2.new(0.72, 0, 0, 22)
    text.BackgroundTransparency = 1
    text.Font = Enum.Font.GothamMedium
    text.Text = ""
    text.TextColor3 = Color3.fromRGB(255, 246, 230)
    text.TextTransparency = 0.08
    text.TextSize = 14
    text.TextWrapped = false
    text.TextXAlignment = Enum.TextXAlignment.Center
    text.TextYAlignment = Enum.TextYAlignment.Center
    text.Parent = screenGui

    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(20, 16, 28)
    stroke.Thickness = 1.2
    stroke.Transparency = 0.35
    stroke.Parent = text

    return text
end

local function getButterCount(): number
    local value = localPlayer:GetAttribute("ButterCount")
    if typeof(value) == "number" then
        return math.max(0, math.floor(value))
    end
    return 0
end

local function getBurgerCount(): number
    local value = localPlayer:GetAttribute("BurgerCount")
    if typeof(value) == "number" then
        return math.max(0, math.floor(value))
    end
    return 0
end

local function getGrassLocalPosition(): Vector3?
    local world = Workspace:FindFirstChild("World")
    if not world then
        return nil
    end
    local grass = world:FindFirstChild("Grassplate", true)
    if not grass or not grass:IsA("BasePart") then
        return nil
    end
    local character = localPlayer.Character
    local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
    if not root or not root:IsA("BasePart") then
        return nil
    end
    return grass.CFrame:PointToObjectSpace(root.Position)
end

local function postQuestHint(localPosition: Vector3?, quadrantSize: number): string
    if localPosition == nil then
        return "Enter Memory Lane"
    end

    local x = localPosition.X
    local z = localPosition.Z
    local half = quadrantSize / 2

    -- Shared games / memory lane (+X, -Z)
    if x >= 0 and z < 0 then
        return "Explore Memory Lane · hop on the tour cart"
    end

    -- Wall of Fat Chuds (-X, -Z)
    if x < 0 and z < 0 then
        return "Browse the Wall of Fat Chuds"
    end

    -- Fourth chunk: classroom (near half) then birthday finale (far half)
    if x < 0 and z >= 0 then
        if z < half then
            return "Explore the classroom"
        end
        return "Read your birthday message"
    end

    -- Butter / Rambo quadrant (+X, +Z) and fallbacks
    return "Enter Memory Lane"
end

local function resolveObjective(): string
    if localPlayer:GetAttribute(GigiDialogue.QUEST_COMPLETE_ATTRIBUTE) == true then
        local world = Workspace:FindFirstChild("World")
        local grass = if world then world:FindFirstChild("Grassplate", true) else nil
        local quadrantSize = 256
        if grass and grass:IsA("BasePart") then
            quadrantSize = math.min(grass.Size.X, grass.Size.Z) / 2
        end
        return postQuestHint(getGrassLocalPosition(), quadrantSize)
    end

    if localPlayer:GetAttribute(RamboDialogue.QUEST_COMPLETE_ATTRIBUTE) == true then
        if localPlayer:GetAttribute(GigiDialogue.MISSION_ATTRIBUTE) ~= true then
            return "Talk to Gigi"
        end

        local burgers = getBurgerCount()
        local goal = GigiDialogue.MISSION_GOAL
        if burgers >= goal then
            return "Talk to Gigi"
        end
        return string.format("Collect burgers (%d/%d)", burgers, goal)
    end

    if localPlayer:GetAttribute(RamboDialogue.SECRET_PENDING_ATTRIBUTE) == true then
        return "Talk to Rambo"
    end

    if localPlayer:GetAttribute(RamboDialogue.MISSION_ATTRIBUTE) ~= true then
        return "Talk to Rambo"
    end

    local count = getButterCount()
    local goal = RamboDialogue.MISSION_GOAL
    if count >= goal then
        return "Talk to Rambo"
    end

    return string.format("Collect butter (%d/%d)", count, goal)
end

local function refresh()
    local objectiveLabel = label
    if not objectiveLabel then
        return
    end

    local nextText = resolveObjective()
    if nextText == lastText then
        return
    end
    lastText = nextText
    objectiveLabel.Text = nextText
end

function ObjectiveHintController.start()
    if started then
        return
    end
    started = true

    label = createLabel()
    refresh()

    localPlayer:GetAttributeChangedSignal(RamboDialogue.MISSION_ATTRIBUTE):Connect(refresh)
    localPlayer:GetAttributeChangedSignal(RamboDialogue.SECRET_PENDING_ATTRIBUTE):Connect(refresh)
    localPlayer:GetAttributeChangedSignal(RamboDialogue.QUEST_COMPLETE_ATTRIBUTE):Connect(refresh)
    localPlayer:GetAttributeChangedSignal(GigiDialogue.MISSION_ATTRIBUTE):Connect(refresh)
    localPlayer:GetAttributeChangedSignal(GigiDialogue.QUEST_COMPLETE_ATTRIBUTE):Connect(refresh)
    localPlayer:GetAttributeChangedSignal("ButterCount"):Connect(refresh)
    localPlayer:GetAttributeChangedSignal("BurgerCount"):Connect(refresh)

    -- Position-based hints after Memory Lane unlock; keep light and infrequent.
    local elapsed = 0
    RunService.Heartbeat:Connect(function(deltaTime: number)
        if localPlayer:GetAttribute(GigiDialogue.QUEST_COMPLETE_ATTRIBUTE) ~= true then
            return
        end
        elapsed += deltaTime
        if elapsed < 0.35 then
            return
        end
        elapsed = 0
        refresh()
    end)
end

return table.freeze(ObjectiveHintController)
