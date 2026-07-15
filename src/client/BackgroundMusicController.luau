--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local SOUND_NAME = "BackgroundMusic"

local BackgroundMusicController = {}
local started = false

function BackgroundMusicController.start()
    if started then
        return
    end
    started = true

    local existing = SoundService:FindFirstChild(SOUND_NAME)
    local sound: Sound
    if existing and existing:IsA("Sound") then
        sound = existing
    else
        if existing then
            existing:Destroy()
        end
        sound = Instance.new("Sound")
        sound.Name = SOUND_NAME
        sound.Parent = SoundService
    end

    sound.SoundId = string.format("rbxassetid://%d", Config.BACKGROUND_MUSIC_ASSET_ID)
    sound.Volume = Config.BACKGROUND_MUSIC_VOLUME
    sound.Looped = true

    if not sound.IsPlaying then
        sound:Play()
    end
end

return table.freeze(BackgroundMusicController)
