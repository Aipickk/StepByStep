local _, ns = ...

----------------------------------------------------------------------
-- Measures
--
-- The game has no step data: the addon reads the character's speed
-- (yards per second) several times a second and adds up the distance.
-- Steps are that distance divided by the step length of the character's
-- race and sex. Each length was measured on an in-game video: the number
-- of steps per second at the normal walking speed (2.5 yards per second)
-- and running speed (7 yards per second).
----------------------------------------------------------------------

ns.METERS_PER_YARD = 0.9144
ns.WALK_SPEED = 2.5          -- normal walking speed, yards per second
ns.RUN_SPEED = 7             -- normal running speed, yards per second

-- Steps per second measured in game at the normal speeds, by race (UnitRace
-- file name) and sex (UnitSex: 2 male, 3 female). The game speeds up the
-- walking and running animations with the movement speed, so the step
-- length (speed / steps per second) stays the same with speed buffs.
ns.CADENCE = {
    NightElf = {
        [2] = { walk = 2.00, run = 3.09 },   -- 30/11/2026
        [3] = { walk = 2.15, run = 3.08 },   -- 30/11/2026
    },
    Orc = {
        [2] = { walk = 1.86, run = 3.00 },   -- 30/11/2026
        [3] = { walk = 2.10, run = 3.01 },   -- 30/11/2026
    },
    Dwarf = {
        [2] = { walk = 2.51, run = 3.36 },   -- 30/11/2026
        [3] = { walk = 1.98, run = 2.52 },   -- 30/11/2026
    },
    Gnome = {
        -- Quick little steps when walking, long bounds when running.
        [2] = { walk = 4.29, run = 3.31 },   -- 30/11/2026
        [3] = { walk = 4.28, run = 3.28 },   -- 30/11/2026
    },
    Human = {
        [2] = { walk = 2.01, run = 3.00 },   -- 30/11/2026
        [3] = { walk = 1.99, run = 2.99 },   -- 30/11/2026
    },
    Skyborne = {                             -- Eolide, both variants (raceID 95 Highborne Order / 96 Windshaper: same animations)
        [2] = { walk = 2.00, run = 3.00 },   -- 30/11/2026
        [3] = { walk = 2.13, run = 3.00 },   -- 30/11/2026
    },
    Tauren = {
        -- "Plains Running" racial: up to +60 % speed, in 2 % steps. Running
        -- measured at +2 to +4 % and brought back to the normal speed;
        -- walking measured once the bonus was back to 0 %.
        [2] = { walk = 1.39, run = 2.21 },   -- 30/11/2026
        [3] = { walk = 1.59, run = 2.40 },   -- 30/11/2026
    },
    Troll = {
        [2] = { walk = 1.50, run = 2.52 },   -- 30/11/2026
        [3] = { walk = 1.93, run = 3.00 },   -- 30/11/2026
    },
    Scourge = {                              -- Undead
        [2] = { walk = 1.86, run = 3.34 },   -- 30/11/2026
        [3] = { walk = 2.00, run = 3.01 },   -- 30/11/2026
    },
}
-- Used until a race or sex is measured: the average of the measures above.
ns.DEFAULT_CADENCE = { walk = 2.20, run = 2.95 }

ns.WALK_SPEED_MAX = 4        -- yards per second: slower than this is a walk
ns.TICK = 0.25               -- seconds between two speed readings
ns.MAX_SPEED = 100           -- yards per second: faster readings are ignored (teleports)
ns.HISTORY_DAYS = 60         -- days kept in the history
ns.DEFAULT_GOAL = 10000
ns.ZONE_MIN_STEPS = 200      -- steps on foot for a zone to count as explored

-- Ways of moving. Only "walk", "run" and "ghost" make steps.
ns.MODES = { "walk", "run", "ghost", "swim", "mount", "taxi", "other" }
ns.STEP_MODES = { walk = true, run = true, ghost = true }

----------------------------------------------------------------------
-- Badges
--
-- kind: "steps" (steps on foot), "foot" / "swim" / "ghost" / "mount" /
-- "taxi" (meters), "jumps", "goalDays" (days the daily goal was reached),
-- "streak" (days in a row), "zones" (zones explored on foot).
-- Real-world distances are in meters.
----------------------------------------------------------------------

local I = "Interface\\Icons\\"

ns.BADGES = {
    { key = "steps1k",     kind = "steps",    value = 1000,       icon = I .. "INV_Boots_01" },
    { key = "steps10k",    kind = "steps",    value = 10000,      icon = I .. "INV_Boots_02" },
    { key = "steps100k",   kind = "steps",    value = 100000,     icon = I .. "INV_Boots_05" },
    { key = "steps1m",     kind = "steps",    value = 1000000,    icon = I .. "INV_Boots_Plate_03" },
    { key = "steps10m",    kind = "steps",    value = 10000000,   icon = I .. "INV_Boots_Plate_06" },
    { key = "foot5k",      kind = "foot",     value = 5000,       icon = I .. "Ability_Rogue_Sprint" },
    { key = "foot10k",     kind = "foot",     value = 10000,      icon = I .. "Ability_Rogue_Sprint" },
    { key = "half",        kind = "foot",     value = 21097.5,    icon = I .. "Spell_Nature_Swiftness" },
    { key = "marathon",    kind = "foot",     value = 42195,      icon = I .. "Spell_Nature_Swiftness" },
    { key = "ultra",       kind = "foot",     value = 100000,     icon = I .. "Ability_Druid_Dash" },
    { key = "foot1000",    kind = "foot",     value = 1000000,    icon = I .. "INV_Misc_Map_01" },
    { key = "equator",     kind = "foot",     value = 40075000,   icon = I .. "INV_Misc_Spyglass_03" },
    { key = "zones5",      kind = "zones",    value = 5,          icon = I .. "INV_Scroll_03" },
    { key = "zones10",     kind = "zones",    value = 10,         icon = I .. "Ability_Hunter_Pathfinding" },
    { key = "zones20",     kind = "zones",    value = 20,         icon = I .. "INV_Misc_Spyglass_02" },
    { key = "zones30",     kind = "zones",    value = 30,         icon = I .. "Spell_Nature_FarSight" },
    { key = "zones40",     kind = "zones",    value = 40,         icon = I .. "INV_Misc_Map_01" },
    { key = "zones50",     kind = "zones",    value = 50,         icon = I .. "INV_Misc_Book_09" },
    { key = "swim1k",      kind = "swim",     value = 1000,       icon = I .. "Spell_Frost_WindWalkOn" },
    { key = "channel",     kind = "swim",     value = 33000,      icon = I .. "Spell_Frost_WindWalkOn" },
    { key = "ghost1k",     kind = "ghost",    value = 1000,       icon = I .. "INV_Misc_Bone_HumanSkull_01" },
    { key = "ghost10k",    kind = "ghost",    value = 10000,      icon = I .. "INV_Misc_Bone_HumanSkull_01" },
    { key = "mount100",    kind = "mount",    value = 100000,     icon = I .. "Ability_Mount_RidingHorse" },
    { key = "mount1000",   kind = "mount",    value = 1000000,    icon = I .. "Ability_Mount_RidingHorse" },
    { key = "taxi100",     kind = "taxi",     value = 100000,     icon = I .. "INV_Misc_Map_01" },
    { key = "jumps100",    kind = "jumps",    value = 100,        icon = I .. "Ability_Warrior_Charge" },
    { key = "jumps1000",   kind = "jumps",    value = 1000,       icon = I .. "Ability_Warrior_Charge" },
    { key = "jumps10000",  kind = "jumps",    value = 10000,      icon = I .. "Ability_Warrior_Charge" },
    { key = "goal1",       kind = "goalDays", value = 1,          icon = I .. "INV_Misc_PocketWatch_01" },
    { key = "goal30",      kind = "goalDays", value = 30,         icon = I .. "INV_Misc_PocketWatch_01" },
    { key = "streak7",     kind = "streak",   value = 7,          icon = I .. "Spell_Holy_BorrowedTime" },
    { key = "streak30",    kind = "streak",   value = 30,         icon = I .. "Spell_Holy_BorrowedTime" },
}
