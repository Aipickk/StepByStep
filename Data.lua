local _, ns = ...

----------------------------------------------------------------------
-- Measures
--
-- The game has no step data: the addon reads the character's speed
-- (yards per second) several times a second and adds up the distance.
-- Steps are that distance divided by a step length: a walking step is
-- about 1.2 m, a running step about 2.1 m. Both were measured on videos of
-- an orc at the normal speeds: running at 7 yards per second makes 3 steps
-- per second (7 / 3 = 2.33 yards per step), walking at 2.5 yards per second
-- makes 1.86 steps per second (1.35 yards per step).
----------------------------------------------------------------------

ns.METERS_PER_YARD = 0.9144
ns.WALK_STEP = 1.35          -- yards per step when walking (1.86 steps per second at 2.5 yd/s)
ns.RUN_STEP = 7 / 3          -- yards per step when running (3 steps per second at 7 yd/s)
ns.WALK_SPEED_MAX = 4        -- yards per second: slower than this is a walk
ns.TICK = 0.25               -- seconds between two speed readings
ns.MAX_SPEED = 100           -- yards per second: faster readings are ignored (teleports)
ns.HISTORY_DAYS = 60         -- days kept in the history
ns.DEFAULT_GOAL = 10000

-- Ways of moving. Only "walk", "run" and "ghost" make steps.
ns.MODES = { "walk", "run", "ghost", "swim", "mount", "taxi", "other" }
ns.STEP_MODES = { walk = true, run = true, ghost = true }

----------------------------------------------------------------------
-- Badges
--
-- kind: "steps" (steps on foot), "foot" / "swim" / "ghost" / "mount" /
-- "taxi" (meters), "jumps", "goalDays" (days the daily goal was reached),
-- "streak" (days in a row). Real-world distances are in meters.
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
