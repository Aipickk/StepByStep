local addonName, ns = ...
local L = ns.L

----------------------------------------------------------------------
-- Saved data
--
-- StepByStepDB (account): settings, and a short summary of every
-- character for the account total.
-- StepByStepCharDB (character): totals, one record per day, badges.
-- Distances are kept in yards, the game's unit.
----------------------------------------------------------------------

local function NewRecord()
    local r = { steps = 0, jumps = 0, time = 0 }
    for _, mode in ipairs(ns.MODES) do
        r[mode] = 0
    end
    return r
end
ns.NewRecord = NewRecord

local function Fill(record)
    for _, mode in ipairs(ns.MODES) do
        record[mode] = record[mode] or 0
    end
    record.steps = record.steps or 0
    record.jumps = record.jumps or 0
    record.time = record.time or 0
    return record
end

local DEFAULTS = {
    showCounter = true,
    lockCounter = false,
    chat = true,
    sound = true,
    toast = true,
    miles = false,
    goal = 10000,
    share = true,
    tooltip = true,
    rankScope = "world",
    rankMetric = "total",
    showTrail = true,
    showMinimapTrail = true,
    mapMode = "trail",
}

local function InitDB()
    StepByStepDB = StepByStepDB or {}
    StepByStepCharDB = StepByStepCharDB or {}
    local db, char = StepByStepDB, StepByStepCharDB
    for key, value in pairs(DEFAULTS) do
        if db[key] == nil then
            db[key] = value
        end
    end
    db.chars = db.chars or {}
    db.players = db.players or {}
    char.total = Fill(char.total or {})
    char.days = char.days or {}
    char.badges = char.badges or {}
    char.zones = char.zones or {}
    char.goalDays = char.goalDays or 0
    char.since = char.since or date("%Y-%m-%d")
    for _, record in pairs(char.days) do
        Fill(record)
    end
    ns.db, ns.char = db, char
    ns.session = NewRecord()
end

----------------------------------------------------------------------
-- Days
----------------------------------------------------------------------

function ns.DayKey(daysAgo)
    return date("%Y-%m-%d", time() - (daysAgo or 0) * 86400)
end

function ns.Today()
    local key = ns.DayKey()
    local days = ns.char.days
    if not days[key] then
        days[key] = NewRecord()
    end
    return days[key], key
end

function ns.Day(daysAgo)
    return ns.char.days[ns.DayKey(daysAgo)]
end

local function PruneHistory()
    local keep = {}
    for i = 0, ns.HISTORY_DAYS - 1 do
        keep[ns.DayKey(i)] = true
    end
    for key in pairs(ns.char.days) do
        if not keep[key] then
            ns.char.days[key] = nil
        end
    end
end

-- Days in a row with the daily goal reached, up to today (or yesterday
-- when today's goal is not reached yet).
function ns.Streak()
    local count, i = 0, 0
    local today = ns.Day(0)
    if not (today and today.goal) then
        i = 1
    end
    while true do
        local record = ns.Day(i)
        if record and record.goal then
            count = count + 1
            i = i + 1
        else
            return count
        end
    end
end

function ns.BestDay()
    local best, bestKey = 0, nil
    for key, record in pairs(ns.char.days) do
        if record.steps > best then
            best, bestKey = record.steps, key
        end
    end
    return best, bestKey
end

----------------------------------------------------------------------
-- Measures and text
----------------------------------------------------------------------

function ns.FootYards(record)
    return record.walk + record.run + record.ghost
end

local function Group(n)
    local s = tostring(math.floor(n + 0.5))
    local sep = L["THOUSANDS"]
    local out = s:reverse():gsub("(%d%d%d)", "%1" .. sep:reverse()):reverse()
    if out:sub(1, #sep) == sep then
        out = out:sub(#sep + 1)
    end
    return out
end
ns.Group = Group

local function Decimal(value, digits)
    local s = string.format("%." .. digits .. "f", value)
    s = s:gsub("%.0+$", "")
    return (s:gsub("%.", L["DECIMAL"]))
end

-- "850 m", "12.4 km" / "12,4 km", or yards and miles.
function ns.Distance(yards)
    yards = yards or 0
    if ns.db and ns.db.miles then
        if yards < 1760 then
            return Group(yards) .. " " .. L["UNIT_YD"]
        end
        local miles = yards / 1760
        return Decimal(miles, miles < 100 and 1 or 0) .. " " .. L["UNIT_MI"]
    end
    local meters = yards * ns.METERS_PER_YARD
    if meters < 1000 then
        return Group(meters) .. " " .. L["UNIT_M"]
    end
    local km = meters / 1000
    return Decimal(km, km < 100 and 1 or 0) .. " " .. L["UNIT_KM"]
end

function ns.Steps(n)
    return Group(math.floor(n or 0))
end

function ns.Duration(seconds)
    seconds = math.floor(seconds or 0)
    local h = math.floor(seconds / 3600)
    local m = math.floor((seconds % 3600) / 60)
    if h > 0 then
        return string.format(L["DURATION_H"], h, m)
    end
    return string.format(L["DURATION_M"], m)
end

-- Distance of a badge goal, shown in the player's units.
function ns.MetersText(meters)
    return ns.Distance(meters / ns.METERS_PER_YARD)
end

function ns.Print(text)
    DEFAULT_CHAT_FRAME:AddMessage("|cff8fd18f" .. L["TITLE"] .. "|r: " .. text)
end

----------------------------------------------------------------------
-- Badges
----------------------------------------------------------------------

function ns.BadgeProgress(badge)
    local total = ns.char.total
    local kind = badge.kind
    if kind == "steps" then
        return total.steps
    elseif kind == "foot" then
        return ns.FootYards(total) * ns.METERS_PER_YARD
    elseif kind == "jumps" then
        return total.jumps
    elseif kind == "goalDays" then
        return ns.char.goalDays
    elseif kind == "streak" then
        return ns.Streak()
    elseif kind == "zones" then
        return ns.ZonesExplored()
    else
        return (total[kind] or 0) * ns.METERS_PER_YARD
    end
end

----------------------------------------------------------------------
-- Zones explored on foot
--
-- ns.char.zones keeps the steps taken on each map. A cave, a building
-- or a dungeon counts for the zone it is in. A zone counts as explored
-- once ns.ZONE_MIN_STEPS steps have been taken there.
----------------------------------------------------------------------

local zoneOf = {}

local function ZoneOf(mapID)
    local found = zoneOf[mapID]
    if found ~= nil then
        return found or nil
    end
    found = false
    local id, guard = mapID, 0
    while id and id ~= 0 and guard < 10 do
        local ok, info = pcall(C_Map.GetMapInfo, id)
        if not ok or type(info) ~= "table" then
            break
        end
        local kind = info.mapType
        if kind == 3 then
            found = id
            break
        elseif type(kind) == "number" and kind < 3 then
            break -- a continent or the world: not a zone
        end
        if not info.parentMapID or info.parentMapID == 0 then
            found = id -- a dungeon or a map with no zone above it
            break
        end
        id = info.parentMapID
        guard = guard + 1
    end
    zoneOf[mapID] = found
    return found or nil
end

local explored, exploredTime = {}, -100

-- Steps on foot in each zone: { [zone map] = steps }.
function ns.ZoneSteps()
    local now = GetTime()
    if now - exploredTime < 5 then
        return explored
    end
    exploredTime = now
    explored = {}
    if C_Map and C_Map.GetMapInfo then
        for mapID, steps in pairs(ns.char.zones) do
            local zone = ZoneOf(mapID)
            if zone then
                explored[zone] = (explored[zone] or 0) + steps
            end
        end
    end
    return explored
end

function ns.ZonesExplored()
    local count = 0
    for _, steps in pairs(ns.ZoneSteps()) do
        if steps >= ns.ZONE_MIN_STEPS then
            count = count + 1
        end
    end
    return count
end

function ns.BadgeName(badge)
    return L["BADGE_" .. badge.key]
end

function ns.BadgeGoalText(badge)
    local kind = badge.kind
    if kind == "steps" then
        return string.format(L["GOAL_STEPS"], ns.Steps(badge.value))
    elseif kind == "jumps" then
        return string.format(L["GOAL_JUMPS"], ns.Steps(badge.value))
    elseif kind == "goalDays" then
        return string.format(L["GOAL_DAYS"], badge.value)
    elseif kind == "streak" then
        return string.format(L["GOAL_STREAK"], badge.value)
    elseif kind == "zones" then
        return string.format(L["GOAL_ZONES"], badge.value, ns.Steps(ns.ZONE_MIN_STEPS))
    end
    return string.format(L["GOAL_" .. kind:upper()], ns.MetersText(badge.value))
end

local function Celebrate(title, text)
    if ns.db.chat then
        ns.Print(title .. " - " .. text)
    end
    if ns.db.sound and PlaySound and SOUNDKIT and SOUNDKIT.IG_QUEST_LIST_COMPLETE then
        pcall(PlaySound, SOUNDKIT.IG_QUEST_LIST_COMPLETE, "Master")
    end
    if ns.db.toast and ns.ShowToast then
        ns.ShowToast(title, text)
    end
end

function ns.CheckBadges()
    local earned = ns.char.badges
    for _, badge in ipairs(ns.BADGES) do
        if not earned[badge.key] and ns.BadgeProgress(badge) >= badge.value then
            earned[badge.key] = ns.DayKey()
            Celebrate(string.format(L["BADGE_EARNED"], ns.BadgeName(badge)), ns.BadgeGoalText(badge))
        end
    end
end

local function CheckGoal(today)
    if not today.goal and today.steps >= (ns.db.goal or ns.DEFAULT_GOAL) then
        today.goal = true
        ns.char.goalDays = ns.char.goalDays + 1
        Celebrate(L["GOAL_REACHED"], string.format(L["GOAL_REACHED_TEXT"], ns.Steps(ns.db.goal)))
    end
end

----------------------------------------------------------------------
-- Movement
----------------------------------------------------------------------

local function Flag(fn, ...)
    if not fn then
        return false
    end
    local ok, value = pcall(fn, ...)
    if not ok or (issecretvalue and issecretvalue(value)) then
        return false
    end
    return value and true or false
end

-- What the character is doing right now, or nil when the movement
-- should not count (in the air, or no data).
function ns.CurrentMode(speed)
    if Flag(UnitOnTaxi, "player") then
        return "taxi"
    elseif Flag(UnitInVehicle, "player") then
        return "other"
    elseif Flag(IsMounted) then
        return "mount"
    elseif Flag(IsSwimming) then
        return "swim"
    elseif Flag(IsFlying) then
        return "other"
    elseif Flag(IsFalling) then
        return nil
    elseif Flag(UnitIsGhost, "player") then
        return "ghost"
    elseif speed < ns.WALK_SPEED_MAX then
        return "walk"
    end
    return "run"
end

local currentMap

-- Step lengths (yards) for the player's race and sex.
function ns.StepLengths()
    if not ns.steps then
        local race
        if UnitRace then
            race = select(2, UnitRace("player"))
        end
        local sex = UnitSex and UnitSex("player") or 2
        local byRace = race and ns.CADENCE[race]
        local cadence = byRace and (byRace[sex] or byRace[2] or byRace[3]) or ns.DEFAULT_CADENCE
        ns.steps = {
            walk = ns.WALK_SPEED / cadence.walk,
            run = ns.RUN_SPEED / cadence.run,
            measured = byRace and (byRace[sex] ~= nil) or false,
        }
    end
    return ns.steps
end

function ns.AddMovement(mode, yards, seconds)
    local today = ns.Today()
    local total, session = ns.char.total, ns.session
    today[mode] = today[mode] + yards
    total[mode] = total[mode] + yards
    session[mode] = session[mode] + yards
    if ns.STEP_MODES[mode] then
        local lengths = ns.StepLengths()
        local steps = yards / (mode == "walk" and lengths.walk or lengths.run)
        today.steps = today.steps + steps
        total.steps = total.steps + steps
        session.steps = session.steps + steps
        today.time = today.time + seconds
        total.time = total.time + seconds
        session.time = session.time + seconds
        if currentMap then
            ns.char.zones[currentMap] = (ns.char.zones[currentMap] or 0) + steps
        end
        CheckGoal(today)
    end
end

local lastTick, lastCheck, lastMapCheck = nil, 0, 0

function ns.Tick()
    local now = GetTime()
    local dt = lastTick and (now - lastTick) or 0
    lastTick = now
    if dt <= 0 or dt > 2 then
        if ns.TrailBreak then
            ns.TrailBreak()
        end
        return -- first reading, or after a loading screen
    end
    if now - lastMapCheck > 2 then
        lastMapCheck = now
        local ok, map = pcall(C_Map.GetBestMapForUnit, "player")
        currentMap = ok and map or nil
    end
    local ok, speed = pcall(GetUnitSpeed, "player")
    if not ok or type(speed) ~= "number" or (issecretvalue and issecretvalue(speed)) then
        return
    end
    if speed > ns.MAX_SPEED and ns.TrailBreak then
        ns.TrailBreak()
    end
    if speed <= 0 or speed > ns.MAX_SPEED then
        return
    end
    local mode = ns.CurrentMode(speed)
    if not mode then
        return
    end
    ns.AddMovement(mode, speed * dt, dt)
    if ns.TrailTick then
        ns.TrailTick(mode)
    end
    if now - lastCheck > 1 then
        lastCheck = now
        ns.CheckBadges()
        ns.SaveCharacterSummary()
    end
    if ns.RefreshCounter then
        ns.RefreshCounter()
    end
end

function ns.CountJump()
    if Flag(IsSwimming) or Flag(IsFlying) or Flag(UnitOnTaxi, "player") or Flag(IsFalling) then
        return
    end
    local today = ns.Today()
    today.jumps = today.jumps + 1
    ns.char.total.jumps = ns.char.total.jumps + 1
    ns.session.jumps = ns.session.jumps + 1
end

----------------------------------------------------------------------
-- Account total
----------------------------------------------------------------------

local function CharacterKey()
    local name = UnitName("player") or "?"
    local realm = GetRealmName and GetRealmName() or ""
    return name .. " - " .. realm
end

function ns.SaveCharacterSummary()
    local total = ns.char.total
    ns.db.chars[CharacterKey()] = {
        steps = total.steps,
        foot = ns.FootYards(total),
        class = select(2, UnitClass("player")),
    }
end

function ns.AccountTotal()
    local steps, foot, count = 0, 0, 0
    for _, info in pairs(ns.db.chars) do
        steps = steps + (info.steps or 0)
        foot = foot + (info.foot or 0)
        count = count + 1
    end
    return steps, foot, count
end

----------------------------------------------------------------------
-- Events
----------------------------------------------------------------------

local ticker
local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:RegisterEvent("PLAYER_LOGOUT")
eventFrame:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" and arg1 == addonName then
        InitDB()
    elseif event == "PLAYER_LOGIN" then
        PruneHistory()
        ns.Today()
        ns.SaveCharacterSummary()
        ns.CreateUI()
        if C_Timer and C_Timer.NewTicker then
            ticker = C_Timer.NewTicker(ns.TICK, ns.Tick)
        end
        if hooksecurefunc and JumpOrAscendStart then
            hooksecurefunc("JumpOrAscendStart", ns.CountJump)
        end
        ns.StartComm()
    elseif event == "PLAYER_LOGOUT" then
        if ns.char then
            ns.SaveCharacterSummary()
        end
    end
end)

----------------------------------------------------------------------
-- Slash commands and addon compartment
----------------------------------------------------------------------

function ns.SetGoal(goal)
    goal = math.floor(tonumber(goal) or 0)
    if goal < 1000 or goal > 100000 then
        ns.Print(L["GOAL_BAD"])
        return
    end
    ns.db.goal = goal
    ns.Print(string.format(L["GOAL_SET"], ns.Steps(goal)))
    CheckGoal(ns.Today())
    if ns.Refresh then
        ns.Refresh()
    end
end

SLASH_STEPBYSTEP1 = "/pas"
SLASH_STEPBYSTEP2 = "/steps"
SLASH_STEPBYSTEP3 = "/stepbystep"
SlashCmdList["STEPBYSTEP"] = function(msg)
    msg = strlower(strtrim(msg or ""))
    local cmd, arg = msg:match("^(%S*)%s*(.-)$")
    if cmd == "counter" or cmd == "compteur" then
        ns.SetCounterShown(not ns.db.showCounter)
    elseif cmd == "lock" or cmd == "verrou" or cmd == "verrouiller" then
        ns.db.lockCounter = not ns.db.lockCounter
        ns.Print(ns.db.lockCounter and L["LOCKED"] or L["UNLOCKED"])
    elseif cmd == "goal" or cmd == "objectif" then
        if arg == "" then
            ns.Print(string.format(L["GOAL_NOW"], ns.Steps(ns.db.goal)))
        else
            ns.SetGoal(arg)
        end
    elseif cmd == "miles" then
        ns.db.miles = not ns.db.miles
        ns.Print(ns.db.miles and L["UNITS_MILES"] or L["UNITS_KM"])
        if ns.Refresh then
            ns.Refresh()
        end
    elseif cmd == "today" or cmd == "jour" then
        local today = ns.Today()
        ns.Print(string.format(L["TODAY_LINE"], ns.Steps(today.steps), ns.Distance(ns.FootYards(today))))
    elseif cmd == "reset" then
        ns.ResetPosition()
        ns.Print(L["RESET_DONE"])
    elseif cmd == "minimap" or cmd == "minicarte" then
        local m = ns.db.minimap or {}
        ns.SetMinimapButtonShown(m.hide == true)
    elseif cmd == "rank" or cmd == "ranking" or cmd == "classement" then
        ns.ShowWindow("rank")
    elseif cmd == "share" or cmd == "partage" or cmd == "partager" then
        ns.SetSharing(not (ns.db.share ~= false))
        ns.Print(ns.db.share and L["SHARE_ON"] or L["SHARE_OFF"])
    elseif cmd == "trail" or cmd == "trace" or cmd == "tracé" then
        if arg == "clear" or arg == "effacer" or arg == "efface" then
            ns.ClearTrail(false)
            ns.Print(L["TRAIL_CLEARED"])
        elseif arg == "clear today" or arg == "effacer jour" or arg == "effacer aujourd'hui" then
            ns.ClearTrail(true)
            ns.Print(L["TRAIL_CLEARED_TODAY"])
        elseif arg == "minimap" or arg == "minicarte" then
            ns.SetMinimapTrailShown(ns.db.showMinimapTrail == false)
            ns.Print(ns.db.showMinimapTrail and L["MINITRAIL_ON"] or L["MINITRAIL_OFF"])
        else
            ns.SetTrailShown(ns.db.showTrail == false)
            ns.Print(ns.db.showTrail and L["TRAIL_ON"] or L["TRAIL_OFF"])
        end
    elseif cmd == "heat" or cmd == "chaleur" then
        if arg == "clear" or arg == "effacer" or arg == "efface" then
            ns.ClearHeat()
            ns.Print(L["HEAT_CLEARED"])
        else
            local on = ns.db.mapMode ~= "heat"
            ns.SetMapMode(on and "heat" or "trail")
            if on and ns.db.showTrail == false then
                ns.SetTrailShown(true)
            end
            ns.Print(on and L["HEAT_ON"] or L["HEAT_OFF"])
        end
    elseif cmd == "zones" or cmd == "explorer" or cmd == "explorateur" then
        ns.Print(string.format(L["ZONES_LINE"], ns.ZonesExplored()))
    elseif cmd == "help" or cmd == "aide" or cmd == "?" then
        ns.Print(L["HELP"])
    else
        ns.ToggleWindow()
    end
end

function StepByStep_OnAddonCompartmentClick()
    ns.ToggleWindow()
end
