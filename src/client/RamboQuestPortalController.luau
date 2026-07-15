--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GigiDialogue = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GigiDialogue"))

local localPlayer = Players.LocalPlayer
local started = false

local RamboQuestPortalController = {}

local function setVisible(portal: Model, visible: boolean)
    for _, descendant in portal:GetDescendants() do
        if descendant:IsA("BasePart") then
            descendant.LocalTransparencyModifier = if visible then 0 else 1
        elseif descendant:IsA("SurfaceGui") then
            descendant.Enabled = visible
        elseif descendant:IsA("ProximityPrompt") then
            descendant:SetAttribute("LocallyQuestUnlocked", visible)
            -- Server keeps the prompt disabled by default; enable only after Gigi quest.
            descendant.Enabled = visible
            descendant.MaxActivationDistance = if visible then 12 else 0
        end
    end
end

function RamboQuestPortalController.start()
    if started then
        return
    end
    started = true

    task.spawn(function()
        local world = Workspace:WaitForChild("World")
        local transit = world:WaitForChild("MemoryLaneTransit")
        local portal = transit:WaitForChild("RamboQuestPortal")
        if not portal:IsA("Model") then
            warn("MemoryLaneTransit.RamboQuestPortal must be a Model")
            return
        end

        local function refresh()
            setVisible(
                portal,
                localPlayer:GetAttribute(GigiDialogue.QUEST_COMPLETE_ATTRIBUTE) == true
            )
        end

        refresh()
        localPlayer
            :GetAttributeChangedSignal(GigiDialogue.QUEST_COMPLETE_ATTRIBUTE)
            :Connect(refresh)
        portal.DescendantAdded:Connect(function()
            task.defer(refresh)
        end)
    end)
end

return table.freeze(RamboQuestPortalController)
