--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))
local RamboDialogue =
    require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RamboDialogue"))
local DialoguePortrait = require(script.Parent.DialoguePortrait)
local FlightController = require(script.Parent.FlightController)

local CAMERA_TWEEN_INFO = TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local FOV_TWEEN_INFO = TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local TYPEWRITER_SECONDS_PER_CHAR = 0.028
local CUTSCENE_FOV = 38
local DEFAULT_FOV = 70
local DEFAULT_WALK_SPEED = 16
local DEFAULT_JUMP_HEIGHT = 7.2
local SECRET_PAGES = table.freeze({
    "you're gay.",
    [[Dear Bella,

You're just a fat fricking chud and I really do hate you. So to showcase my hate i made a game that displays you're obesity and chudness. It took me so long to make this because it takes to load in pictures of you due to how much space it takes up.

Enjoy it.

Sincerely,
Isaac]],
})

type StartPayload = {
    lines: { string },
    burp: boolean?,
    awaitChoice: boolean?,
    showPaper: boolean?,
    keepOpen: boolean?,
}

local localPlayer = Players.LocalPlayer
local started = false
local active = false
local advancing = false
local waitingForChoice = false
local awaitChoiceAtEnd = false
local lineIndex = 0
local lines: { string } = {}
local typeToken = 0

local savedFov: number? = nil
local savedWalkSpeed: number? = nil
local savedJumpHeight: number? = nil
local cameraTween: Tween? = nil
local fovTween: Tween? = nil
local inputConnection: RBXScriptConnection? = nil
local freezeConnection: RBXScriptConnection? = nil

local gui: ScreenGui? = nil
local speakerLabel: TextLabel? = nil
local bodyLabel: TextLabel? = nil
local hintLabel: TextLabel? = nil
local choiceFrame: Frame? = nil
local paperGui: ScreenGui? = nil
local secretPage = 1

local RamboDialogueController = {}

local function getRamboModel(): Model?
    local world = Workspace:FindFirstChild("World")
    if not world then
        return nil
    end
    local display = world:FindFirstChild("RamboDisplay")
    if not display then
        return nil
    end
    local dog = display:FindFirstChild("Rambo")
    if dog and dog:IsA("Model") then
        return dog
    end
    return nil
end

local function getHumanoid(): Humanoid?
    local character = localPlayer.Character
    if not character then
        return nil
    end
    return character:FindFirstChildOfClass("Humanoid")
end

local function cancelTweens()
    if cameraTween then
        cameraTween:Cancel()
        cameraTween = nil
    end
    if fovTween then
        fovTween:Cancel()
        fovTween = nil
    end
end

local function setChoicesVisible(visible: boolean)
    if choiceFrame then
        choiceFrame.Visible = visible
    end
end

local function ensurePaperGui()
    if paperGui and paperGui.Parent then
        return
    end

    local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui
    local previous = playerGui:FindFirstChild("RamboSecretPaperGui")
    if previous then
        previous:Destroy()
    end

    local screenGui = Instance.new("ScreenGui")
    screenGui.Name = "RamboSecretPaperGui"
    screenGui.ResetOnSpawn = false
    screenGui.IgnoreGuiInset = true
    screenGui.DisplayOrder = 90
    screenGui.Enabled = false
    screenGui.Parent = playerGui

    local dim = Instance.new("TextButton")
    dim.Name = "Dim"
    dim.AutoButtonColor = false
    dim.Text = ""
    dim.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
    dim.BackgroundTransparency = 0.35
    dim.BorderSizePixel = 0
    dim.Size = UDim2.fromScale(1, 1)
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

    local text = Instance.new("TextLabel")
    text.Name = "SecretText"
    text.BackgroundTransparency = 1
    text.Position = UDim2.fromScale(0.1, 0.12)
    text.Size = UDim2.fromScale(0.8, 0.76)
    text.Font = Enum.Font.Fondamento
    text.Text = SECRET_PAGES[1]
    text.TextColor3 = Color3.fromRGB(55, 38, 22)
    text.TextSize = 28
    text.TextWrapped = true
    text.TextXAlignment = Enum.TextXAlignment.Left
    text.TextYAlignment = Enum.TextYAlignment.Top
    text.Parent = paper

    local close = Instance.new("TextButton")
    close.Name = "Close"
    close.AnchorPoint = Vector2.new(1, 0)
    close.Position = UDim2.new(1, -16, 0, 16)
    close.Size = UDim2.fromOffset(44, 44)
    close.BackgroundColor3 = Color3.fromRGB(70, 48, 28)
    close.BorderSizePixel = 0
    close.Font = Enum.Font.GothamBold
    close.Text = "X"
    close.TextColor3 = Color3.fromRGB(255, 236, 200)
    close.TextSize = 22
    close.Parent = paper

    local closeCorner = Instance.new("UICorner")
    closeCorner.CornerRadius = UDim.new(0, 10)
    closeCorner.Parent = close

    local pageNumber = Instance.new("TextLabel")
    pageNumber.Name = "PageNumber"
    pageNumber.AnchorPoint = Vector2.new(0.5, 1)
    pageNumber.Position = UDim2.new(0.5, 0, 1, -20)
    pageNumber.Size = UDim2.fromOffset(80, 30)
    pageNumber.BackgroundTransparency = 1
    pageNumber.Font = Enum.Font.Fondamento
    pageNumber.Text = "1 / 2"
    pageNumber.TextColor3 = Color3.fromRGB(92, 68, 36)
    pageNumber.TextSize = 18
    pageNumber.Parent = paper

    local pageTurn = Instance.new("TextButton")
    pageTurn.Name = "PageTurn"
    pageTurn.AnchorPoint = Vector2.new(1, 1)
    pageTurn.Position = UDim2.new(1, -24, 1, -16)
    pageTurn.Size = UDim2.fromOffset(116, 40)
    pageTurn.BackgroundColor3 = Color3.fromRGB(92, 68, 36)
    pageTurn.BorderSizePixel = 0
    pageTurn.Font = Enum.Font.GothamBold
    pageTurn.Text = "NEXT >"
    pageTurn.TextColor3 = Color3.fromRGB(255, 236, 200)
    pageTurn.TextSize = 17
    pageTurn.Parent = paper

    local pageTurnCorner = Instance.new("UICorner")
    pageTurnCorner.CornerRadius = UDim.new(0, 9)
    pageTurnCorner.Parent = pageTurn

    local function showPage(page: number)
        secretPage = math.clamp(page, 1, #SECRET_PAGES)
        text.Text = SECRET_PAGES[secretPage]
        text.TextSize = if secretPage == 1 then 34 else 22
        text.TextXAlignment = if secretPage == 1
            then Enum.TextXAlignment.Center
            else Enum.TextXAlignment.Left
        text.TextYAlignment = if secretPage == 1
            then Enum.TextYAlignment.Center
            else Enum.TextYAlignment.Top
        pageNumber.Text = string.format("%d / %d", secretPage, #SECRET_PAGES)
        pageTurn.Text = if secretPage == 1 then "NEXT >" else "< BACK"
    end

    pageTurn.Activated:Connect(function()
        showPage(if secretPage == 1 then 2 else 1)
    end)

    local function hide()
        screenGui.Enabled = false
    end
    close.Activated:Connect(hide)
    dim.Activated:Connect(hide)

    paperGui = screenGui
    showPage(1)
end

local function showSecretPaper()
    ensurePaperGui()
    if paperGui then
        local text = paperGui:FindFirstChild("SecretText", true)
        local pageNumber = paperGui:FindFirstChild("PageNumber", true)
        local pageTurn = paperGui:FindFirstChild("PageTurn", true)
        secretPage = 1
        if text and text:IsA("TextLabel") then
            text.Text = SECRET_PAGES[1]
            text.TextSize = 34
            text.TextXAlignment = Enum.TextXAlignment.Center
            text.TextYAlignment = Enum.TextYAlignment.Center
        end
        if pageNumber and pageNumber:IsA("TextLabel") then
            pageNumber.Text = string.format("1 / %d", #SECRET_PAGES)
        end
        if pageTurn and pageTurn:IsA("TextButton") then
            pageTurn.Text = "NEXT >"
        end
        paperGui.Enabled = true
    end
end

local function ensureGui()
    if gui and gui.Parent then
        return
    end

    local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui
    local previous = playerGui:FindFirstChild("RamboDialogueGui")
    if previous then
        previous:Destroy()
    end

    local screenGui = Instance.new("ScreenGui")
    screenGui.Name = "RamboDialogueGui"
    screenGui.ResetOnSpawn = false
    screenGui.IgnoreGuiInset = true
    screenGui.DisplayOrder = 80
    screenGui.Enabled = false
    screenGui.Parent = playerGui

    local dim = Instance.new("Frame")
    dim.Name = "Dim"
    dim.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
    dim.BackgroundTransparency = 0.55
    dim.BorderSizePixel = 0
    dim.Size = UDim2.fromScale(1, 1)
    dim.Active = false
    dim.Parent = screenGui

    local panel = Instance.new("Frame")
    panel.Name = "DialoguePanel"
    panel.AnchorPoint = Vector2.new(0.5, 1)
    panel.Position = UDim2.new(0.5, 0, 1, -28)
    panel.Size = UDim2.new(0.9, 0, 0, 210)
    panel.BackgroundColor3 = Color3.fromRGB(22, 24, 30)
    panel.BackgroundTransparency = 0.08
    panel.BorderSizePixel = 0
    panel.Active = false
    panel.ClipsDescendants = false
    panel.Parent = screenGui

    local panelCorner = Instance.new("UICorner")
    panelCorner.CornerRadius = UDim.new(0, 16)
    panelCorner.Parent = panel

    local panelStroke = Instance.new("UIStroke")
    panelStroke.Color = Color3.fromRGB(255, 214, 120)
    panelStroke.Thickness = 2
    panelStroke.Transparency = 0.25
    panelStroke.Parent = panel

    local maxSize = Instance.new("UISizeConstraint")
    maxSize.MaxSize = Vector2.new(760, 240)
    maxSize.Parent = panel

    local textLeft = DialoguePortrait.contentLeftOffset()
    local portraitOk, portraitErr = pcall(function()
        DialoguePortrait.mountRambo(panel, Color3.fromRGB(255, 214, 120), "TopLeft")
    end)
    if not portraitOk then
        warn("[RamboDialogue] portrait mount failed:", portraitErr)
        textLeft = 22
    end

    local speaker = Instance.new("TextLabel")
    speaker.Name = "Speaker"
    speaker.BackgroundTransparency = 1
    speaker.Position = UDim2.fromOffset(textLeft, 14)
    speaker.Size = UDim2.new(1, -(textLeft + 22), 0, 28)
    speaker.Font = Enum.Font.GothamBold
    speaker.Text = RamboDialogue.SPEAKER
    speaker.TextColor3 = Color3.fromRGB(255, 214, 120)
    speaker.TextSize = 22
    speaker.TextXAlignment = Enum.TextXAlignment.Left
    speaker.Parent = panel

    local body = Instance.new("TextLabel")
    body.Name = "Body"
    body.BackgroundTransparency = 1
    body.Position = UDim2.fromOffset(textLeft, 48)
    body.Size = UDim2.new(1, -(textLeft + 22), 0, 60)
    body.Font = Enum.Font.Gotham
    body.Text = ""
    body.TextColor3 = Color3.fromRGB(245, 245, 245)
    body.TextSize = 22
    body.TextWrapped = true
    body.TextXAlignment = Enum.TextXAlignment.Left
    body.TextYAlignment = Enum.TextYAlignment.Top
    body.Parent = panel

    local hint = Instance.new("TextLabel")
    hint.Name = "Hint"
    hint.BackgroundTransparency = 1
    hint.AnchorPoint = Vector2.new(1, 0)
    hint.Position = UDim2.new(1, -18, 0, 112)
    hint.Size = UDim2.fromOffset(280, 22)
    hint.Font = Enum.Font.GothamMedium
    hint.Text = "Click / Tap / A  —  continue"
    hint.TextColor3 = Color3.fromRGB(190, 190, 200)
    hint.TextSize = 16
    hint.TextXAlignment = Enum.TextXAlignment.Right
    hint.Parent = panel

    local choices = Instance.new("Frame")
    choices.Name = "Choices"
    choices.BackgroundTransparency = 1
    choices.Position = UDim2.fromOffset(18, 138)
    choices.Size = UDim2.new(1, -36, 0, 56)
    choices.Visible = false
    choices.Parent = panel

    local list = Instance.new("UIListLayout")
    list.FillDirection = Enum.FillDirection.Horizontal
    list.HorizontalAlignment = Enum.HorizontalAlignment.Center
    list.VerticalAlignment = Enum.VerticalAlignment.Center
    list.Padding = UDim.new(0, 10)
    list.SortOrder = Enum.SortOrder.LayoutOrder
    list.Parent = choices

    for index, choiceId in RamboDialogue.CHOICE_ORDER do
        local button = Instance.new("TextButton")
        button.Name = "Choice_" .. choiceId
        button.LayoutOrder = index
        button.Size = UDim2.new(0.32, -4, 1, 0)
        button.BackgroundColor3 = Color3.fromRGB(255, 214, 120)
        button.BorderSizePixel = 0
        button.Font = Enum.Font.GothamBold
        button.Text = RamboDialogue.CHOICE_LABELS[choiceId] or choiceId
        button.TextColor3 = Color3.fromRGB(40, 28, 12)
        button.TextScaled = true
        button.Parent = choices

        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, 12)
        corner.Parent = button

        local padding = Instance.new("UIPadding")
        padding.PaddingLeft = UDim.new(0, 8)
        padding.PaddingRight = UDim.new(0, 8)
        padding.PaddingTop = UDim.new(0, 6)
        padding.PaddingBottom = UDim.new(0, 6)
        padding.Parent = button

        button.Activated:Connect(function()
            if not waitingForChoice or not active then
                return
            end
            waitingForChoice = false
            setChoicesVisible(false)
            if hintLabel then
                hintLabel.Text = "..."
            end
            Remotes.get().RamboDialogueChoice:FireServer(choiceId)
        end)
    end

    gui = screenGui
    speakerLabel = speaker
    bodyLabel = body
    hintLabel = hint
    choiceFrame = choices
    ensurePaperGui()
end

local function setGuiVisible(visible: boolean)
    ensureGui()
    if gui then
        gui.Enabled = visible
    end
end

local function stopFreezeLoop()
    if freezeConnection then
        freezeConnection:Disconnect()
        freezeConnection = nil
    end
end

local function startFreezeLoop()
    stopFreezeLoop()
    freezeConnection = RunService.RenderStepped:Connect(function()
        if not active then
            return
        end
        local humanoid = getHumanoid()
        if humanoid then
            humanoid.WalkSpeed = 0
            humanoid.JumpHeight = 0
        end
    end)
end

local function lockGameplay()
    FlightController.forceStop()

    local humanoid = getHumanoid()
    if humanoid then
        if savedWalkSpeed == nil then
            local speed = humanoid.WalkSpeed
            savedWalkSpeed = if speed > 0 then speed else DEFAULT_WALK_SPEED
        end
        if savedJumpHeight == nil then
            local jump = humanoid.JumpHeight
            savedJumpHeight = if jump > 0 then jump else DEFAULT_JUMP_HEIGHT
        end
        humanoid.WalkSpeed = 0
        humanoid.JumpHeight = 0
        humanoid.AutoRotate = false
        humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
    end

    startFreezeLoop()
end

local function unlockGameplay()
    stopFreezeLoop()

    if inputConnection then
        inputConnection:Disconnect()
        inputConnection = nil
    end

    local humanoid = getHumanoid()
    if humanoid then
        humanoid.WalkSpeed = savedWalkSpeed or DEFAULT_WALK_SPEED
        humanoid.JumpHeight = savedJumpHeight or DEFAULT_JUMP_HEIGHT
        humanoid.AutoRotate = true
        humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
        humanoid:ChangeState(Enum.HumanoidStateType.Running)
    end
    savedWalkSpeed = nil
    savedJumpHeight = nil

    UserInputService.MouseBehavior = Enum.MouseBehavior.Default
    UserInputService.MouseIconEnabled = true
end

local function focusCameraOnRambo()
    local dog = getRamboModel()
    local camera = Workspace.CurrentCamera
    if not dog or not camera then
        return
    end

    cancelTweens()
    if savedFov == nil then
        local currentFov = camera.FieldOfView
        savedFov = if currentFov > CUTSCENE_FOV + 1 then currentFov else DEFAULT_FOV
    end
    camera.CameraType = Enum.CameraType.Scriptable

    local boundsCF, boundsSize = dog:GetBoundingBox()
    local focus = boundsCF.Position + Vector3.new(0, boundsSize.Y * 0.18, 0)
    local distance = math.clamp(math.max(boundsSize.X, boundsSize.Y, boundsSize.Z) * 1.15, 9, 24)
    local cameraPos = focus
        + boundsCF.LookVector * distance
        + Vector3.new(0, boundsSize.Y * 0.12, 0)
    local goalCFrame = CFrame.lookAt(cameraPos, focus)

    local cTween = TweenService:Create(camera, CAMERA_TWEEN_INFO, { CFrame = goalCFrame })
    local fTween = TweenService:Create(camera, FOV_TWEEN_INFO, { FieldOfView = CUTSCENE_FOV })
    cameraTween = cTween
    fovTween = fTween
    cTween:Play()
    fTween:Play()
end

local function restoreCamera()
    cancelTweens()

    local camera = Workspace.CurrentCamera
    if not camera then
        savedFov = nil
        return
    end

    local targetFov = savedFov or DEFAULT_FOV
    savedFov = nil

    local humanoid = getHumanoid()
    camera.CameraType = Enum.CameraType.Custom
    if humanoid then
        camera.CameraSubject = humanoid
    end
    camera.FieldOfView = targetFov
end

local function typewrite(text: string)
    typeToken += 1
    local token = typeToken
    local label = bodyLabel
    if not label then
        return
    end

    label.Text = ""
    task.spawn(function()
        for index = 1, #text do
            if token ~= typeToken or not active then
                return
            end
            label.Text = string.sub(text, 1, index)
            task.wait(TYPEWRITER_SECONDS_PER_CHAR)
        end
    end)
end

local endDialogue: () -> ()
local showLine: (number) -> ()
local presentChoices: () -> ()

presentChoices = function()
    waitingForChoice = true
    setChoicesVisible(true)
    if hintLabel then
        hintLabel.Text = "Choose a reply"
    end
end

local function advanceDialogue()
    if not active or advancing or waitingForChoice then
        return
    end
    advancing = true

    local label = bodyLabel
    local current = lines[lineIndex]
    if label and current and label.Text ~= current then
        typeToken += 1
        label.Text = current
        advancing = false
        return
    end

    local nextIndex = lineIndex + 1
    if nextIndex > #lines then
        advancing = false
        if awaitChoiceAtEnd then
            presentChoices()
            return
        end
        endDialogue()
        return
    end

    showLine(nextIndex)
    advancing = false
end

local function isAdvanceInput(input: InputObject): boolean
    local inputType = input.UserInputType
    if inputType == Enum.UserInputType.MouseButton1 or inputType == Enum.UserInputType.Touch then
        return true
    end

    local key = input.KeyCode
    return key == Enum.KeyCode.Space
        or key == Enum.KeyCode.E
        or key == Enum.KeyCode.ButtonA
        or key == Enum.KeyCode.ButtonX
end

local function bindAdvanceInput()
    if inputConnection then
        inputConnection:Disconnect()
    end

    inputConnection = UserInputService.InputBegan:Connect(
        function(input: InputObject, gameProcessed: boolean)
            if gameProcessed or not active or waitingForChoice then
                return
            end
            if isAdvanceInput(input) then
                advanceDialogue()
            end
        end
    )
end

endDialogue = function()
    if not active then
        return
    end
    active = false
    advancing = false
    waitingForChoice = false
    awaitChoiceAtEnd = false
    lineIndex = 0
    lines = {}
    typeToken += 1
    setChoicesVisible(false)
    setGuiVisible(false)

    task.defer(function()
        unlockGameplay()
        restoreCamera()
        Remotes.get().RamboDialogueEnd:FireServer()
    end)
end

showLine = function(index: number)
    local text = lines[index]
    if not text then
        if awaitChoiceAtEnd then
            presentChoices()
            return
        end
        endDialogue()
        return
    end

    lineIndex = index
    if speakerLabel then
        speakerLabel.Text = RamboDialogue.SPEAKER
    end
    if hintLabel then
        local remaining = #lines - index
        if remaining > 0 then
            hintLabel.Text = "Click / Tap / A  —  continue"
        elseif awaitChoiceAtEnd then
            hintLabel.Text = "Click / Tap / A  —  choose"
        else
            hintLabel.Text = "Click / Tap / A  —  finish"
        end
    end
    typewrite(text)
end

local function playBurp()
    local dog = getRamboModel()
    if not dog then
        return
    end

    local adorn = dog.PrimaryPart or dog:FindFirstChildWhichIsA("BasePart", true)
    if not adorn then
        return
    end

    local existing = adorn:FindFirstChild("RamboBurp")
    local sound: Sound
    if existing and existing:IsA("Sound") then
        sound = existing
    else
        sound = Instance.new("Sound")
        sound.Name = "RamboBurp"
        sound.SoundId = RamboDialogue.BURP_SOUND_ID
        sound.Volume = 1.4
        sound.PlaybackSpeed = 0.95
        sound.RollOffMinDistance = 6
        sound.RollOffMaxDistance = 80
        sound.Parent = adorn
    end
    sound.TimePosition = 0
    sound:Play()
end

local function applyPayload(payload: StartPayload)
    local dialogueLines = payload.lines
    if typeof(dialogueLines) ~= "table" or #dialogueLines == 0 then
        return
    end

    local sanitized: { string } = {}
    for _, line in dialogueLines do
        if typeof(line) == "string" then
            table.insert(sanitized, line)
        end
    end
    if #sanitized == 0 then
        return
    end

    lines = sanitized
    lineIndex = 0
    advancing = false
    waitingForChoice = false
    awaitChoiceAtEnd = payload.awaitChoice == true
    setChoicesVisible(false)

    if payload.showPaper == true then
        showSecretPaper()
    end

    if payload.burp == true then
        playBurp()
    end

    showLine(1)
end

local function beginDialogue(payload: StartPayload)
    if active and payload.keepOpen ~= true then
        return
    end
    if typeof(payload.lines) ~= "table" or #payload.lines == 0 then
        return
    end

    if not active then
        active = true
        ensureGui()
        setGuiVisible(true)
        lockGameplay()
        focusCameraOnRambo()
        bindAdvanceInput()
    end

    applyPayload(payload)
end

function RamboDialogueController.start()
    if started then
        return
    end
    started = true

    -- Do not build the dialogue GUI (or Rambo face mosaic) at startup.
    -- A mosaic failure must not prevent RamboDialogueStart / portal locking from wiring.
    Remotes.get().RamboDialogueStart.OnClientEvent:Connect(function(payload: any)
        if typeof(payload) ~= "table" then
            return
        end
        if typeof(payload.lines) ~= "table" then
            return
        end

        beginDialogue({
            lines = payload.lines,
            burp = payload.burp == true,
            awaitChoice = payload.awaitChoice == true,
            showPaper = payload.showPaper == true,
            keepOpen = payload.keepOpen == true,
        })
    end)

    localPlayer.CharacterAdded:Connect(function()
        if active then
            endDialogue()
        else
            stopFreezeLoop()
            if inputConnection then
                inputConnection:Disconnect()
                inputConnection = nil
            end
        end
    end)
end

return table.freeze(RamboDialogueController)
