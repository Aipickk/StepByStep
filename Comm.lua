local addonName, ns = ...
local L = ns.L

----------------------------------------------------------------------
-- Sharing steps with other players who have the addon.
--
-- An addon cannot reach the Internet, so everything goes through the
-- game's addon messages: whispers (tooltips), group, guild, a hidden
-- channel on the realm, and Battle.net friends (all realms). Each
-- addon also passes on the leaders it knows, so the top players move
-- from realm to realm through friends and groups.
--
-- Messages (fields split by "|"):
--   S|1|total|today|day|class|level|stamp        my own numbers
--   R|1|Name-Realm|total|today|day|class|level|stamp   passed on
--   Q|1                                           "send me your numbers"
--   T|1                                           "send me your numbers and your top"
-- day is YYYYMMDD in the sender's calendar, stamp is server time.
----------------------------------------------------------------------

local PREFIX = "StepByStep"
local CHANNEL = "StepByStepNet"
local PROTO = "1"

local RELEASE = 1795996800 -- 2026-11-30, first day anyone could count steps
local MAX_PER_DAY = 500000 -- far above a whole day of running with speed bonuses
local KEEP_DAYS = 30 -- players not heard from for this long are forgotten
local MAX_PLAYERS = 1000
local RELAY_COUNT = 5 -- leaders passed on at a time
local BROADCAST_EVERY = 600
local RELAY_EVERY = 1800
local ASK_AGAIN = 60 -- tooltip: wait before asking the same player again
local FRESH = 600 -- tooltip: numbers younger than this are not asked again
local REFRESH_WAIT = 60

local queue = {}
local bnTags = {} -- Battle.net game account -> BattleTag without the number
local asked = {} -- full name -> time of the last tooltip question
local relayHeard = {} -- full name -> stamp someone already passed on recently
local lastBroadcast, lastBroadcastSteps, lastRelay, lastRefresh = 0, -1, 0, -REFRESH_WAIT
local lastGroupBroadcast = 0
local started = false

----------------------------------------------------------------------
-- Names and numbers
----------------------------------------------------------------------

local function Secret(value)
    return issecretvalue and issecretvalue(value)
end

local function Now()
    return GetServerTime and GetServerTime() or time()
end

local function CleanRealm(realm)
    return (realm or ""):gsub("[%s%-]", "")
end

function ns.MyRealm()
    local realm = GetNormalizedRealmName and GetNormalizedRealmName()
    if not realm or realm == "" then
        realm = CleanRealm(GetRealmName and GetRealmName() or "")
    end
    return realm
end


-- A character name: letters (accents included), with single spaces
-- allowed inside as WoW Forever names can have them ("Aipickk
-- Hunting"), no digits or separators.
local function ValidName(name)
    return type(name) == "string" and #name >= 2 and #name <= 48 and not name:find("[%d%p%c]")
        and not name:find("^%s") and not name:find("%s$") and not name:find("%s%s")
end

-- The key of a player: "Name-Realm", or just "Name" when the game
-- gives no realm name (WoW Forever). nil when the name doesn't look
-- like a character (messages from other players can be broken).
local function FullName(name, realm)
    if type(name) ~= "string" or Secret(name) then
        return nil
    end
    name = name:gsub("^%s+", ""):gsub("%s+$", "")
    local n, r = name:match("^(.-)%-(.*)$")
    if n then
        name, realm = n, r
    end
    if type(realm) ~= "string" or Secret(realm) or CleanRealm(realm) == "" then
        realm = ns.MyRealm()
    end
    realm = CleanRealm(realm)
    if not ValidName(name) or realm:find("[|%c]") then
        return nil
    end
    if realm == "" then
        return name
    end
    return name .. "-" .. realm
end
ns.FullName = FullName

function ns.MyFullName()
    local name = UnitName("player") or "?"
    return FullName(name) or name
end

-- Other names the game gives this character in addon messages. On WoW
-- Forever our own messages can come back under a longer name than
-- UnitName gives ("Aipickk Hunting" for "Aipickk"): such a name is
-- remembered once a message under it carries exactly our own numbers.
local function SelfNames()
    if not ns.char then
        return {}
    end
    ns.char.selfNames = ns.char.selfNames or {}
    return ns.char.selfNames
end

function ns.IsMe(name)
    return name ~= nil and (name == ns.MyFullName() or SelfNames()[name] == true)
end

-- True when the name starts with our own and the numbers are ours.
local function LooksLikeMe(name, e)
    local mine = UnitName("player")
    if type(mine) ~= "string" or Secret(mine) or type(name) ~= "string" or not e then
        return false
    end
    local prefix = name:sub(1, #mine)
    local after = name:sub(#mine + 1, #mine + 1)
    if prefix ~= mine or (after ~= " " and after ~= "-") then
        return false
    end
    local total = ns.char and ns.char.total and math.floor(ns.char.total.steps or 0) or -1
    local class = select(2, UnitClass("player")) or ""
    return e.c == class and math.abs((e.t or -1) - total) <= 50
end

function ns.UnitFullName(unit)
    local ok, name, realm = pcall(UnitName, unit)
    if not ok then
        return nil
    end
    return FullName(name, realm)
end

local function TodayCode()
    return (ns.DayKey():gsub("%-", ""))
end
ns.TodayCode = TodayCode

function ns.MyStats()
    local total = ns.char.total
    local today = ns.Today()
    return {
        t = math.floor(total.steps),
        d = math.floor(today.steps),
        k = TodayCode(),
        c = select(2, UnitClass("player")) or "",
        l = UnitLevel and UnitLevel("player") or 0,
        s = Now(),
    }
end

-- Steps someone did today, by our calendar.
function ns.TodaySteps(entry)
    if entry and entry.k == TodayCode() then
        return entry.d or 0
    end
    return 0
end

-- Rejects numbers nobody can reach with the addon.
local function Plausible(e)
    local now = Now()
    local days = math.max(1, math.floor((now - RELEASE) / 86400) + 2)
    return e.t >= 0 and e.d >= 0 and e.d <= MAX_PER_DAY and e.t <= days * MAX_PER_DAY and e.d <= e.t + 1
        and e.s <= now + 300 and e.s >= RELEASE and e.c:match("^[A-Z]*$") ~= nil and e.l >= 0 and e.l <= 200
end

local function Encode(e, name)
    local head = name and ("R|" .. PROTO .. "|" .. name) or ("S|" .. PROTO)
    return string.format("%s|%d|%d|%s|%s|%d|%d", head, e.t, e.d, e.k, e.c, e.l, e.s)
end

local function Decode(fields, first)
    local e = {
        t = tonumber(fields[first]),
        d = tonumber(fields[first + 1]),
        k = fields[first + 2],
        c = fields[first + 3] or "",
        l = tonumber(fields[first + 4]) or 0,
        s = tonumber(fields[first + 5]),
    }
    if not (e.t and e.d and e.s and e.k and e.k:match("^%d%d%d%d%d%d%d%d$")) then
        return nil
    end
    e.t, e.d = math.floor(e.t), math.floor(e.d)
    if not Plausible(e) then
        return nil
    end
    return e
end

----------------------------------------------------------------------
-- Known players
----------------------------------------------------------------------

local function Players()
    ns.db.players = ns.db.players or {}
    return ns.db.players
end

-- via: "d" heard from the player, "r" passed on by someone else.
local function Store(name, e, via, tag)
    if not name or ns.IsMe(name) then
        return nil
    end
    local players = Players()
    if LooksLikeMe(name, e) then
        SelfNames()[name] = true
        players[name] = nil
        return nil
    end
    local old = players[name]
    if old then
        if via == "r" then
            -- A passed-on number never replaces fresher or first-hand news.
            if e.s <= (old.s or 0) then
                return old
            end
            if old.via == "d" and time() - (old.h or 0) < 3600 then
                return old
            end
        elseif e.s < (old.s or 0) - 300 and old.via == "d" then
            return old
        end
    end
    local entry = old or {}
    entry.t, entry.d, entry.k, entry.c, entry.l, entry.s = e.t, e.d, e.k, e.c, e.l, e.s
    entry.h = time()
    entry.via = via
    if tag then
        entry.bt = tag
    end
    players[name] = entry
    return entry
end

function ns.PrunePlayers()
    local players = Players()
    local limit = time() - KEEP_DAYS * 86400
    local list = {}
    for name, e in pairs(players) do
        if type(e) == "table" and LooksLikeMe(name, e) then
            SelfNames()[name] = true
        end
        if type(e) ~= "table" or (e.h or 0) < limit or ns.IsMe(name) or FullName(name) ~= name then
            players[name] = nil
        else
            list[#list + 1] = name
        end
    end
    if #list > MAX_PLAYERS then
        table.sort(list, function(a, b) return (players[a].t or 0) > (players[b].t or 0) end)
        for i = MAX_PLAYERS + 1, #list do
            players[list[i]] = nil
        end
    end
end

-- Sorted list for the ranking tab. scope: "world" or "friends";
-- metric: "total" or "today". Returns the list and my place in it.
function ns.Ranking(scope, metric)
    local list = {}
    for name, e in pairs(Players()) do
        if not ns.IsMe(name) and (scope ~= "friends" or e.bt) then
            local value = metric == "today" and ns.TodaySteps(e) or (e.t or 0)
            if value > 0 then
                list[#list + 1] = { name = name, value = value, class = e.c, tag = e.bt }
            end
        end
    end
    local mine = ns.MyStats()
    local me = { name = ns.MyFullName(), value = metric == "today" and mine.d or mine.t, class = mine.c, me = true }
    list[#list + 1] = me
    table.sort(list, function(a, b)
        if a.value ~= b.value then
            return a.value > b.value
        end
        if a.me ~= b.me then
            return a.me == true
        end
        return a.name < b.name
    end)
    local place
    for i, row in ipairs(list) do
        if row.me then
            place = i
            break
        end
    end
    return list, place
end

----------------------------------------------------------------------
-- Sending
----------------------------------------------------------------------

local SendAddon = (C_ChatInfo and C_ChatInfo.SendAddonMessage) or SendAddonMessage

-- The game lets an addon send about one message a second without
-- dropping any, so everything goes through this queue.
local function Queue(fn)
    if #queue < 60 then
        queue[#queue + 1] = fn
    end
end

local function Pump()
    local fn = table.remove(queue, 1)
    if fn then
        pcall(fn)
    end
end

local function Send(text, kind, target)
    if not SendAddon then
        return
    end
    Queue(function()
        SendAddon(PREFIX, text, kind, target)
    end)
end

local function SendBN(gameAccountID, text)
    if not BNSendGameData then
        return
    end
    Queue(function()
        BNSendGameData(gameAccountID, PREFIX, text)
    end)
end

local function Sharing()
    return ns.db.share ~= false
end

local function ChannelID()
    if not GetChannelName then
        return nil
    end
    local id = GetChannelName(CHANNEL)
    if id and id > 0 then
        return id
    end
    return nil
end

local function GroupKind()
    if IsInGroup and LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then
        return "INSTANCE_CHAT"
    elseif IsInRaid and IsInRaid() then
        return "RAID"
    elseif IsInGroup and IsInGroup() then
        return "PARTY"
    end
    return nil
end

-- Calls fn(gameAccountID, battleTag) for each Battle.net friend
-- playing this version of WoW right now. Only BattleTags are kept,
-- never real names.
local function ForEachFriend(fn)
    if not (BNGetNumFriends and C_BattleNet and C_BattleNet.GetFriendNumGameAccounts
        and C_BattleNet.GetFriendGameAccountInfo) then
        return
    end
    local client = BNET_CLIENT_WOW or "WoW"
    for i = 1, BNGetNumFriends() or 0 do
        local account = C_BattleNet.GetFriendAccountInfo and C_BattleNet.GetFriendAccountInfo(i)
        local tag = account and account.battleTag and account.battleTag:match("^([^#]+)")
        for j = 1, C_BattleNet.GetFriendNumGameAccounts(i) or 0 do
            local game = C_BattleNet.GetFriendGameAccountInfo(i, j)
            if game and game.isOnline and game.clientProgram == client and game.gameAccountID
                and (not WOW_PROJECT_ID or not game.wowProjectID or game.wowProjectID == WOW_PROJECT_ID) then
                bnTags[game.gameAccountID] = tag or "?"
                fn(game.gameAccountID, tag or "?")
            end
        end
    end
end

-- The leaders worth passing on: best totals and best days.
local function Leaders()
    local players, picked, out = Players(), {}, {}
    local function Take(metric)
        local list = {}
        for name, e in pairs(players) do
            local value = metric == "today" and ns.TodaySteps(e) or (e.t or 0)
            if value > 0 then
                list[#list + 1] = { name = name, value = value }
            end
        end
        table.sort(list, function(a, b) return a.value > b.value end)
        for i = 1, math.min(RELAY_COUNT, #list) do
            local name = list[i].name
            if not picked[name] then
                picked[name] = true
                out[#out + 1] = name
            end
        end
    end
    Take("total")
    Take("today")
    return out
end

local function SendMine(kind, target)
    Send(Encode(ns.MyStats()), kind, target)
end

-- My numbers to the realm channel, guild, group and Battle.net friends.
function ns.Broadcast(force)
    if not Sharing() or not ns.char then
        return
    end
    local mine = ns.MyStats()
    if not force and mine.t == lastBroadcastSteps then
        return
    end
    lastBroadcast, lastBroadcastSteps = time(), mine.t
    local text = Encode(mine)
    local channel = ChannelID()
    if channel then
        Send(text, "CHANNEL", channel)
    end
    if IsInGuild and IsInGuild() then
        Send(text, "GUILD")
    end
    local group = GroupKind()
    if group then
        Send(text, group)
    end
    ForEachFriend(function(id)
        SendBN(id, text)
    end)
end

-- Passes the leaders from other realms on to the realm channel.
local function RelayLeaders()
    lastRelay = time()
    local channel = ChannelID()
    if not Sharing() or not channel then
        return
    end
    local players, myRealm = Players(), ns.MyRealm()
    for _, name in ipairs(Leaders()) do
        local e = players[name]
        local realm = name:match("%-(.+)$") or ""
        if e and realm ~= myRealm and relayHeard[name] ~= e.s then
            relayHeard[name] = e.s
            Send(Encode(e, name), "CHANNEL", channel)
        end
    end
end

-- "Refresh" in the ranking tab.
function ns.RequestRanking()
    if time() - lastRefresh < REFRESH_WAIT then
        return false
    end
    lastRefresh = time()
    ns.Broadcast(true)
    ForEachFriend(function(id)
        SendBN(id, "T|" .. PROTO)
    end)
    return true
end

----------------------------------------------------------------------
-- Tooltips
----------------------------------------------------------------------

local function TooltipValue(entry)
    local text = string.format(L["STEPS_N"], ns.Steps(entry.t or 0))
    local today = ns.TodaySteps(entry)
    if today > 0 then
        text = text .. " " .. string.format(L["TOOLTIP_TODAY"], ns.Steps(today))
    end
    return text
end

local function AddTooltipLine(tooltip, entry)
    if tooltip.stepByStepLine then
        return
    end
    tooltip.stepByStepLine = true
    tooltip:AddDoubleLine(L["TITLE"], TooltipValue(entry), 0.95, 0.84, 0.60, 1, 1, 1)
end

local function TooltipUnit(tooltip)
    if not tooltip.GetUnit then
        return nil
    end
    local ok, _, unit = pcall(tooltip.GetUnit, tooltip)
    if not ok or not unit or Secret(unit) then
        return nil
    end
    return unit
end

local function CanAsk(unit)
    if not (UnitIsConnected and UnitIsConnected(unit)) then
        return false
    end
    if UnitFactionGroup and UnitFactionGroup(unit) ~= UnitFactionGroup("player") then
        return false
    end
    -- A whisper to a realm we cannot reach prints "No player named...".
    if UnitIsSameServer then
        local ok, same = pcall(UnitIsSameServer, unit)
        if ok and same then
            return true
        end
    end
    return (UnitInParty and UnitInParty(unit)) or (UnitInRaid and UnitInRaid(unit)) or false
end

local function OnTooltipUnit(tooltip)
    if tooltip ~= GameTooltip or ns.db.tooltip == false then
        return
    end
    local unit = TooltipUnit(tooltip)
    if not unit then
        return
    end
    local okPlayer, isPlayer = pcall(UnitIsPlayer, unit)
    if not okPlayer or not isPlayer or Secret(isPlayer) then
        return
    end
    if UnitIsUnit and UnitIsUnit(unit, "player") then
        AddTooltipLine(tooltip, ns.MyStats())
        return
    end
    local name = ns.UnitFullName(unit)
    if not name then
        return
    end
    local entry = Players()[name]
    if entry then
        AddTooltipLine(tooltip, entry)
    end
    local fresh = entry and entry.via == "d" and time() - (entry.h or 0) < FRESH
    if not fresh and time() - (asked[name] or 0) > ASK_AGAIN and CanAsk(unit) then
        asked[name] = time()
        Send("Q|" .. PROTO, "WHISPER", name)
    end
end

-- An answer came in while the tooltip still shows that player.
local function UpdateOpenTooltip(name, entry)
    if not GameTooltip:IsShown() or ns.db.tooltip == false then
        return
    end
    local unit = TooltipUnit(GameTooltip)
    if unit and ns.UnitFullName(unit) == name and not GameTooltip.stepByStepLine then
        AddTooltipLine(GameTooltip, entry)
        GameTooltip:Show()
    end
end

local function HookTooltips()
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, OnTooltipUnit)
    else
        GameTooltip:HookScript("OnTooltipSetUnit", OnTooltipUnit)
    end
    GameTooltip:HookScript("OnTooltipCleared", function(self)
        self.stepByStepLine = nil
    end)
end

----------------------------------------------------------------------
-- Receiving
----------------------------------------------------------------------

local function Split(text)
    local fields = {}
    for field in (text .. "|"):gmatch("([^|]*)|") do
        fields[#fields + 1] = field
    end
    return fields
end

-- reply(text) answers the sender on the same road.
local function Handle(text, sender, kind, reply, tag)
    local fields = Split(text)
    local what = fields[1]
    if fields[2] ~= PROTO then
        return
    end
    if what == "S" then
        local e = Decode(fields, 3)
        if e then
            local entry = Store(sender, e, "d", tag)
            if entry then
                UpdateOpenTooltip(sender, entry)
                if ns.RefreshRanking then
                    ns.RefreshRanking()
                end
            end
        end
    elseif what == "R" then
        local name = FullName(fields[3])
        local e = Decode(fields, 4)
        if name and e then
            if kind == "CHANNEL" then
                -- Someone on the realm channel already passed this one on.
                relayHeard[name] = e.s
            end
            Store(name, e, "r")
            if ns.RefreshRanking then
                ns.RefreshRanking()
            end
        end
    elseif (what == "Q" or what == "T") and reply and Sharing() then
        reply(Encode(ns.MyStats()))
        if what == "T" then
            local players = Players()
            for _, name in ipairs(Leaders()) do
                if name ~= sender and players[name] then
                    reply(Encode(players[name], name))
                end
            end
        end
    end
end

local function OnAddonMessage(prefix, text, kind, sender)
    if prefix ~= PREFIX or type(text) ~= "string" or Secret(text) then
        return
    end
    local name = FullName(sender)
    if not name or ns.IsMe(name) then
        return
    end
    local reply
    if kind == "WHISPER" then
        reply = function(answer)
            Send(answer, "WHISPER", name)
        end
    end
    Handle(text, name, kind, reply)
end

local function OnBattleNetMessage(prefix, text, _, gameAccountID)
    if prefix ~= PREFIX or type(text) ~= "string" or not gameAccountID then
        return
    end
    if not bnTags[gameAccountID] then
        ForEachFriend(function() end)
    end
    local tag = bnTags[gameAccountID]
    local info = C_BattleNet and C_BattleNet.GetGameAccountInfoByID and C_BattleNet.GetGameAccountInfoByID(gameAccountID)
    local name = info and FullName(info.characterName, info.realmName)
    if not tag or not name then
        return
    end
    Handle(text, name, "BN", function(answer)
        SendBN(gameAccountID, answer)
    end, tag)
end

----------------------------------------------------------------------
-- Hidden realm channel
----------------------------------------------------------------------

local function HideChannel()
    if not NUM_CHAT_WINDOWS then
        return
    end
    local remove = ChatFrame_RemoveChannel or (ChatFrameUtil and ChatFrameUtil.RemoveChannel)
    if not remove then
        return
    end
    for i = 1, NUM_CHAT_WINDOWS do
        local chat = _G["ChatFrame" .. i]
        if chat then
            pcall(remove, chat, CHANNEL)
        end
    end
end

local function ChannelNotice(_, _, _, _, _, channelString, _, _, _, channelName)
    if channelName == CHANNEL or (type(channelString) == "string" and channelString:find(CHANNEL, 1, true)) then
        return true
    end
    return false
end

local function JoinChannel()
    if not Sharing() or not JoinTemporaryChannel or ChannelID() then
        HideChannel()
        return
    end
    pcall(JoinTemporaryChannel, CHANNEL)
    C_Timer.After(2, function()
        HideChannel()
        ns.Broadcast(true)
    end)
end

function ns.SetSharing(on)
    ns.db.share = on and true or false
    if on then
        JoinChannel()
    elseif ChannelID() and LeaveChannelByName then
        pcall(LeaveChannelByName, CHANNEL)
    end
end

----------------------------------------------------------------------
-- Start
----------------------------------------------------------------------

local function Every(seconds, fn)
    if C_Timer and C_Timer.NewTicker then
        C_Timer.NewTicker(seconds, fn)
    end
end

function ns.StartComm()
    if started then
        return
    end
    started = true
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
        C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
    elseif RegisterAddonMessagePrefix then
        RegisterAddonMessagePrefix(PREFIX)
    end
    ns.PrunePlayers()
    HookTooltips()
    if ChatFrame_AddMessageEventFilter then
        ChatFrame_AddMessageEventFilter("CHAT_MSG_CHANNEL_NOTICE", ChannelNotice)
        ChatFrame_AddMessageEventFilter("CHAT_MSG_CHANNEL_NOTICE_USER", ChannelNotice)
    end
    Every(1, Pump)
    -- Joining late keeps General and Trade on channels 1 and 2.
    C_Timer.After(20, function()
        JoinChannel()
        if Sharing() then
            ForEachFriend(function(id)
                SendBN(id, "T|" .. PROTO)
            end)
        end
    end)
    Every(60, function()
        local now = time()
        if now - lastBroadcast >= BROADCAST_EVERY then
            ns.Broadcast(false)
        end
        if now - lastRelay >= RELAY_EVERY + math.random(0, 300) then
            RelayLeaders()
        end
    end)
end

local events = CreateFrame("Frame")
events:RegisterEvent("CHAT_MSG_ADDON")
events:RegisterEvent("BN_CHAT_MSG_ADDON")
events:RegisterEvent("GROUP_ROSTER_UPDATE")
events:SetScript("OnEvent", function(_, event, ...)
    if not started then
        return
    end
    -- Messages come from other players' addons: a broken one is
    -- dropped, never shown as an error.
    if event == "CHAT_MSG_ADDON" then
        pcall(OnAddonMessage, ...)
    elseif event == "BN_CHAT_MSG_ADDON" then
        pcall(OnBattleNetMessage, ...)
    elseif event == "GROUP_ROSTER_UPDATE" then
        -- New group mates learn my numbers, at most once a minute.
        if Sharing() and time() - lastGroupBroadcast > 60 then
            local group = GroupKind()
            if group then
                lastGroupBroadcast = time()
                C_Timer.After(3, function()
                    local kind = GroupKind()
                    if kind then
                        SendMine(kind)
                    end
                end)
            end
        end
    end
end)
