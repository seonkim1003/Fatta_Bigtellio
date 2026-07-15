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
local FINAL_MESSAGE_GUI_NAME = "FinalMessageRevealGui"
local FINAL_MESSAGE_ACTIVE_ATTRIBUTE = "MemoryFinaleRevealActive"
local FEAST_HUD_NAMES = {
    FlightGui = true,
    ButterCountGui = true,
    BurgerCountGui = true,
    ObjectiveHintGui = true,
}

local active = false
local started = false
local feastHiddenGuis: { [string]: boolean } = {}

local MemoryFinaleController = {}

local function destroyExistingFinalMessageGuis()
    local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
    for _, child in playerGui:GetChildren() do
        if child.Name == FINAL_MESSAGE_GUI_NAME and child:IsA("ScreenGui") then
            child:Destroy()
        end
    end
end

local function hideGameplayHudForFeast()
    local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
    table.clear(feastHiddenGuis)
    for _, child in playerGui:GetChildren() do
        if child:IsA("ScreenGui") and FEAST_HUD_NAMES[child.Name] and child.Enabled then
            feastHiddenGuis[child.Name] = true
            child.Enabled = false
        end
    end
end

local function restoreGameplayHudAfterFeast()
    local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
    for name in feastHiddenGuis do
        local gui = playerGui:FindFirstChild(name)
        if gui and gui:IsA("ScreenGui") then
            gui.Enabled = true
        end
    end
    table.clear(feastHiddenGuis)
end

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
    destroyExistingFinalMessageGuis()

    local gui = Instance.new("ScreenGui")
    gui.Name = FINAL_MESSAGE_GUI_NAME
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
    message.Text = ""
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

    gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
    return gui, background, message
end

local function revealFinalMessage()
    local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
    if active or playerGui:GetAttribute(FINAL_MESSAGE_ACTIVE_ATTRIBUTE) == true then
        return
    end
    active = true
    playerGui:SetAttribute(FINAL_MESSAGE_ACTIVE_ATTRIBUTE, true)
    MemoryTourDialogueController.stop()
    MemoryTourCameraController.stop()

    -- Let the player take in the start of the walkway before the finale takes
    -- over the camera.
    task.wait(ARRIVAL_PAUSE_SECONDS)

    local board = findMessageBoard()
    local camera = Workspace.CurrentCamera
    if not board or not camera then
        active = false
        playerGui:SetAttribute(FINAL_MESSAGE_ACTIVE_ATTRIBUTE, nil)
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
    messageLabel.Text = ""
    TweenService:Create(background, BACKGROUND_TWEEN, { BackgroundTransparency = 0.04 }):Play()
    local textTween = TweenService:Create(messageLabel, BACKGROUND_TWEEN, { TextTransparency = 0 })
    textTween:Play()
    textTween.Completed:Wait()

    -- True typewriter only: grow Text character-by-character (no pre-written ghost pass).
    local characterCount = utf8.len(messageText) or #messageText
    for index = 1, characterCount do
        local offset = utf8.offset(messageText, index + 1)
        messageLabel.Text = if offset then string.sub(messageText, 1, offset - 1) else messageText
        task.wait(SECONDS_PER_CHARACTER)
    end
    messageLabel.Text = messageText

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

local function showFeastInstruction()
    local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
    local previous = playerGui:FindFirstChild("FeastInstructionGui")
    if previous then
        previous:Destroy()
    end

    local gui = Instance.new("ScreenGui")
    gui.Name = "FeastInstructionGui"
    gui.ResetOnSpawn = false
    gui.DisplayOrder = 85

    local label = Instance.new("TextLabel")
    label.Name = "Instruction"
    label.AnchorPoint = Vector2.new(0.5, 1)
    label.Position = UDim2.fromScale(0.5, 0.94)
    label.Size = UDim2.fromScale(0.76, 0.1)
    label.BackgroundColor3 = Color3.fromRGB(45, 30, 24)
    label.BackgroundTransparency = 0.12
    label.BorderSizePixel = 0
    label.Text = "RAMBO IS EQUIPPED — CLICK, TAP, OR PRESS RT TO TAKE 3 BITES. THEN EAT GIGI."
    label.TextColor3 = Color3.fromRGB(255, 230, 180)
    label.TextScaled = true
    label.TextWrapped = true
    label.Font = Enum.Font.GothamBold
    label.Parent = gui

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 14)
    corner.Parent = label

    local sizeLimit = Instance.new("UITextSizeConstraint")
    sizeLimit.MinTextSize = 12
    sizeLimit.MaxTextSize = 22
    sizeLimit.Parent = label

    gui.Parent = playerGui
    task.delay(9, function()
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

    local markerName = if stage == "oven"
        then "OvenCamera"
        elseif stage == "oven_close" then "OvenCloseCamera"
        elseif stage == "dining" then "DiningCamera"
        else nil
    if markerName and typeof(scene) == "Instance" then
        if stage == "oven" then
            destroyExistingFinalMessageGuis()
            Players.LocalPlayer.PlayerGui:SetAttribute(FINAL_MESSAGE_ACTIVE_ATTRIBUTE, nil)
            hideGameplayHudForFeast()
        end
        if stage == "dining" then
            destroyExistingFinalMessageGuis()
            Players.LocalPlayer.PlayerGui:SetAttribute(FINAL_MESSAGE_ACTIVE_ATTRIBUTE, nil)
        end

        local marker = scene:FindFirstChild(markerName)
        if marker and marker:IsA("BasePart") then
            camera.CameraType = Enum.CameraType.Scriptable
            local tween = TweenService:Create(camera, CAMERA_TWEEN, {
                CFrame = marker.CFrame,
                FieldOfView = if stage == "oven_close" then 44 else 50,
            })
            tween:Play()
        end
        return
    end

    if stage == "dining_ready" then
        restoreGameplayHudAfterFeast()
        camera.CameraType = Enum.CameraType.Custom
        camera.FieldOfView = 70
        local character = Players.LocalPlayer.Character
        local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
        if humanoid then
            camera.CameraSubject = humanoid
        end
        showFeastInstruction()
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
