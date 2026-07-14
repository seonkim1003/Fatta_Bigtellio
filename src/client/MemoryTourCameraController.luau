--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

local FOCUS_TWEEN = TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
local DEFAULT_FOV = 70
local FOCUS_FOV = 46

local started = false
local stopped = false
local focusToken = 0

local MemoryTourCameraController = {}

local function targetBounds(target: Instance): (CFrame?, Vector3?)
    if target:IsA("Model") then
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

    local largestAxis = math.max(size.X, size.Y, size.Z)
    local cameraDistance = math.clamp(largestAxis * 0.55, 16, 55)
    local cameraHeight = math.clamp(size.Y * 0.15, 5, 14)
    local cameraPosition = bounds.Position
        + displayFront * cameraDistance
        + Vector3.new(0, cameraHeight, 0)
    local targetPosition = bounds.Position + Vector3.new(0, math.min(size.Y * 0.08, 5), 0)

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
end

function MemoryTourCameraController.stop()
    stopped = true
    focusToken += 1
    restorePlayerCamera()
end

function MemoryTourCameraController.resume()
    stopped = false
end

return table.freeze(MemoryTourCameraController)
