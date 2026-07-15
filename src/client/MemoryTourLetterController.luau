--!strict

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RamboDialogue =
    require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RamboDialogue"))
local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

local GUI_NAME = "MemoryTourLetterGui"
local ACTIVE_ROUTE_ATTRIBUTE = "MemoryTourLetterRoute"
local DISMISS_ACTION = "DismissMemoryTourLetter"

local localPlayer = Players.LocalPlayer
local started = false
local activeRoute: number? = nil
local activeGui: ScreenGui? = nil

local MemoryTourLetterController = {}

local function destroyExistingGuis(playerGui: PlayerGui)
    for _, child in playerGui:GetChildren() do
        if child.Name == GUI_NAME and child:IsA("ScreenGui") then
            child:Destroy()
        end
    end
end

local function dismissLetter()
    local route = activeRoute
    if not route then
        return
    end

    activeRoute = nil
    ContextActionService:UnbindAction(DISMISS_ACTION)
    GuiService.SelectedObject = nil

    local gui = activeGui
    activeGui = nil
    if gui and gui.Parent then
        gui:Destroy()
    end

    local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
    if playerGui then
        playerGui:SetAttribute(ACTIVE_ROUTE_ATTRIBUTE, nil)
    end
    Remotes.get().MemoryTourLetterDismissed:FireServer(route)
end

local function createLetterGui(titleText: string, messageText: string): ScreenGui
    local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui
    destroyExistingGuis(playerGui)

    local screenGui = Instance.new("ScreenGui")
    screenGui.Name = GUI_NAME
    screenGui.ResetOnSpawn = false
    screenGui.IgnoreGuiInset = true
    screenGui.DisplayOrder = 90
    screenGui.Parent = playerGui

    local dim = Instance.new("Frame")
    dim.Name = "Dim"
    dim.Size = UDim2.fromScale(1, 1)
    dim.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
    dim.BackgroundTransparency = 0.35
    dim.BorderSizePixel = 0
    dim.Parent = screenGui

    local paper = Instance.new("ImageLabel")
    paper.Name = "Paper"
    paper.AnchorPoint = Vector2.new(0.5, 0.5)
    paper.Position = UDim2.fromScale(0.5, 0.5)
    paper.Size = UDim2.fromScale(0.62, 0.72)
    paper.BackgroundColor3 = Color3.fromRGB(214, 190, 140)
    paper.BorderSizePixel = 0
    paper.Image = RamboDialogue.SECRET_PAPER_IMAGE
    paper.ScaleType = Enum.ScaleType.Stretch
    paper.Parent = screenGui

    local paperCorner = Instance.new("UICorner")
    paperCorner.CornerRadius = UDim.new(0, 8)
    paperCorner.Parent = paper

    local paperStroke = Instance.new("UIStroke")
    paperStroke.Color = Color3.fromRGB(92, 68, 36)
    paperStroke.Thickness = 3
    paperStroke.Parent = paper

    local aspect = Instance.new("UIAspectRatioConstraint")
    aspect.AspectRatio = 0.72
    aspect.Parent = paper

    local title = Instance.new("TextLabel")
    title.Name = "Title"
    title.Position = UDim2.fromScale(0.1, 0.075)
    title.Size = UDim2.fromScale(0.8, 0.12)
    title.BackgroundTransparency = 1
    title.Font = Enum.Font.Fondamento
    title.Text = titleText
    title.TextColor3 = Color3.fromRGB(70, 48, 28)
    title.TextScaled = true
    title.TextWrapped = true
    title.Parent = paper

    local titleLimit = Instance.new("UITextSizeConstraint")
    titleLimit.MinTextSize = 18
    titleLimit.MaxTextSize = 34
    titleLimit.Parent = title

    local divider = Instance.new("Frame")
    divider.Name = "Divider"
    divider.Position = UDim2.fromScale(0.12, 0.205)
    divider.Size = UDim2.fromScale(0.76, 0.004)
    divider.BackgroundColor3 = Color3.fromRGB(92, 68, 36)
    divider.BackgroundTransparency = 0.25
    divider.BorderSizePixel = 0
    divider.Parent = paper

    local message = Instance.new("TextLabel")
    message.Name = "Message"
    message.Position = UDim2.fromScale(0.1, 0.24)
    message.Size = UDim2.fromScale(0.8, 0.56)
    message.BackgroundTransparency = 1
    message.Font = Enum.Font.Fondamento
    message.Text = messageText
    message.TextColor3 = Color3.fromRGB(55, 38, 22)
    message.TextScaled = true
    message.TextWrapped = true
    message.TextXAlignment = Enum.TextXAlignment.Left
    message.TextYAlignment = Enum.TextYAlignment.Top
    message.Parent = paper

    local messageLimit = Instance.new("UITextSizeConstraint")
    messageLimit.MinTextSize = 14
    messageLimit.MaxTextSize = 28
    messageLimit.Parent = message

    local continue = Instance.new("TextButton")
    continue.Name = "Continue"
    continue.AnchorPoint = Vector2.new(0.5, 1)
    continue.Position = UDim2.fromScale(0.5, 0.94)
    continue.Size = UDim2.fromScale(0.52, 0.085)
    continue.BackgroundColor3 = Color3.fromRGB(92, 68, 36)
    continue.BorderSizePixel = 0
    continue.Font = Enum.Font.GothamBold
    continue.Text = "CONTINUE"
    continue.TextColor3 = Color3.fromRGB(255, 236, 200)
    continue.TextScaled = true
    continue.Selectable = true
    continue.Parent = paper

    local continueCorner = Instance.new("UICorner")
    continueCorner.CornerRadius = UDim.new(0, 10)
    continueCorner.Parent = continue

    local continueLimit = Instance.new("UITextSizeConstraint")
    continueLimit.MinTextSize = 15
    continueLimit.MaxTextSize = 22
    continueLimit.Parent = continue

    continue.Activated:Connect(dismissLetter)
    GuiService.SelectedObject = continue
    return screenGui
end

local function showLetter(payload: any)
    if typeof(payload) ~= "table" then
        return
    end
    local route = payload.route
    local title = payload.title
    local message = payload.message
    if typeof(route) ~= "number" or route % 1 ~= 0 then
        return
    end
    if typeof(title) ~= "string" or typeof(message) ~= "string" then
        return
    end

    local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui
    if playerGui:GetAttribute(ACTIVE_ROUTE_ATTRIBUTE) == route then
        return
    end

    if activeRoute then
        ContextActionService:UnbindAction(DISMISS_ACTION)
    end
    activeRoute = route
    playerGui:SetAttribute(ACTIVE_ROUTE_ATTRIBUTE, route)
    activeGui = createLetterGui(title, message)

    ContextActionService:BindActionAtPriority(
        DISMISS_ACTION,
        function(_actionName: string, inputState: Enum.UserInputState)
            if inputState == Enum.UserInputState.Begin then
                dismissLetter()
                return Enum.ContextActionResult.Sink
            end
            return Enum.ContextActionResult.Pass
        end,
        false,
        3000,
        Enum.KeyCode.Return,
        Enum.KeyCode.Space,
        Enum.KeyCode.ButtonA,
        Enum.KeyCode.ButtonB
    )
end

function MemoryTourLetterController.start()
    if started then
        return
    end
    started = true
    Remotes.get().MemoryTourLetterShow.OnClientEvent:Connect(showLetter)
end

return table.freeze(MemoryTourLetterController)
