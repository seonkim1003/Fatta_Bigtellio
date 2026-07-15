--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))
local GigiDialogue = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GigiDialogue"))
local DialoguePortrait = require(script.Parent.DialoguePortrait)
local FlightController = require(script.Parent.FlightController)

local CAMERA_TWEEN_INFO = TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local FOV_TWEEN_INFO = TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local TYPEWRITER_SECONDS_PER_CHAR = 0.028
local CUTSCENE_FOV = 38
local FATAL_FOV = 32
local DEFAULT_FOV = 70
local DEFAULT_WALK_SPEED = 16
local DEFAULT_JUMP_HEIGHT = 7.2

type StartPayload = {
    lines: { string },
    keepOpen: boolean?,
    holdForCinematic: boolean?,
}

local localPlayer = Players.LocalPlayer
local started = false
local active = false
local cinematicActive = false
local holdForCinematic = false
local advancing = false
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
local cinematicFollowConnection: RBXScriptConnection? = nil

local gui: ScreenGui? = nil
local speakerLabel: TextLabel? = nil
local bodyLabel: TextLabel? = nil
local hintLabel: TextLabel? = nil

local GigiDialogueController = {}

local function getGigiModel(): Model?
    local world = Workspace:FindFirstChild("World")
    if not world then
        return nil
    end
    local display = world:FindFirstChild("GigiDisplay")
    if not display then
        return nil
    end
    local dog = display:FindFirstChild("Gigi")
    if dog and dog:IsA("Model") then
        return dog
    end
    return nil
end

local function getFattielloModel(): Model?
    local folder = Workspace:FindFirstChild("PeachesFollowers")
    if not folder then
        return nil
    end

    local expected = "GiantPeachesFollower_" .. localPlayer.Name
    local exact = folder:FindFirstChild(expected)
    if exact and exact:IsA("Model") then
        return exact
    end

    for _, child in folder:GetChildren() do
        if child:IsA("Model") and string.find(child.Name, localPlayer.Name, 1, true) then
            return child
        end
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

local function stopFreezeLoop()
    if freezeConnection then
        freezeConnection:Disconnect()
        freezeConnection = nil
    end
end

local function startFreezeLoop()
    stopFreezeLoop()
    freezeConnection = RunService.RenderStepped:Connect(function()
        local character = localPlayer.Character
        local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
        if root and root:IsA("BasePart") then
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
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
end

local function focusCameraOnModel(model: Model, fov: number, distanceScale: number)
    local camera = Workspace.CurrentCamera
    if not camera then
        return
    end

    cancelTweens()
    if savedFov == nil then
        local currentFov = camera.FieldOfView
        savedFov = if currentFov > CUTSCENE_FOV + 1 then currentFov else DEFAULT_FOV
    end
    camera.CameraType = Enum.CameraType.Scriptable

    local boundsCF, boundsSize = model:GetBoundingBox()
    local focus = boundsCF.Position + Vector3.new(0, boundsSize.Y * 0.18, 0)
    local distance =
        math.clamp(math.max(boundsSize.X, boundsSize.Y, boundsSize.Z) * distanceScale, 10, 80)
    local cameraPos = focus
        + boundsCF.LookVector * distance
        + Vector3.new(0, boundsSize.Y * 0.15, 0)
    local goalCFrame = CFrame.lookAt(cameraPos, focus)

    local cTween = TweenService:Create(camera, CAMERA_TWEEN_INFO, { CFrame = goalCFrame })
    local fTween = TweenService:Create(camera, FOV_TWEEN_INFO, { FieldOfView = fov })
    cameraTween = cTween
    fovTween = fTween
    cTween:Play()
    fTween:Play()
end

local function focusCameraOnGigi()
    local dog = getGigiModel()
    if dog then
        focusCameraOnModel(dog, CUTSCENE_FOV, 1.15)
    end
end

local function stopCinematicFollow()
    if cinematicFollowConnection then
        cinematicFollowConnection:Disconnect()
        cinematicFollowConnection = nil
    end
end

local function focusCameraOnFattielloGrowing()
    local model = getFattielloModel()
    local camera = Workspace.CurrentCamera
    if not model or not camera then
        return
    end

    cancelTweens()
    stopCinematicFollow()
    if savedFov == nil then
        savedFov = camera.FieldOfView
    end
    camera.CameraType = Enum.CameraType.Scriptable
    camera.FieldOfView = FATAL_FOV

    cinematicFollowConnection = RunService.RenderStepped:Connect(function()
        local live = getFattielloModel()
        if not live or not live.Parent then
            return
        end
        local boundsCF, boundsSize = live:GetBoundingBox()
        local focus = boundsCF.Position + Vector3.new(0, boundsSize.Y * 0.1, 0)
        local distance =
            math.clamp(math.max(boundsSize.X, boundsSize.Y, boundsSize.Z) * 1.35, 12, 110)
        local cameraPos = focus + Vector3.new(distance * 0.55, boundsSize.Y * 0.35, distance * 0.75)
        camera.CFrame = CFrame.lookAt(cameraPos, focus)
    end)
end

local function restoreCamera()
    cancelTweens()
    stopCinematicFollow()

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

local function ensureGui()
    if gui and gui.Parent then
        return
    end

    local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui
    local previous = playerGui:FindFirstChild("GigiDialogueGui")
    if previous then
        previous:Destroy()
    end

    local screenGui = Instance.new("ScreenGui")
    screenGui.Name = "GigiDialogueGui"
    screenGui.ResetOnSpawn = false
    screenGui.IgnoreGuiInset = true
    screenGui.DisplayOrder = 80
    screenGui.Enabled = false
    screenGui.Parent = playerGui

    local panel = Instance.new("Frame")
    panel.Name = "Panel"
    panel.AnchorPoint = Vector2.new(0.5, 1)
    panel.Position = UDim2.new(0.5, 0, 1, -28)
    panel.Size = UDim2.new(0.72, 0, 0, 148)
    panel.BackgroundColor3 = Color3.fromRGB(28, 18, 36)
    panel.BackgroundTransparency = 0.12
    panel.BorderSizePixel = 0
    panel.ClipsDescendants = false
    panel.Parent = screenGui

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 14)
    corner.Parent = panel

    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(255, 170, 210)
    stroke.Thickness = 2
    stroke.Transparency = 0.25
    stroke.Parent = panel

    local textLeft = DialoguePortrait.contentLeftOffset()
    DialoguePortrait.mountGigi(panel, Color3.fromRGB(255, 170, 210), "TopLeft")

    local speaker = Instance.new("TextLabel")
    speaker.Name = "Speaker"
    speaker.BackgroundTransparency = 1
    speaker.Position = UDim2.fromOffset(textLeft, 14)
    speaker.Size = UDim2.new(1, -(textLeft + 22), 0, 26)
    speaker.Font = Enum.Font.GothamBold
    speaker.Text = GigiDialogue.SPEAKER
    speaker.TextColor3 = Color3.fromRGB(255, 190, 220)
    speaker.TextSize = 22
    speaker.TextXAlignment = Enum.TextXAlignment.Left
    speaker.Parent = panel
    speakerLabel = speaker

    local body = Instance.new("TextLabel")
    body.Name = "Body"
    body.BackgroundTransparency = 1
    body.Position = UDim2.fromOffset(textLeft, 46)
    body.Size = UDim2.new(1, -(textLeft + 22), 0, 64)
    body.Font = Enum.Font.GothamMedium
    body.Text = ""
    body.TextColor3 = Color3.fromRGB(255, 246, 250)
    body.TextSize = 20
    body.TextWrapped = true
    body.TextXAlignment = Enum.TextXAlignment.Left
    body.TextYAlignment = Enum.TextYAlignment.Top
    body.Parent = panel
    bodyLabel = body

    local hint = Instance.new("TextLabel")
    hint.Name = "Hint"
    hint.BackgroundTransparency = 1
    hint.Position = UDim2.new(0, textLeft, 1, -34)
    hint.Size = UDim2.new(1, -(textLeft + 22), 0, 22)
    hint.Font = Enum.Font.Gotham
    hint.Text = ""
    hint.TextColor3 = Color3.fromRGB(220, 200, 210)
    hint.TextSize = 14
    hint.TextXAlignment = Enum.TextXAlignment.Right
    hint.Parent = panel
    hintLabel = hint

    gui = screenGui
end

local function setGuiVisible(visible: boolean)
    if gui then
        gui.Enabled = visible
    end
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

local function advanceDialogue()
    if not active or advancing or cinematicActive then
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
            if gameProcessed or not active or cinematicActive then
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
    lineIndex = 0
    lines = {}
    typeToken += 1
    setGuiVisible(false)

    local pendingCinematic = holdForCinematic or cinematicActive
    holdForCinematic = false

    task.defer(function()
        -- Keep the player locked while the fat-death cinematic is about to start.
        if not pendingCinematic and not cinematicActive then
            unlockGameplay()
            restoreCamera()
        end
        Remotes.get().GigiDialogueEnd:FireServer()
    end)
end

showLine = function(index: number)
    local text = lines[index]
    if not text then
        endDialogue()
        return
    end

    lineIndex = index
    if speakerLabel then
        speakerLabel.Text = GigiDialogue.SPEAKER
    end
    if hintLabel then
        local remaining = #lines - index
        if remaining > 0 then
            hintLabel.Text = "Click / Tap / A  —  continue"
        else
            hintLabel.Text = "Click / Tap / A  —  finish"
        end
    end
    typewrite(text)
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
    if payload.holdForCinematic == true then
        holdForCinematic = true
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
        focusCameraOnGigi()
        bindAdvanceInput()
    end

    applyPayload(payload)
end

local function beginFatCinematic()
    cinematicActive = true
    setGuiVisible(false)
    lockGameplay()
    focusCameraOnFattielloGrowing()
end

local function endFatCinematic()
    cinematicActive = false
    unlockGameplay()
    restoreCamera()
end

function GigiDialogueController.start()
    if started then
        return
    end
    started = true

    local remotes = Remotes.get()

    remotes.GigiDialogueStart.OnClientEvent:Connect(function(payload: any)
        if typeof(payload) ~= "table" or typeof(payload.lines) ~= "table" then
            return
        end
        beginDialogue({
            lines = payload.lines,
            keepOpen = payload.keepOpen == true,
            holdForCinematic = payload.holdForCinematic == true,
        })
    end)

    remotes.GigiFatCinematic.OnClientEvent:Connect(function(phase: any)
        if phase == "start" then
            beginFatCinematic()
        elseif phase == "end" then
            endFatCinematic()
        end
    end)

    localPlayer.CharacterAdded:Connect(function()
        if active then
            endDialogue()
        end
        if cinematicActive then
            endFatCinematic()
        end
    end)
end

return table.freeze(GigiDialogueController)
