--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))
local DialoguePortrait = require(script.Parent.DialoguePortrait)

type DialogueLine = {
    speaker: string,
    text: string,
}

local DISPLAY_SECONDS = 4.5
local RAMBO_COLOR = Color3.fromRGB(224, 170, 95)
local GIGI_COLOR = Color3.fromRGB(245, 155, 190)
local CREAM = Color3.fromRGB(255, 244, 225)
local DARK = Color3.fromRGB(35, 37, 48)

local started = false
local displaying = false
local stopped = false
local queue: { DialogueLine } = {}
local screenGui: ScreenGui? = nil
local speakerLabel: TextLabel? = nil
local bodyLabel: TextLabel? = nil
local portraitWidgets: {
    frame: Frame,
    image: Frame,
    stroke: UIStroke,
}? = nil

local MemoryTourDialogueController = {}

local function createGui(): (ScreenGui, TextLabel, TextLabel)
    local gui = Instance.new("ScreenGui")
    gui.Name = "MemoryTourDialogueGui"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.DisplayOrder = 25
    gui.ClipToDeviceSafeArea = false

    local frame = Instance.new("Frame")
    frame.Name = "DialogueCard"
    frame.AnchorPoint = Vector2.new(0.5, 1)
    frame.Position = UDim2.new(0.5, 0, 1, -12)
    frame.Size = UDim2.fromScale(0.72, 0.18)
    frame.BackgroundColor3 = DARK
    frame.BackgroundTransparency = 0.08
    frame.BorderSizePixel = 0
    frame.ClipsDescendants = false
    frame.Parent = gui

    local sizeConstraint = Instance.new("UISizeConstraint")
    sizeConstraint.MinSize = Vector2.new(320, 120)
    sizeConstraint.MaxSize = Vector2.new(760, 170)
    sizeConstraint.Parent = frame

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 18)
    corner.Parent = frame

    local stroke = Instance.new("UIStroke")
    stroke.Color = CREAM
    stroke.Transparency = 0.5
    stroke.Thickness = 2
    stroke.Parent = frame

    portraitWidgets = DialoguePortrait.mountRambo(frame, RAMBO_COLOR, "TopLeft")

    local textLeftScale = 0.16
    local speaker = Instance.new("TextLabel")
    speaker.Name = "Speaker"
    speaker.Position = UDim2.fromScale(textLeftScale, 0.08)
    speaker.Size = UDim2.fromScale(0.8, 0.27)
    speaker.BackgroundTransparency = 1
    speaker.TextXAlignment = Enum.TextXAlignment.Left
    speaker.TextScaled = true
    speaker.Font = Enum.Font.GothamBold
    speaker.Parent = frame

    local speakerLimit = Instance.new("UITextSizeConstraint")
    speakerLimit.MaxTextSize = 25
    speakerLimit.MinTextSize = 15
    speakerLimit.Parent = speaker

    local body = Instance.new("TextLabel")
    body.Name = "Body"
    body.Position = UDim2.fromScale(textLeftScale, 0.37)
    body.Size = UDim2.fromScale(0.8, 0.52)
    body.BackgroundTransparency = 1
    body.TextColor3 = CREAM
    body.TextXAlignment = Enum.TextXAlignment.Left
    body.TextYAlignment = Enum.TextYAlignment.Top
    body.TextWrapped = true
    body.TextScaled = true
    body.Font = Enum.Font.GothamMedium
    body.Parent = frame

    local bodyLimit = Instance.new("UITextSizeConstraint")
    bodyLimit.MaxTextSize = 24
    bodyLimit.MinTextSize = 13
    bodyLimit.Parent = body

    gui.Enabled = false
    gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
    return gui, speaker, body
end

local function setSpeakerPortrait(speakerName: string)
    local widgets = portraitWidgets
    if not widgets then
        return
    end

    local isGigi = speakerName == "Gigi"
    if isGigi then
        DialoguePortrait.setGigi(widgets, GIGI_COLOR)
    else
        DialoguePortrait.setRambo(widgets, RAMBO_COLOR)
    end
end

local function ensureGui()
    if screenGui and speakerLabel and bodyLabel then
        return
    end
    screenGui, speakerLabel, bodyLabel = createGui()
end

local function displayQueue()
    if displaying then
        return
    end
    displaying = true

    task.spawn(function()
        ensureGui()
        while #queue > 0 do
            local line = table.remove(queue, 1)
            if not line then
                break
            end
            local gui = screenGui
            local speaker = speakerLabel
            local body = bodyLabel
            if gui and speaker and body then
                speaker.Text = line.speaker
                speaker.TextColor3 = if line.speaker == "Gigi" then GIGI_COLOR else RAMBO_COLOR
                setSpeakerPortrait(line.speaker)
                body.Text = line.text
                gui.Enabled = true
                task.wait(DISPLAY_SECONDS)
            end
        end

        if screenGui then
            screenGui.Enabled = false
        end
        displaying = false
    end)
end

function MemoryTourDialogueController.start()
    if started then
        return
    end
    started = true

    Remotes.get().MemoryTourDialogue.OnClientEvent:Connect(function(payload: any)
        if stopped then
            return
        end
        if typeof(payload) ~= "table" then
            return
        end
        local speaker = payload.speaker
        local text = payload.text
        if typeof(speaker) ~= "string" or typeof(text) ~= "string" then
            return
        end

        table.insert(queue, {
            speaker = speaker,
            text = text,
        })
        displayQueue()
    end)
end

function MemoryTourDialogueController.stop()
    stopped = true
    table.clear(queue)
    if screenGui then
        screenGui.Enabled = false
    end
end

function MemoryTourDialogueController.resume()
    stopped = false
end

return table.freeze(MemoryTourDialogueController)
