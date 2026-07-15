--!strict

-- Shared dialogue / mission data for Gigi's post-Rambo storyline.

return table.freeze({
    SPEAKER = "Gigi",
    PROMPT_ACTION = "Talk",
    PROMPT_OBJECT = "Gigi",
    MAX_DISTANCE = 18,
    MISSION_GOAL = 25,
    MISSION_ATTRIBUTE = "GigiBurgerMission",
    QUEST_COMPLETE_ATTRIBUTE = "GigiQuestComplete",
    -- Gigi statue asset (thumbnail = face icon).
    INTRO_LINES = table.freeze({
        "Ugh. Look at Fattiello.",
        "She's so fat. Disgusting.",
        "Want to shut me up?",
        "Make her even fatter.",
        "Bring me 25 burgers. Stuff her.",
        "That's the only way to kill me.",
    }),
    PROGRESS_LINES = table.freeze({
        "Still not enough burgers.",
        "Fattiello needs more. Keep stuffing.",
    }),
    COMPLETE_LINES = table.freeze({
        "Finally.",
        "Watch what happens when she gets too fat...",
    }),
})
