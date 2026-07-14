--!strict

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local TOGGLE_ACTION = "ToggleBirthdayFlight"
local ASCEND_ACTION = "BirthdayFlightAscend"
local DESCEND_ACTION = "BirthdayFlightDescend"
local ATTACHMENT_NAME = "BirthdayFlightAttachment"
local VELOCITY_NAME = "BirthdayFlightVelocity"
local ORIENTATION_NAME = "BirthdayFlightOrientation"

local HORIZONTAL_SPEED = 70
local VERTICAL_SPEED = 55

local localPlayer = Players.LocalPlayer
local flying = false
local ascending = false
local descending = false
local started = false
local renderConnection: RBXScriptConnection? = nil
local flyButton: TextButton? = nil

local FlightController = {}

local function updateFlyButton()
    if not flyButton then
        return
    end

    flyButton.Text = if flying then "Stop Flying" else "Fly"
    flyButton.BackgroundColor3 = if flying
        then Color3.fromRGB(235, 91, 91)
        else Color3.fromRGB(82, 180, 255)
end

local function getCharacterParts(): (Model?, Humanoid?, BasePart?)
    local character = localPlayer.Character
    if not character then
        return nil, nil, nil
    end

    local humanoid = character:FindFirstChildOfClass("Humanoid")
    local root = character:FindFirstChild("HumanoidRootPart")
    if not humanoid or not root or not root:IsA("BasePart") then
        return character, humanoid, nil
    end

    return character, humanoid, root
end

local function removeFlightObjects(root: BasePart)
    for _, name in { ATTACHMENT_NAME, VELOCITY_NAME, ORIENTATION_NAME } do
        local object = root:FindFirstChild(name)
        if object then
            object:Destroy()
        end
    end
end

local function stopFlying()
    flying = false
    ascending = false
    descending = false

    if renderConnection then
        renderConnection:Disconnect()
        renderConnection = nil
    end

    local _, humanoid, root = getCharacterParts()
    if root then
        removeFlightObjects(root)
    end
    if humanoid then
        humanoid.AutoRotate = true
        humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
    end

    updateFlyButton()
end

local function startFlying()
    local _, humanoid, root = getCharacterParts()
    if not humanoid or not root or humanoid.Health <= 0 then
        return
    end

    stopFlying()
    flying = true
    updateFlyButton()

    local attachment = Instance.new("Attachment")
    attachment.Name = ATTACHMENT_NAME
    attachment.Parent = root

    local velocity = Instance.new("LinearVelocity")
    velocity.Name = VELOCITY_NAME
    velocity.Attachment0 = attachment
    velocity.RelativeTo = Enum.ActuatorRelativeTo.World
    velocity.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
    velocity.MaxForce = math.huge
    velocity.Parent = root

    local orientation = Instance.new("AlignOrientation")
    orientation.Name = ORIENTATION_NAME
    orientation.Attachment0 = attachment
    orientation.Mode = Enum.OrientationAlignmentMode.OneAttachment
    orientation.MaxTorque = math.huge
    orientation.Responsiveness = 25
    orientation.Parent = root

    humanoid.AutoRotate = false
    humanoid:ChangeState(Enum.HumanoidStateType.Physics)

    renderConnection = RunService.RenderStepped:Connect(function()
        if humanoid.Health <= 0 or not root.Parent then
            stopFlying()
            return
        end

        local verticalDirection = (if ascending then 1 else 0) - (if descending then 1 else 0)
        velocity.VectorVelocity = humanoid.MoveDirection * HORIZONTAL_SPEED
            + Vector3.new(0, verticalDirection * VERTICAL_SPEED, 0)

        local camera = Workspace.CurrentCamera
        if camera then
            local look = camera.CFrame.LookVector
            local flatLook = Vector3.new(look.X, 0, look.Z)
            if flatLook.Magnitude > 0.01 then
                orientation.CFrame = CFrame.lookAt(Vector3.zero, flatLook.Unit)
            end
        end
    end)
end

local function createFlyButton()
    local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui
    local previous = playerGui:FindFirstChild("FlightGui")
    if previous then
        previous:Destroy()
    end

    local screenGui = Instance.new("ScreenGui")
    screenGui.Name = "FlightGui"
    screenGui.ResetOnSpawn = false
    screenGui.IgnoreGuiInset = true
    screenGui.DisplayOrder = 20
    screenGui.Parent = playerGui

    local button = Instance.new("TextButton")
    button.Name = "FlyButton"
    button.AnchorPoint = Vector2.new(1, 0)
    button.Position = UDim2.new(1, -24, 0, 72)
    button.Size = UDim2.fromOffset(132, 52)
    button.BackgroundColor3 = Color3.fromRGB(82, 180, 255)
    button.BorderSizePixel = 0
    button.Font = Enum.Font.GothamBold
    button.Text = "Fly"
    button.TextColor3 = Color3.new(1, 1, 1)
    button.TextSize = 20
    button.AutoButtonColor = true
    button.Parent = screenGui

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 14)
    corner.Parent = button

    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.new(1, 1, 1)
    stroke.Transparency = 0.35
    stroke.Thickness = 2
    stroke.Parent = button

    flyButton = button
    button.Activated:Connect(function()
        if flying then
            stopFlying()
        else
            startFlying()
        end
    end)
    updateFlyButton()
end

local function toggleFlight(
    _actionName: string,
    inputState: Enum.UserInputState,
    _inputObject: InputObject
): Enum.ContextActionResult
    if inputState ~= Enum.UserInputState.Begin then
        return Enum.ContextActionResult.Sink
    end

    if flying then
        stopFlying()
    else
        startFlying()
    end
    return Enum.ContextActionResult.Sink
end

local function setAscend(
    _actionName: string,
    inputState: Enum.UserInputState,
    _inputObject: InputObject
): Enum.ContextActionResult
    if not flying then
        return Enum.ContextActionResult.Pass
    end

    ascending = inputState == Enum.UserInputState.Begin or inputState == Enum.UserInputState.Change
    return Enum.ContextActionResult.Sink
end

local function setDescend(
    _actionName: string,
    inputState: Enum.UserInputState,
    _inputObject: InputObject
): Enum.ContextActionResult
    if not flying then
        return Enum.ContextActionResult.Pass
    end

    descending = inputState == Enum.UserInputState.Begin or inputState == Enum.UserInputState.Change
    return Enum.ContextActionResult.Sink
end

function FlightController.forceStop()
    if flying then
        stopFlying()
    end
end

function FlightController.start()
    if started then
        return
    end
    started = true

    createFlyButton()

    ContextActionService:BindAction(
        TOGGLE_ACTION,
        toggleFlight,
        false,
        Enum.KeyCode.F,
        Enum.KeyCode.ButtonY
    )
    ContextActionService:BindAction(
        ASCEND_ACTION,
        setAscend,
        true,
        Enum.KeyCode.Space,
        Enum.KeyCode.ButtonA
    )
    ContextActionService:BindAction(
        DESCEND_ACTION,
        setDescend,
        true,
        Enum.KeyCode.LeftControl,
        Enum.KeyCode.Q,
        Enum.KeyCode.ButtonB
    )

    ContextActionService:SetTitle(ASCEND_ACTION, "Up")
    ContextActionService:SetTitle(DESCEND_ACTION, "Down")
    ContextActionService:SetPosition(ASCEND_ACTION, UDim2.fromScale(0.9, 0.58))
    ContextActionService:SetPosition(DESCEND_ACTION, UDim2.fromScale(0.75, 0.58))

    localPlayer.CharacterAdded:Connect(function()
        stopFlying()
    end)
end

return table.freeze(FlightController)
