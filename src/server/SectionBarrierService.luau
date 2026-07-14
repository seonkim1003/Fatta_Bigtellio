--!strict

-- Section progression still uses this service, but physical quadrant boundaries are
-- intentionally disabled for now. Keeping the public API avoids coupling dialogue
-- and progression code to the temporary open-world layout.

local BARRIER_FOLDER_NAME = "SectionBarriers"
local BARRIER_LAYOUT_VERSION = 4
local NEXT_SECTION_UNLOCKED_ATTRIBUTE = "NextSectionUnlocked"
local PREVIOUS_SECTION_SEALED_ATTRIBUTE = "PreviousSectionSealed"

local SectionBarrierService = {}
local initialized = false

local function ensureEmptyBarrierFolder(world: Instance)
    local existing = world:FindFirstChild(BARRIER_FOLDER_NAME)
    if
        existing
        and existing:IsA("Folder")
        and existing:GetAttribute("LayoutVersion") == BARRIER_LAYOUT_VERSION
    then
        existing:ClearAllChildren()
        return
    end

    if existing then
        existing:Destroy()
    end

    local folder = Instance.new("Folder")
    folder.Name = BARRIER_FOLDER_NAME
    folder:SetAttribute("LayoutVersion", BARRIER_LAYOUT_VERSION)
    folder:SetAttribute("BoundariesEnabled", false)
    folder.Parent = world
end

function SectionBarrierService.initialize()
    if initialized then
        return
    end
    initialized = true

    if workspace:GetAttribute(NEXT_SECTION_UNLOCKED_ATTRIBUTE) == nil then
        workspace:SetAttribute(NEXT_SECTION_UNLOCKED_ATTRIBUTE, false)
    end
    if workspace:GetAttribute(PREVIOUS_SECTION_SEALED_ATTRIBUTE) == nil then
        workspace:SetAttribute(PREVIOUS_SECTION_SEALED_ATTRIBUTE, false)
    end

    local world = workspace:WaitForChild("World")
    ensureEmptyBarrierFolder(world)
end

function SectionBarrierService.setNextSectionUnlocked(unlocked: boolean)
    if unlocked then
        workspace:SetAttribute(PREVIOUS_SECTION_SEALED_ATTRIBUTE, false)
    end
    workspace:SetAttribute(NEXT_SECTION_UNLOCKED_ATTRIBUTE, unlocked)
end

function SectionBarrierService.sealPreviousSection()
    workspace:SetAttribute(PREVIOUS_SECTION_SEALED_ATTRIBUTE, true)
end

return table.freeze(SectionBarrierService)
