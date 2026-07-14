--!strict

local Lighting = game:GetService("Lighting")

local NIGHT_CLOCK_TIME = 0

local NightLightingService = {}
local initialized = false

local function enforceNight()
    if Lighting.ClockTime ~= NIGHT_CLOCK_TIME then
        Lighting.ClockTime = NIGHT_CLOCK_TIME
    end
end

function NightLightingService.initialize()
    if initialized then
        return
    end
    initialized = true

    enforceNight()
    Lighting:GetPropertyChangedSignal("ClockTime"):Connect(enforceNight)
end

return table.freeze(NightLightingService)
