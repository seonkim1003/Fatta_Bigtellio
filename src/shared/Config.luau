--!strict

-- Shared constants only. Secrets and authoritative rules live on the server.
return table.freeze({
    GAME_NAME = "Fattie Bigetellio",
    DEVELOPMENT_VERSION = "0.1.0",
    -- "Uplifting Valentine's Day (Alt 2)" by APMOfficial: soft romantic strings.
    BACKGROUND_MUSIC_ASSET_ID = 1836010004,
    BACKGROUND_MUSIC_VOLUME = 0.18,
    PEACHES_FOLLOWER_ASSET_ID = 11701134883,
    -- Temporary playtest wallets; set both to 0 before shipping.
    TEST_STARTING_BUTTERS = 500,
    TEST_STARTING_BURGERS = 100,
})
