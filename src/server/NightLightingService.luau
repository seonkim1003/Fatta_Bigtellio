--!strict

local Lighting = game:GetService("Lighting")

local NIGHT_CLOCK_TIME = 0
local COLOR_GRADE_NAME = "NightColorGrade"
local BLOOM_NAME = "NightBloom"
local ATMOSPHERE_NAME = "NightAtmosphere"

local NightLightingService = {}
local initialized = false

local function enforceNight()
    if Lighting.ClockTime ~= NIGHT_CLOCK_TIME then
        Lighting.ClockTime = NIGHT_CLOCK_TIME
    end
end

local function configureNightLook()
    Lighting.Brightness = 1.35
    Lighting.ExposureCompensation = -0.05
    Lighting.Ambient = Color3.fromRGB(108, 112, 132)
    Lighting.OutdoorAmbient = Color3.fromRGB(88, 98, 126)
    Lighting.GlobalShadows = true
    Lighting.ShadowSoftness = 0.7
    Lighting.EnvironmentDiffuseScale = 0.25
    Lighting.EnvironmentSpecularScale = 0.35

    local colorGrade = Lighting:FindFirstChild(COLOR_GRADE_NAME)
    if not colorGrade or not colorGrade:IsA("ColorCorrectionEffect") then
        if colorGrade then
            colorGrade:Destroy()
        end
        colorGrade = Instance.new("ColorCorrectionEffect")
        colorGrade.Name = COLOR_GRADE_NAME
        colorGrade.Parent = Lighting
    end
    colorGrade.Brightness = 0.015
    colorGrade.Contrast = 0.06
    colorGrade.Saturation = -0.03
    colorGrade.TintColor = Color3.fromRGB(232, 236, 255)

    local bloom = Lighting:FindFirstChild(BLOOM_NAME)
    if not bloom or not bloom:IsA("BloomEffect") then
        if bloom then
            bloom:Destroy()
        end
        bloom = Instance.new("BloomEffect")
        bloom.Name = BLOOM_NAME
        bloom.Parent = Lighting
    end
    bloom.Intensity = 0.12
    bloom.Size = 20
    bloom.Threshold = 1.8

    local atmosphere = Lighting:FindFirstChild(ATMOSPHERE_NAME)
    if not atmosphere or not atmosphere:IsA("Atmosphere") then
        if atmosphere then
            atmosphere:Destroy()
        end
        atmosphere = Instance.new("Atmosphere")
        atmosphere.Name = ATMOSPHERE_NAME
        atmosphere.Parent = Lighting
    end
    atmosphere.Color = Color3.fromRGB(172, 180, 214)
    atmosphere.Decay = Color3.fromRGB(76, 82, 112)
    atmosphere.Density = 0.16
    atmosphere.Glare = 0.02
    atmosphere.Haze = 0.55
    atmosphere.Offset = 0.05
end

function NightLightingService.initialize()
    if initialized then
        return
    end
    initialized = true

    enforceNight()
    configureNightLook()
    Lighting:GetPropertyChangedSignal("ClockTime"):Connect(enforceNight)
end

return table.freeze(NightLightingService)
