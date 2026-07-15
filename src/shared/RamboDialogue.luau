--!strict

-- Shared dialogue / mission data for Rambo's proximity cutscene.

return table.freeze({
    SPEAKER = "Rambo",
    PROMPT_ACTION = "Talk",
    PROMPT_OBJECT = "Rambo",
    MAX_DISTANCE = 14,
    MISSION_GOAL = 200,
    MISSION_ATTRIBUTE = "RamboButterMission",
    SECRET_PENDING_ATTRIBUTE = "RamboSecretPending",
    QUEST_COMPLETE_ATTRIBUTE = "RamboQuestComplete",
    FAT_LEVEL_ATTRIBUTE = "FatLevel",
    BURP_SOUND_ID = "rbxassetid://134796400940256",
    LIGHTNING_SOUND_ID = "rbxassetid://9120021541",
    -- Placeholder parchment look; swap Image for art later.
    SECRET_PAPER_IMAGE = "rbxassetid://15517603373",
    -- Face icon uses the embedded local photo (src/client/RamboPortraitPixels.luau).
    INTRO_LINES = table.freeze({
        "Woof. Name's Rambo.",
        "I keep watch over this butter patch.",
        "Bring me 200 butters.",
        "Fill that tub of yours and come back.",
        "Don't keep me waiting.",
    }),
    COMPLETE_LINES = table.freeze({
        "Yummy!",
        "Do you want to hear a secret?",
    }),
    SECRET_LINES = table.freeze({
        "Do you want to hear a secret?",
    }),
    FAT_REPLY_LINES = table.freeze({
        "No you are.",
    }),
    DIE_LINES = table.freeze({
        "Die.",
    }),
    CHOICE_FAT = "fat",
    CHOICE_YES = "yes",
    CHOICE_NO = "no",
    CHOICE_ORDER = table.freeze({ "fat", "yes", "no" }),
    CHOICE_LABELS = table.freeze({
        fat = "you're fat",
        yes = "yes",
        no = "no",
    }),
})
