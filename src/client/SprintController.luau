--!strict

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")

local ACTION_NAME = "BirthdaySprint"
local SPRINT_SPEED = 60

local localPlayer = Players.LocalPlayer
local started = false
local sprinting = false
local normalWalkSpeed = 16

local SprintController = {}

local function getHumanoid(): Humanoid?
    local character = localPlayer.Character
    return if character then character:FindFirstChildOfClass("Humanoid") else nil
end

local function setSprinting(enabled: boolean)
    if sprinting == enabled then
        return
    end
    sprinting = enabled

    local humanoid = getHumanoid()
    if not humanoid then
        return
    end

    if enabled then
        normalWalkSpeed = humanoid.WalkSpeed
        humanoid.WalkSpeed = SPRINT_SPEED
    else
        humanoid.WalkSpeed = normalWalkSpeed
    end
end

local function handleSprint(
    _actionName: string,
    inputState: Enum.UserInputState,
    _inputObject: InputObject
): Enum.ContextActionResult
    if inputState == Enum.UserInputState.Begin then
        setSprinting(true)
    elseif inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel then
        setSprinting(false)
    end

    return Enum.ContextActionResult.Sink
end

function SprintController.start()
    if started then
        return
    end
    started = true

    ContextActionService:BindAction(
        ACTION_NAME,
        handleSprint,
        true,
        Enum.KeyCode.LeftShift,
        Enum.KeyCode.RightShift,
        Enum.KeyCode.ButtonL3
    )
    ContextActionService:SetTitle(ACTION_NAME, "Sprint")
    ContextActionService:SetPosition(ACTION_NAME, UDim2.fromScale(0.82, 0.72))

    localPlayer.CharacterAdded:Connect(function(character)
        sprinting = false
        local humanoid = character:WaitForChild("Humanoid") :: Humanoid
        normalWalkSpeed = humanoid.WalkSpeed
    end)
end

return table.freeze(SprintController)
