--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

local FOCUS_TWEEN = TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
local DEFAULT_FOV = 70
local FOCUS_FOV = 56
local FRAME_PADDING = 1.02
local CAMERA_ELEVATION = 1
local MIN_FOCUS_DISTANCE = 6
local VIGNETTE_DISTANCE_SCALE = 0.62
local TITLE_AIM_BLEND = 0.32
local DEFAULT_JUMP_HEIGHT = 7.2
local MEMORY_TOUR_RIDING_ATTRIBUTE = "MemoryTourRiding"

local started = false
local stopped = false
local focusToken = 0
local savedJumpHeight: number? = nil
local seatLockConnection: RBXScriptConnection? = nil

local MemoryTourCameraController = {}

local function applyTourSeatJumpLock(humanoid: Humanoid)
    humanoid.Jump = false
    humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
    if humanoid.UseJumpPower then
        humanoid.JumpPower = 0
    end
    humanoid.JumpHeight = 0
end

local function isRidingTour(): boolean
    return Players.LocalPlayer:GetAttribute(MEMORY_TOUR_RIDING_ATTRIBUTE) == true
end

local function syncTourSeatJumpLock()
    local character = Players.LocalPlayer.Character
    local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
    if not humanoid then
        return
    end

    if isRidingTour() then
        if savedJumpHeight == nil then
            local jump = humanoid.JumpHeight
            savedJumpHeight = if jump > 0 then jump else DEFAULT_JUMP_HEIGHT
        end
        applyTourSeatJumpLock(humanoid)
    elseif savedJumpHeight ~= nil then
        humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
        humanoid.JumpHeight = savedJumpHeight
        savedJumpHeight = nil
    end
end

local function partWorldHalfExtents(part: BasePart): Vector3
    local halfSize = part.Size / 2
    local right = part.CFrame.RightVector
    local up = part.CFrame.UpVector
    local look = part.CFrame.LookVector
    return Vector3.new(
        math.abs(right.X) * halfSize.X + math.abs(up.X) * halfSize.Y + math.abs(look.X) * halfSize.Z,
        math.abs(right.Y) * halfSize.X + math.abs(up.Y) * halfSize.Y + math.abs(look.Y) * halfSize.Z,
        math.abs(right.Z) * halfSize.X + math.abs(up.Z) * halfSize.Y + math.abs(look.Z) * halfSize.Z
    )
end

local function accumulatePartBounds(
    part: BasePart,
    minimum: Vector3?,
    maximum: Vector3?
): (Vector3, Vector3)
    local halfExtents = partWorldHalfExtents(part)
    local partMinimum = part.Position - halfExtents
    local partMaximum = part.Position + halfExtents
    return if minimum then minimum:Min(partMinimum) else partMinimum,
        if maximum then maximum:Max(partMaximum) else partMaximum
end

local function vignetteContentBounds(target: Model): (CFrame?, Vector3?)
    local minimum: Vector3? = nil
    local maximum: Vector3? = nil

    for _, descendant in target:GetDescendants() do
        if descendant:IsA("BasePart") and descendant.Name ~= "DioramaPad" then
            minimum, maximum = accumulatePartBounds(descendant, minimum, maximum)
        end
    end

    if minimum and maximum then
        return CFrame.new((minimum + maximum) / 2), maximum - minimum
    end
    return nil, nil
end

-- Frame only the photo plates on Chud walls — not the thick WallBoard back.
local function chudPhotoBounds(target: Model): (CFrame?, Vector3?)
    local minimum: Vector3? = nil
    local maximum: Vector3? = nil

    for _, descendant in target:GetDescendants() do
        if descendant:IsA("BasePart") and descendant:GetAttribute("PhotoSlot") ~= nil then
            minimum, maximum = accumulatePartBounds(descendant, minimum, maximum)
        end
    end

    if minimum and maximum then
        return CFrame.new((minimum + maximum) / 2), maximum - minimum
    end
    return nil, nil
end

local function targetBounds(target: Instance): (CFrame?, Vector3?)
    if target:IsA("Model") then
        if target:GetAttribute("ChudWall") == true then
            local photoCFrame, photoSize = chudPhotoBounds(target)
            if photoCFrame and photoSize then
                return photoCFrame, photoSize
            end
        end
        if target:GetAttribute("MemoryVignette") == true then
            local contentCFrame, contentSize = vignetteContentBounds(target)
            if contentCFrame and contentSize then
                return contentCFrame, contentSize
            end
        end
        return target:GetBoundingBox()
    end
    if target:IsA("BasePart") then
        return target.CFrame, target.Size
    end
    return nil, nil
end

local function faceDirection(part: BasePart, face: Enum.NormalId): Vector3
    if face == Enum.NormalId.Front then
        return part.CFrame.LookVector
    elseif face == Enum.NormalId.Back then
        return -part.CFrame.LookVector
    elseif face == Enum.NormalId.Right then
        return part.CFrame.RightVector
    elseif face == Enum.NormalId.Left then
        return -part.CFrame.RightVector
    elseif face == Enum.NormalId.Top then
        return part.CFrame.UpVector
    end
    return -part.CFrame.UpVector
end

local function findDisplayFront(target: Instance): Vector3?
    -- Photo frames provide the most exact front direction in the gallery.
    for _, descendant in target:GetDescendants() do
        local parent = descendant.Parent
        if
            descendant:IsA("SurfaceGui")
            and descendant.Name == "PhotoSurface"
            and parent
            and parent:IsA("BasePart")
        then
            return faceDirection(parent, descendant.Face)
        end
    end

    -- Game vignettes all have a MemorySign; use its front face instead of
    -- guessing from the cart's position.
    for _, descendant in target:GetDescendants() do
        local parent = descendant.Parent
        if
            descendant:IsA("SurfaceGui")
            and descendant.Face == Enum.NormalId.Front
            and parent
            and parent:IsA("BasePart")
            and parent.Name == "MemorySign"
        then
            return faceDirection(parent, descendant.Face)
        end
    end
    return nil
end

local function findMemorySign(target: Instance): BasePart?
    local sign = target:FindFirstChild("MemorySign", true)
    return if sign and sign:IsA("BasePart") then sign else nil
end

local function restorePlayerCamera()
    local camera = Workspace.CurrentCamera
    if not camera then
        return
    end
    camera.CameraType = Enum.CameraType.Custom
    camera.FieldOfView = DEFAULT_FOV
    local character = Players.LocalPlayer.Character
    local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
    if humanoid then
        camera.CameraSubject = humanoid
    end
end

local function framingDistance(
    camera: Camera,
    bounds: CFrame,
    size: Vector3,
    viewDirection: Vector3
): number
    local viewport = camera.ViewportSize
    local aspectRatio = math.max(viewport.X, 1) / math.max(viewport.Y, 1)
    local verticalTangent = math.tan(math.rad(FOCUS_FOV / 2))
    local horizontalTangent = verticalTangent * aspectRatio
    local cameraRight = viewDirection:Cross(Vector3.yAxis).Unit
    local cameraUp = cameraRight:Cross(viewDirection).Unit
    local halfSize = size / 2
    local requiredDistance = MIN_FOCUS_DISTANCE

    -- Fit all eight corners of the target bounds. Accounting for each corner's
    -- depth keeps the title board and the front edge of a vignette on screen,
    -- even on narrow mobile viewports.
    for _, xSign in { -1, 1 } do
        for _, ySign in { -1, 1 } do
            for _, zSign in { -1, 1 } do
                local offset = bounds.RightVector * halfSize.X * xSign
                    + bounds.UpVector * halfSize.Y * ySign
                    + bounds.LookVector * halfSize.Z * zSign
                local horizontalNeed = math.abs(offset:Dot(cameraRight))
                    * FRAME_PADDING
                    / horizontalTangent
                local verticalNeed = math.abs(offset:Dot(cameraUp))
                    * FRAME_PADDING
                    / verticalTangent
                local cornerDistance = math.max(horizontalNeed, verticalNeed)
                    - offset:Dot(viewDirection)
                requiredDistance = math.max(requiredDistance, cornerDistance)
            end
        end
    end

    return requiredDistance
end

local function focusOn(target: Instance, duration: number)
    if stopped or not target.Parent then
        return
    end
    local bounds, size = targetBounds(target)
    local camera = Workspace.CurrentCamera
    if not bounds or not size or not camera then
        return
    end

    focusToken += 1
    local token = focusToken
    local displayFront = findDisplayFront(target) or bounds.LookVector
    displayFront = displayFront.Unit
    local viewDirection = (-displayFront - Vector3.yAxis * CAMERA_ELEVATION).Unit
    local cameraDistance = framingDistance(camera, bounds, size, viewDirection)
    local targetPosition = bounds.Position
    if target:IsA("Model") and target:GetAttribute("MemoryVignette") == true then
        local title = findMemorySign(target)
        if title then
            cameraDistance *= VIGNETTE_DISTANCE_SCALE
            targetPosition = targetPosition:Lerp(title.Position, TITLE_AIM_BLEND)
        end
    end
    local cameraPosition = targetPosition - viewDirection * cameraDistance

    camera.CameraType = Enum.CameraType.Scriptable
    local tween = TweenService:Create(camera, FOCUS_TWEEN, {
        CFrame = CFrame.lookAt(cameraPosition, targetPosition),
        FieldOfView = FOCUS_FOV,
    })
    tween:Play()

    task.delay(math.max(1, duration), function()
        if token == focusToken and not stopped then
            restorePlayerCamera()
        end
    end)
end

function MemoryTourCameraController.start()
    if started then
        return
    end
    started = true
    Remotes.get().MemoryTourCameraFocus.OnClientEvent:Connect(function(target: any, duration: any)
        if typeof(target) == "Instance" and typeof(duration) == "number" then
            focusOn(target, math.clamp(duration, 1, 5))
        end
    end)

    Players.LocalPlayer
        :GetAttributeChangedSignal(MEMORY_TOUR_RIDING_ATTRIBUTE)
        :Connect(syncTourSeatJumpLock)
    Players.LocalPlayer.CharacterAdded:Connect(function()
        task.defer(syncTourSeatJumpLock)
    end)
    seatLockConnection = RunService.Heartbeat:Connect(function()
        if isRidingTour() then
            syncTourSeatJumpLock()
        end
    end)
    syncTourSeatJumpLock()
end

function MemoryTourCameraController.stop()
    stopped = true
    focusToken += 1
    if seatLockConnection then
        seatLockConnection:Disconnect()
        seatLockConnection = nil
    end
    restorePlayerCamera()
end

function MemoryTourCameraController.resume()
    stopped = false
end

return table.freeze(MemoryTourCameraController)
