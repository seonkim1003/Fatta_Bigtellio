--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")
local TextChatService = game:GetService("TextChatService")
local Workspace = game:GetService("Workspace")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))
local MemoryTourCameraController = require(script.Parent.MemoryTourCameraController)
local MemoryTourDialogueController = require(script.Parent.MemoryTourDialogueController)

local CAMERA_TWEEN = TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
local BACKGROUND_TWEEN = TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local ARRIVAL_PAUSE_SECONDS = 3
local REVEAL_DELAY_SECONDS = 2
local SECONDS_PER_CHARACTER = 0.035
local PLAY_AGAIN_DELAY_SECONDS = 10

local active = false
local started = false

local MemoryFinaleController = {}

local function findMessageBoard(): BasePart?
    local world = Workspace:FindFirstChild("World")
    local finale = if world then world:FindFirstChild("BirthdayFinale") else nil
    local board = if finale then finale:FindFirstChild("FinalMessageBoard") else nil
    if board and board:IsA("BasePart") then
        return board
    end
    return nil
end

local function createMessageGui(): (ScreenGui, Frame, TextLabel)
    local gui = Instance.new("ScreenGui")
    gui.Name = "FinalMessageRevealGui"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.DisplayOrder = 100

    local background = Instance.new("Frame")
    background.Name = "Background"
    background.Size = UDim2.fromScale(1, 1)
    background.BackgroundColor3 = Color3.fromRGB(31, 27, 45)
    background.BackgroundTransparency = 1
    background.BorderSizePixel = 0
    background.Parent = gui

    local message = Instance.new("TextLabel")
    message.Name = "Message"
    message.AnchorPoint = Vector2.new(0.5, 0.5)
    message.Position = UDim2.fromScale(0.5, 0.46)
    message.Size = UDim2.fromScale(0.78, 0.74)
    message.BackgroundTransparency = 1
    message.TextColor3 = Color3.fromRGB(255, 244, 230)
    message.TextTransparency = 1
    message.TextXAlignment = Enum.TextXAlignment.Center
    message.TextYAlignment = Enum.TextYAlignment.Center
    message.TextWrapped = true
    message.TextScaled = true
    message.Font = Enum.Font.GothamMedium
    message.Parent = background

    local textConstraint = Instance.new("UITextSizeConstraint")
    textConstraint.MinTextSize = 18
    textConstraint.MaxTextSize = 42
    textConstraint.Parent = message

    gui.Parent = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
    return gui, background, message
end

local function revealFinalMessage()
    if active then
        return
    end
    active = true
    MemoryTourDialogueController.stop()
    MemoryTourCameraController.stop()

    -- Let the player take in the start of the walkway before the finale takes
    -- over the camera.
    task.wait(ARRIVAL_PAUSE_SECONDS)

    local board = findMessageBoard()
    local camera = Workspace.CurrentCamera
    if not board or not camera then
        active = false
        return
    end

    local rawMessageText = board:GetAttribute("MessageText")
    local messageText: string
    if typeof(rawMessageText) == "string" then
        messageText = rawMessageText
    else
        messageText = "Happy birthday."
    end

    local _, background, messageLabel = createMessageGui()
    local cameraPosition = board.Position + board.CFrame.LookVector * 40 + board.CFrame.UpVector * 2
    local cameraTarget = CFrame.lookAt(cameraPosition, board.Position + board.CFrame.UpVector * 1.5)

    camera.CameraType = Enum.CameraType.Scriptable
    local cameraTween = TweenService:Create(camera, CAMERA_TWEEN, {
        CFrame = cameraTarget,
        FieldOfView = 42,
    })
    cameraTween:Play()
    cameraTween.Completed:Wait()

    task.wait(REVEAL_DELAY_SECONDS)
    messageLabel.Text = messageText
    messageLabel.MaxVisibleGraphemes = 0
    TweenService:Create(background, BACKGROUND_TWEEN, { BackgroundTransparency = 0.04 }):Play()
    local textTween = TweenService:Create(messageLabel, BACKGROUND_TWEEN, { TextTransparency = 0 })
    textTween:Play()
    textTween.Completed:Wait()

    local characterCount = utf8.len(messageText) or #messageText
    for index = 1, characterCount do
        messageLabel.MaxVisibleGraphemes = index
        task.wait(SECONDS_PER_CHARACTER)
    end

    task.wait(PLAY_AGAIN_DELAY_SECONDS)
    if not active or not background.Parent then
        return
    end

    local buttonBar = Instance.new("Frame")
    buttonBar.Name = "Choices"
    buttonBar.AnchorPoint = Vector2.new(0.5, 0.5)
    buttonBar.Position = UDim2.fromScale(0.5, 0.92)
    buttonBar.Size = UDim2.fromScale(0.92, 0.075)
    buttonBar.BackgroundTransparency = 1
    buttonBar.Parent = background

    local layout = Instance.new("UIListLayout")
    layout.FillDirection = Enum.FillDirection.Horizontal
    layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
    layout.VerticalAlignment = Enum.VerticalAlignment.Center
    layout.Padding = UDim.new(0.018, 0)
    layout.Parent = buttonBar

    local function choiceButton(name: string, text: string, color: Color3): TextButton
        local button = Instance.new("TextButton")
        button.Name = name
        button.Size = UDim2.fromScale(0.3, 1)
        button.BackgroundColor3 = color
        button.BackgroundTransparency = 1
        button.BorderSizePixel = 0
        button.Text = text
        button.TextColor3 = Color3.fromRGB(40, 34, 62)
        button.TextTransparency = 1
        button.TextScaled = true
        button.Font = Enum.Font.GothamBold
        button.Selectable = true
        button.Parent = buttonBar

        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, 14)
        corner.Parent = button
        local textLimit = Instance.new("UITextSizeConstraint")
        textLimit.MinTextSize = 11
        textLimit.MaxTextSize = 23
        textLimit.Parent = button
        TweenService:Create(button, BACKGROUND_TWEEN, {
            BackgroundTransparency = 0,
            TextTransparency = 0,
        }):Play()
        return button
    end

    local playAgain = choiceButton("PlayAgain", "PLAY AGAIN", Color3.fromRGB(205, 205, 215))
    local eatDogs = choiceButton("EatDogs", "EAT RAMBO AND GIGI", Color3.fromRGB(255, 160, 145))
    local exit = choiceButton("Exit", "EXIT", Color3.fromRGB(205, 205, 215))
    GuiService.SelectedObject = eatDogs

    -- PLAY AGAIN and EXIT are intentionally fake choices for this ending.
    local activated = false
    eatDogs.Activated:Connect(function()
        if activated then
            return
        end
        activated = true
        for _, button in { playAgain, eatDogs, exit } do
            button.Active = false
        end
        eatDogs.Text = "PREPARING THE OVEN..."
        GuiService.SelectedObject = nil
        local gui = background.Parent
        if gui and gui:IsA("ScreenGui") then
            gui.Enabled = false
        end
        Remotes.get().MemoryFinaleEatDogs:FireServer()
    end)
end

local function showReaction(message: string)
    local player = Players.LocalPlayer
    local character = player.Character
    if character then
        pcall(function()
            TextChatService:DisplayBubble(character, message)
        end)
    end

    local gui = Instance.new("ScreenGui")
    gui.Name = "MeatReactionGui"
    gui.ResetOnSpawn = false
    gui.DisplayOrder = 80
    local label = Instance.new("TextLabel")
    label.AnchorPoint = Vector2.new(0.5, 0.5)
    label.Position = UDim2.fromScale(0.5, 0.22)
    label.Size = UDim2.fromScale(0.7, 0.12)
    label.BackgroundTransparency = 1
    label.Text = string.upper(message) .. "!"
    label.TextColor3 = Color3.fromRGB(255, 230, 160)
    label.TextStrokeColor3 = Color3.fromRGB(55, 25, 20)
    label.TextStrokeTransparency = 0
    label.TextScaled = true
    label.Font = Enum.Font.GothamBlack
    label.Parent = gui
    gui.Parent = player:WaitForChild("PlayerGui")
    task.delay(2.5, function()
        if gui.Parent then
            gui:Destroy()
        end
    end)
end

local function handleFeastCinematic(stage: any, scene: any)
    if typeof(stage) ~= "string" then
        return
    end
    local camera = Workspace.CurrentCamera
    if not camera then
        return
    end

    if stage == "oven" and typeof(scene) == "Instance" then
        local marker = scene:FindFirstChild("OvenCamera")
        if marker and marker:IsA("BasePart") then
            camera.CameraType = Enum.CameraType.Scriptable
            local tween = TweenService:Create(camera, CAMERA_TWEEN, {
                CFrame = marker.CFrame,
                FieldOfView = 48,
            })
            tween:Play()
        end
        return
    end

    if stage == "dining" then
        camera.CameraType = Enum.CameraType.Custom
        camera.FieldOfView = 70
        local finaleGui = Players.LocalPlayer.PlayerGui:FindFirstChild("FinalMessageRevealGui")
        if finaleGui then
            finaleGui:Destroy()
        end
        MemoryTourDialogueController.resume()
        MemoryTourCameraController.resume()
        active = false
    end
end

function MemoryFinaleController.start()
    if started then
        return
    end
    started = true
    local remotes = Remotes.get()
    remotes.MemoryFinaleReveal.OnClientEvent:Connect(revealFinalMessage)
    remotes.MemoryFinaleFeastCinematic.OnClientEvent:Connect(handleFeastCinematic)
    remotes.MemoryMeatReaction.OnClientEvent:Connect(function(message: any)
        if typeof(message) == "string" then
            showReaction(message)
        end
    end)
end

return table.freeze(MemoryFinaleController)
