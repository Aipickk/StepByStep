local _, ns = ...
local L = ns.L

----------------------------------------------------------------------
-- Look and layout
----------------------------------------------------------------------

local WIDTH, HEIGHT = 380, 620
local PAD = 14
local INNER = WIDTH - PAD * 2
local WHITE = "Interface\\Buttons\\WHITE8X8"
local LOGO = "Interface\\AddOns\\StepByStep\\Media\\Logo"
local CHART_DAYS = 14

ns.OPTIONS = {
    logo = LOGO,
    angle = 135,
    checks = {
        { "OPT_COUNTER", function() return ns.db.showCounter end, function(v) ns.SetCounterShown(v, true) end },
        { "OPT_LOCK", function() return ns.db.lockCounter end, function(v) ns.db.lockCounter = v end },
        { "OPT_TOAST", function() return ns.db.toast end, function(v) ns.db.toast = v end },
        { "OPT_CHAT", function() return ns.db.chat end, function(v) ns.db.chat = v end },
        { "OPT_SOUND", function() return ns.db.sound end, function(v) ns.db.sound = v end },
        { "OPT_MILES", function() return ns.db.miles end, function(v) ns.db.miles = v; ns.Refresh() end },
        { "OPT_SHARE", function() return ns.db.share ~= false end, function(v) ns.SetSharing(v); ns.Refresh() end },
        { "OPT_TOOLTIP", function() return ns.db.tooltip ~= false end, function(v) ns.db.tooltip = v end },
        { "OPT_TRAIL", function() return ns.db.showTrail ~= false end, function(v) ns.SetTrailShown(v) end },
        { "OPT_MINITRAIL", function() return ns.db.showMinimapTrail ~= false end, function(v) ns.SetMinimapTrailShown(v) end },
    },
    steppers = {
        { "OPT_GOAL", function() return string.format(L["STEPS_N"], ns.Steps(ns.db.goal)) end,
          function(dir)
              ns.db.goal = math.min(50000, math.max(1000, (ns.db.goal or ns.DEFAULT_GOAL) + dir * 1000))
              ns.Refresh()
          end },
    },
}

-- Trail palette: dark forest with leaf green and sand accents.
local C = {
    bg         = { 0.050, 0.070, 0.060, 0.97 },
    border     = { 0.42, 0.66, 0.40, 1 },
    header     = { 0.070, 0.100, 0.085, 1 },
    card       = { 0.070, 0.095, 0.082, 0.92 },
    cardBorder = { 0.20, 0.28, 0.23, 1 },
    sand       = { 0.95, 0.84, 0.60 },
    text       = { 0.92, 0.94, 0.92 },
    muted      = { 0.62, 0.70, 0.65 },
    green      = { 0.45, 0.85, 0.45 },
    goalBar    = { 0.40, 0.75, 0.42 },
    goalDone   = { 0.95, 0.80, 0.35 },
    barBg      = { 0, 0, 0, 0.5 },
    tabOn      = { 0.13, 0.19, 0.15, 1 },
    tabOff     = { 0.06, 0.085, 0.072, 1 },
}
for key, value in pairs(ns.THEME.colors) do
    C[key] = value
end

local frame, counter, toast
local ui = { pages = {} }

----------------------------------------------------------------------
-- Building blocks
----------------------------------------------------------------------

local function Paint(f, bg, border)
    f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    f:SetBackdropColor(unpack(bg))
    f:SetBackdropBorderColor(unpack(border or bg))
end

local function Box(parent, bg, border)
    local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    Paint(f, bg, border)
    return f
end

local function Text(parent, font, color, wrapWidth)
    local t = parent:CreateFontString(nil, "OVERLAY", font)
    ns.ThemeFont(t, font)
    t:SetJustifyH("LEFT")
    t:SetTextColor(unpack(color or C.text))
    if wrapWidth then
        t:SetWidth(wrapWidth)
        t:SetWordWrap(true)
    else
        t:SetWordWrap(false)
    end
    return t
end

local function Bar(parent, height, color)
    local bar = CreateFrame("StatusBar", nil, parent)
    bar:SetHeight(height)
    bar:SetStatusBarTexture(WHITE)
    bar:SetStatusBarColor(unpack(color))
    bar:SetMinMaxValues(0, 1)
    local bg = bar:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(unpack(C.barBg))
    return bar
end

local function FlatButton(parent, width, height, label)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(width, height)
    Paint(b, C.tabOff, C.cardBorder)
    b.label = Text(b, "GameFontNormal", C.sand)
    b.label:SetPoint("CENTER")
    b.label:SetText(label)
    b:SetScript("OnEnter", function(self) self:SetBackdropColor(unpack(C.tabOn)) end)
    b:SetScript("OnLeave", function(self)
        if not self.selected then
            self:SetBackdropColor(unpack(C.tabOff))
        end
    end)
    return b
end

-- A "label ........ value" line.
local function StatLine(parent, width)
    local row = CreateFrame("Frame", nil, parent)
    row:SetSize(width, 18)
    row.label = Text(row, "GameFontHighlight", C.muted)
    row.label:SetPoint("LEFT", 0, 0)
    row.value = Text(row, "GameFontHighlight", C.text)
    row.value:SetPoint("RIGHT", 0, 0)
    row.value:SetJustifyH("RIGHT")
    return row
end

local function Card(parent, title, lines)
    local card = Box(parent, C.card, C.cardBorder)
    card:SetWidth(INNER)
    card.title = Text(card, "GameFontNormal", C.sand)
    card.title:SetPoint("TOPLEFT", 10, -8)
    card.title:SetText(title)
    card.lines = {}
    local last = card.title
    for i = 1, lines do
        local line = StatLine(card, INNER - 20)
        line:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, i == 1 and -6 or -2)
        card.lines[i] = line
        last = line
    end
    card:SetHeight(8 + 14 + 6 + lines * 20 + 6)
    return card
end

local function FormatDate(key, short)
    local y, m, d = key:match("(%d+)-(%d+)-(%d+)")
    if not y then
        return key
    end
    local a, b = tonumber(m), tonumber(d)
    if L["DATE_DAY_FIRST"] == "yes" then
        a, b = b, a
    end
    if short then
        return a .. "/" .. b
    end
    return a .. "/" .. b .. "/" .. y
end
ns.FormatDate = FormatDate

----------------------------------------------------------------------
-- Window position
----------------------------------------------------------------------

local function SavePosition(f, key)
    local left, top = f:GetLeft(), f:GetTop()
    if left and top then
        ns.db[key] = { "TOPLEFT", "BOTTOMLEFT", left, top }
    else
        local point, _, relativePoint, x, y = f:GetPoint()
        ns.db[key] = { point, relativePoint, x, y }
    end
end

local function RestorePosition(f, key, point, x, y)
    f:ClearAllPoints()
    local pos = ns.db[key]
    if pos then
        f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else
        f:SetPoint(point, UIParent, point, x, y)
    end
end

function ns.ResetPosition()
    ns.db.position = nil
    ns.db.counterPosition = nil
    if frame then
        RestorePosition(frame, "position", "CENTER", 0, 40)
    end
    if counter then
        RestorePosition(counter, "counterPosition", "TOP", 0, -24)
    end
end

----------------------------------------------------------------------
-- Window shell
----------------------------------------------------------------------

local TABBAR = 50
local SHAPES = "Interface\\AddOns\\StepByStep\\Media\\Shapes\\"
local TAB_ICONS = {
    today = "Interface\\Icons\\Ability_Rogue_Sprint",
    history = "Interface\\Icons\\INV_Misc_Book_09",
    badges = "Interface\\Icons\\INV_Misc_Ribbon_01",
    rank = "Interface\\Icons\\INV_Misc_Head_Dragon_01",
}

local function BuildShell()
    frame = CreateFrame("Frame", "StepByStepFrame", UIParent, "BackdropTemplate")
    frame:SetSize(WIDTH, HEIGHT)
    frame:SetFrameStrata("HIGH")
    frame:SetClampedToScreen(true)
    Paint(frame, C.bg, C.border)
    ns.ThemeDecorate(frame)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SavePosition(self, "position")
    end)
    frame:Hide()
    RestorePosition(frame, "position", "CENTER", 0, 40)
    tinsert(UISpecialFrames, "StepByStepFrame")

    local header = Box(frame, C.header, C.header)
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    header:SetHeight(58)
    local line = header:CreateTexture(nil, "ARTWORK")
    line:SetPoint("BOTTOMLEFT")
    line:SetPoint("BOTTOMRIGHT")
    line:SetHeight(1)
    line:SetColorTexture(unpack(C.border))

    local title = Text(header, "GameFontNormalLarge", C.sand)
    title:SetPoint("TOPLEFT", 18, -14)
    title:SetText(L["TITLE"])
    local subtitle = Text(header, "GameFontHighlightSmall", C.muted)
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
    subtitle:SetText(L["SUBTITLE"])

    local close = CreateFrame("Button", nil, header, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -6, -6)
    close:SetScale(0.85)
    close:SetScript("OnClick", function()
        ns.HideWindow()
    end)

    -- Tab bar along the bottom, icon over label.
    local barFrame = CreateFrame("Frame", nil, frame)
    barFrame:SetPoint("BOTTOMLEFT", 2, 2)
    barFrame:SetPoint("BOTTOMRIGHT", -2, 2)
    barFrame:SetHeight(TABBAR)
    local barBg = barFrame:CreateTexture(nil, "BACKGROUND")
    barBg:SetAllPoints()
    barBg:SetColorTexture(0, 0, 0, 0.28)
    local barLine = barFrame:CreateTexture(nil, "BORDER")
    barLine:SetPoint("TOPLEFT")
    barLine:SetPoint("TOPRIGHT")
    barLine:SetHeight(1)
    barLine:SetColorTexture(unpack(C.border))

    ui.tabs = {}
    local order = { "today", "history", "badges", "rank" }
    local labels = { today = L["TAB_TODAY"], history = L["TAB_HISTORY"], badges = L["TAB_BADGES"], rank = L["TAB_RANK"] }
    local tabWidth = (WIDTH - 4) / #order
    for i, key in ipairs(order) do
        local tab = CreateFrame("Button", nil, barFrame)
        tab:SetSize(tabWidth, TABBAR)
        tab:SetPoint("TOPLEFT", (i - 1) * tabWidth, 0)
        tab.key = key
        tab.hover = tab:CreateTexture(nil, "BACKGROUND", nil, 1)
        tab.hover:SetAllPoints()
        tab.hover:SetColorTexture(1, 1, 1, 0.05)
        tab.hover:Hide()
        tab.underline = tab:CreateTexture(nil, "OVERLAY")
        tab.underline:SetPoint("TOPLEFT", 10, 0)
        tab.underline:SetPoint("TOPRIGHT", -10, 0)
        tab.underline:SetHeight(2)
        tab.underline:SetColorTexture(unpack(C.sand))
        tab.icon = tab:CreateTexture(nil, "ARTWORK")
        tab.icon:SetSize(20, 20)
        tab.icon:SetPoint("TOP", 0, -8)
        tab.icon:SetTexture(TAB_ICONS[key])
        tab.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        tab.label = Text(tab, "GameFontHighlightSmall", C.muted)
        tab.label:SetPoint("TOP", tab.icon, "BOTTOM", 0, -3)
        tab.label:SetJustifyH("CENTER")
        tab.label:SetText(labels[key])
        tab:SetScript("OnClick", function(self)
            ns.SelectTab(self.key)
        end)
        tab:SetScript("OnEnter", function(self) self.hover:Show() end)
        tab:SetScript("OnLeave", function(self) self.hover:Hide() end)
        ui.tabs[key] = tab
    end

    ui.body = CreateFrame("Frame", nil, frame)
    ui.body:SetPoint("TOPLEFT", header, "BOTTOMLEFT", PAD - 1, -12)
    ui.body:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -PAD, TABBAR + 10)
end

----------------------------------------------------------------------
-- Today page
----------------------------------------------------------------------

local DIAL_DOTS = 48
local DIAL_RADIUS = 84
local PAGE_W = INNER - 10

-- "label .......... value" with a dotted leader.
local function LeaderLine(parent, width)
    local row = CreateFrame("Frame", nil, parent)
    row:SetSize(width, 18)
    row.label = Text(row, "GameFontHighlight", C.text)
    row.label:SetPoint("LEFT", 0, 0)
    row.value = Text(row, "GameFontHighlight", C.text)
    row.value:SetPoint("RIGHT", 0, 0)
    row.value:SetJustifyH("RIGHT")
    row.dots = row:CreateTexture(nil, "ARTWORK")
    row.dots:SetTexture(SHAPES .. "Dots", "REPEAT", "CLAMP")
    row.dots:SetHorizTile(true)
    row.dots:SetHeight(4)
    row.dots:SetVertexColor(C.muted[1], C.muted[2], C.muted[3], 0.6)
    row.dots:SetPoint("BOTTOMLEFT", row.label, "BOTTOMRIGHT", 6, 2)
    row.dots:SetPoint("BOTTOMRIGHT", row.value, "BOTTOMLEFT", -6, 2)
    return row
end

local MODE_COLORS = {
    run = C.sand, walk = { 0.44, 0.62, 0.85, 1 }, swim = { 0.35, 0.80, 0.85, 1 }, mount = { 0.56, 0.89, 0.69, 1 },
    taxi = { 0.75, 0.62, 0.95, 1 }, ghost = { 0.85, 0.88, 0.95, 1 }, other = { 0.40, 0.46, 0.56, 1 },
}
local MODE_ORDER = { "run", "walk", "swim", "mount", "taxi", "ghost", "other" }

local function BuildTodayPage()
    local page = CreateFrame("Frame", nil, ui.body)
    page:SetAllPoints()

    local scroll = CreateFrame("ScrollFrame", nil, page)
    scroll:SetPoint("TOPLEFT", 0, 0)
    scroll:SetPoint("BOTTOMRIGHT", 0, 0)
    scroll:EnableMouseWheel(true)
    local c = CreateFrame("Frame", nil, scroll)
    c:SetSize(PAGE_W, 800)
    scroll:SetScrollChild(c)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local max = math.max(0, c:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.max(0, math.min(max, self:GetVerticalScroll() - delta * 40)))
        page.thumbUpdate()
    end)
    page.scroll, page.child = scroll, c
    local thumb = page:CreateTexture(nil, "OVERLAY")
    thumb:SetWidth(3)
    thumb:SetColorTexture(unpack(C.sand))
    page.thumbUpdate = function()
        local visible, total = scroll:GetHeight(), c:GetHeight()
        if not visible or total <= visible then
            thumb:Hide()
            return
        end
        local h = math.max(24, visible * visible / total)
        local off = (visible - h) * (scroll:GetVerticalScroll() / (total - visible))
        thumb:SetHeight(h)
        thumb:ClearAllPoints()
        thumb:SetPoint("TOPRIGHT", page, "TOPRIGHT", 4, -off)
        thumb:Show()
    end

    -- The dial: dots around the count, lit up to the goal.
    local dial = CreateFrame("Frame", nil, c)
    dial:SetSize(DIAL_RADIUS * 2 + 16, DIAL_RADIUS * 2 + 16)
    dial:SetPoint("TOP", 0, -2)
    page.dots = {}
    for i = 1, DIAL_DOTS do
        local a = math.pi / 2 - (i - 1) * 2 * math.pi / DIAL_DOTS
        local dot = dial:CreateTexture(nil, "ARTWORK")
        dot:SetTexture(SHAPES .. "Disc")
        dot:SetSize(7, 7)
        dot:SetPoint("CENTER", dial, "CENTER", math.cos(a) * DIAL_RADIUS, math.sin(a) * DIAL_RADIUS)
        page.dots[i] = dot
    end
    local glow = dial:CreateTexture(nil, "BACKGROUND")
    glow:SetTexture(SHAPES .. "Glow")
    glow:SetSize(DIAL_RADIUS * 2, DIAL_RADIUS * 2)
    glow:SetPoint("CENTER")
    glow:SetVertexColor(C.sand[1], C.sand[2], C.sand[3], 0.12)
    page.dialTag = Text(dial, "GameFontHighlightSmall", C.muted)
    page.dialTag:SetPoint("CENTER", 0, 34)
    page.dialTag:SetText(L["DIAL_TODAY"])
    page.big = Text(dial, "GameFontNormalHuge", C.text)
    page.big:SetPoint("CENTER", 0, 8)
    page.big:SetJustifyH("CENTER")
    page.bigLabel = Text(dial, "GameFontHighlightSmall", C.muted)
    page.bigLabel:SetPoint("CENTER", 0, -20)
    page.pct = Text(dial, "GameFontNormal", C.sand)
    page.pct:SetPoint("CENTER", 0, -38)
    dial:EnableMouse(true)
    dial:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(page.goalLine or "", 1, 1, 1, true)
        GameTooltip:AddLine(page.streakLine or "", C.sand[1], C.sand[2], C.sand[3], true)
        GameTooltip:Show()
    end)
    dial:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- Three figures under the dial.
    page.figures = {}
    local third = PAGE_W / 3
    for i = 1, 3 do
        local f = CreateFrame("Frame", nil, c)
        f:SetSize(third, 40)
        f:SetPoint("TOPLEFT", dial, "BOTTOM", -PAGE_W / 2 + (i - 1) * third, -4)
        f.value = Text(f, "GameFontHighlightLarge", C.text)
        f.value:SetPoint("TOP", 0, 0)
        f.value:SetJustifyH("CENTER")
        f.label = Text(f, "GameFontHighlightSmall", C.muted)
        f.label:SetPoint("TOP", f.value, "BOTTOM", 0, -3)
        f.label:SetJustifyH("CENTER")
        if i > 1 then
            local sep = f:CreateTexture(nil, "ARTWORK")
            sep:SetColorTexture(C.border[1], C.border[2], C.border[3], 0.35)
            sep:SetSize(1, 30)
            sep:SetPoint("LEFT", 0, -2)
        end
        page.figures[i] = f
    end

    -- Where you are.
    local zone = Box(c, { 0, 0, 0, 0 }, { C.border[1], C.border[2], C.border[3], 0.4 })
    zone:SetSize(PAGE_W, 30)
    zone:SetPoint("TOPLEFT", 0, -(DIAL_RADIUS * 2 + 16) - 56)
    zone.label = Text(zone, "GameFontHighlightSmall", C.muted)
    zone.label:SetPoint("LEFT", 10, 0)
    zone.label:SetText(L["ZONE_HERE"])
    zone.value = Text(zone, "GameFontHighlightSmall", C.text)
    zone.value:SetPoint("RIGHT", -10, 0)
    zone.value:SetJustifyH("RIGHT")
    page.zone = zone

    -- The day's log.
    page.logDate = Text(c, "GameFontNormalLarge", C.sand)
    page.logDate:SetPoint("TOPLEFT", zone, "BOTTOMLEFT", 0, -18)
    page.logSub = Text(c, "GameFontHighlightSmall", C.muted)
    page.logSub:SetPoint("TOPLEFT", page.logDate, "BOTTOMLEFT", 0, -3)
    page.logSub:SetText(L["LOG_SUB"])

    page.lines = {}
    local last = page.logSub
    for i = 1, 9 do
        local line = LeaderLine(c, PAGE_W)
        line:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, i == 1 and -10 or -4)
        page.lines[i] = line
        last = line
    end

    page.modeTitle = Text(c, "GameFontHighlightSmall", C.muted)
    page.modeTitle:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -14)
    page.modeTitle:SetText(L["MODES_TITLE"])
    local track = c:CreateTexture(nil, "BACKGROUND")
    track:SetColorTexture(0, 0, 0, 0.4)
    track:SetSize(PAGE_W, 10)
    track:SetPoint("TOPLEFT", page.modeTitle, "BOTTOMLEFT", 0, -6)
    page.modeTrack = track
    page.modeParts = {}
    page.modeKeys = {}
    for i, key in ipairs(MODE_ORDER) do
        local part = c:CreateTexture(nil, "ARTWORK")
        part:SetColorTexture(unpack(MODE_COLORS[key]))
        part:SetHeight(10)
        page.modeParts[key] = part
        local k = c:CreateTexture(nil, "ARTWORK")
        k:SetTexture(SHAPES .. "Disc")
        k:SetVertexColor(unpack(MODE_COLORS[key]))
        k:SetSize(8, 8)
        local col, line = (i - 1) % 3, math.floor((i - 1) / 3)
        k:SetPoint("TOPLEFT", track, "BOTTOMLEFT", col * (PAGE_W / 3), -8 - line * 16)
        local label = Text(c, "GameFontHighlightSmall", C.muted)
        label:SetPoint("LEFT", k, "RIGHT", 4, 0)
        label:SetText(rawget(L, "LEGEND_" .. string.upper(key)) or L["MODE_" .. string.upper(key)])
        page.modeKeys[key] = label
    end

    page.zonesTitle = Text(c, "GameFontNormal", C.sand)
    page.zonesTitle:SetPoint("TOPLEFT", track, "BOTTOMLEFT", 0, -62)
    page.zonesTitle:SetText(L["ZONES_TITLE"])
    page.zones = {}
    last = page.zonesTitle
    for i = 1, 3 do
        local line = LeaderLine(c, PAGE_W)
        line:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, i == 1 and -6 or -3)
        page.zones[i] = line
        last = line
    end

    page.session = Text(c, "GameFontHighlightSmall", C.muted, PAGE_W)
    page.session:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -14)
    page.credit = Text(c, "GameFontDisableSmall", C.muted, PAGE_W)
    page.credit:SetPoint("TOPLEFT", page.session, "BOTTOMLEFT", 0, -10)
    page.credit:SetText(L["FOOTER"])
    return page
end

local function SetLine(line, label, value)
    line.label:SetText(label)
    line.value:SetText(value)
end

local function ZoneName(mapID)
    local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
    local name = info and info.name
    -- Some zone names come from the game as "Name (English name)": keep
    -- the player's language only.
    if type(name) == "string" then
        local locale = GetLocale and GetLocale() or "enUS"
        if locale ~= "enUS" and locale ~= "enGB" then
            local base, inner = name:match("^(.-)%s*%(([%a%s'%-]+)%)$")
            if base and base ~= "" and inner and not inner:find("[\128-\255]") then
                name = base
            end
        end
        if locale == "frFR" and name == "Thunder Bluff" then
            name = "Les Pitons-du-Tonnerre"
        end
    end
    return name or tostring(mapID)
end

local function RefreshTodayPage(page)
    local today = ns.Today()
    local goal = ns.db.goal or ns.DEFAULT_GOAL
    local ratio = math.min(1, today.steps / goal)

    page.big:SetText(ns.Steps(today.steps))
    page.bigLabel:SetText(string.format(L["DIAL_OF"], ns.Steps(goal)))
    page.pct:SetText(today.goal and L["DIAL_DONE"] or (math.floor(ratio * 100) .. " %"))
    local lit = today.goal and DIAL_DOTS or math.floor(ratio * DIAL_DOTS + 0.5)
    for i, dot in ipairs(page.dots) do
        if i <= lit then
            local col = today.goal and C.goalDone or C.sand
            dot:SetVertexColor(col[1], col[2], col[3], 1)
        else
            dot:SetVertexColor(C.cardBorder[1], C.cardBorder[2], C.cardBorder[3], 1)
        end
    end
    if today.goal then
        page.goalLine = string.format(L["GOAL_DONE_BAR"], ns.Steps(goal))
    else
        page.goalLine = string.format(L["GOAL_BAR"], ns.Steps(today.steps), ns.Steps(goal), math.floor(ratio * 100))
    end
    local streak = ns.Streak()
    page.streakLine = streak > 0 and string.format(L["STREAK"], streak) or L["STREAK_NONE"]

    local f = page.figures
    f[1].value:SetText(ns.Distance(ns.FootYards(today)))
    f[1].label:SetText(L["FIG_FOOT"])
    f[2].value:SetText(ns.Steps(today.jumps))
    f[2].label:SetText(L["JUMPS"])
    f[3].value:SetText(string.format(L["FIG_STREAK_N"], streak))
    f[3].label:SetText(L["FIG_STREAK"])

    local mapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if mapID then
        page.zone.value:SetText(ZoneName(mapID) .. "  ·  " ..
            string.format(L["STEPS_N"], ns.Steps(ns.char.zones[mapID] or 0)))
    else
        page.zone.value:SetText("-")
    end

    page.logDate:SetText(FormatDate(ns.DayKey(0)))
    local l = page.lines
    SetLine(l[1], L["STEPS_TODAY"], ns.Steps(today.steps))
    SetLine(l[2], L["FOOT_DISTANCE"], ns.Distance(ns.FootYards(today)))
    SetLine(l[3], L["FOOT_TIME"], ns.Duration(today.time))
    SetLine(l[4], L["MODE_WALK"] .. " / " .. L["MODE_RUN"], ns.Distance(today.walk) .. " / " .. ns.Distance(today.run))
    SetLine(l[5], L["MODE_GHOST"], ns.Distance(today.ghost))
    SetLine(l[6], L["MODE_SWIM"], ns.Distance(today.swim))
    SetLine(l[7], L["MODE_MOUNT"], ns.Distance(today.mount))
    SetLine(l[8], L["MODE_TAXI"], ns.Distance(today.taxi))
    SetLine(l[9], L["MODE_OTHER"], ns.Distance(today.other))

    -- How the day's distance splits between ways of moving.
    local amounts = {
        run = today.run or 0, walk = today.walk or 0, swim = today.swim or 0, mount = today.mount or 0,
        taxi = today.taxi or 0, ghost = today.ghost or 0, other = today.other or 0,
    }
    local total = 0
    for _, v in pairs(amounts) do
        total = total + v
    end
    local x = 0
    for _, key in ipairs(MODE_ORDER) do
        local part = page.modeParts[key]
        local w = total > 0 and PAGE_W * amounts[key] / total or 0
        part:ClearAllPoints()
        part:SetPoint("TOPLEFT", page.modeTrack, "TOPLEFT", x, 0)
        part:SetWidth(math.max(0.001, w))
        part:SetShown(w >= 1)
        x = x + w
    end

    local list = {}
    for id, steps in pairs(ns.char.zones) do
        list[#list + 1] = { id = id, steps = steps }
    end
    table.sort(list, function(a, b) return a.steps > b.steps end)
    for i, line in ipairs(page.zones) do
        local entry = list[i]
        if entry then
            SetLine(line, i .. ". " .. ZoneName(entry.id), ns.Steps(entry.steps))
            line.dots:Show()
            line:Show()
        elseif i == 1 then
            SetLine(line, L["ZONES_NONE"], "")
            line.dots:Hide()
            line:Show()
        else
            line:Hide()
        end
    end

    local s = ns.session
    page.session:SetText(string.format(L["SESSION_LINE"], ns.Steps(s.steps), ns.Distance(ns.FootYards(s)),
        ns.Steps(s.jumps)))

    -- Height of the scrolling log.
    local top = page.child:GetTop()
    local bottom = page.credit:GetBottom()
    if top and bottom and top > bottom then
        page.child:SetHeight(top - bottom + 8)
    else
        page.child:SetHeight(760)
    end
    page.thumbUpdate()
end

----------------------------------------------------------------------
-- History page
----------------------------------------------------------------------

local CHART_HEIGHT = 100

local function BuildHistoryPage()
    local page = CreateFrame("Frame", nil, ui.body)
    page:SetAllPoints()

    page.chartTitle = Text(page, "GameFontNormal", C.sand)
    page.chartTitle:SetPoint("TOPLEFT", 0, -2)
    page.chartTitle:SetText(string.format(L["CHART_TITLE"], CHART_DAYS))

    local chart = Box(page, C.card, C.cardBorder)
    chart:SetPoint("TOPLEFT", page.chartTitle, "BOTTOMLEFT", 0, -6)
    chart:SetSize(INNER, CHART_HEIGHT + 28)
    page.chart = chart

    page.goalLine = chart:CreateTexture(nil, "ARTWORK")
    page.goalLine:SetColorTexture(C.goalDone[1], C.goalDone[2], C.goalDone[3], 0.55)
    page.goalLine:SetHeight(1)

    page.bars = {}
    local slot = (INNER - 16) / CHART_DAYS
    for i = 1, CHART_DAYS do
        local holder = CreateFrame("Frame", nil, chart)
        holder:SetSize(slot, CHART_HEIGHT)
        holder:SetPoint("BOTTOMLEFT", 8 + (i - 1) * slot, 20)
        holder:EnableMouse(true)
        local bar = holder:CreateTexture(nil, "ARTWORK")
        bar:SetPoint("BOTTOM")
        bar:SetWidth(slot - 4)
        bar:SetColorTexture(unpack(C.goalBar))
        holder.bar = bar
        holder.label = Text(chart, "GameFontDisableSmall", C.muted)
        holder.label:SetPoint("TOP", holder, "BOTTOM", 0, -3)
        holder:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine(FormatDate(self.key))
            local r = self.record
            GameTooltip:AddLine(string.format(L["STEPS_N"], ns.Steps(r and r.steps or 0)), 1, 1, 1)
            GameTooltip:AddLine(ns.Distance(r and ns.FootYards(r) or 0), 0.8, 0.8, 0.8)
            if r and r.goal then
                GameTooltip:AddLine(L["GOAL_REACHED"], C.goalDone[1], C.goalDone[2], C.goalDone[3])
            end
            GameTooltip:Show()
        end)
        holder:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)
        page.bars[i] = holder
    end

    page.stats = Card(page, L["CARD_RECORDS"], 6)
    page.stats:SetPoint("TOPLEFT", chart, "BOTTOMLEFT", 0, -10)

    page.zonesTitle = Text(page, "GameFontNormal", C.sand)
    page.zonesTitle:SetPoint("TOPLEFT", page.stats, "BOTTOMLEFT", 0, -10)
    page.zonesTitle:SetText(L["ZONES_TITLE"])
    page.zones = {}
    local last = page.zonesTitle
    for i = 1, 3 do
        local line = StatLine(page, INNER)
        line:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, i == 1 and -4 or -2)
        page.zones[i] = line
        last = line
    end
    return page
end

local function RefreshHistoryPage(page)
    local goal = ns.db.goal or ns.DEFAULT_GOAL
    local top = goal
    local records = {}
    for i = 1, CHART_DAYS do
        local daysAgo = CHART_DAYS - i
        local record = ns.Day(daysAgo)
        records[i] = record
        if record and record.steps > top then
            top = record.steps
        end
    end
    for i, holder in ipairs(page.bars) do
        local record = records[i]
        local steps = record and record.steps or 0
        holder.key = ns.DayKey(CHART_DAYS - i)
        holder.record = record
        holder.bar:SetHeight(math.max(1, CHART_HEIGHT * steps / top))
        holder.bar:SetColorTexture(unpack(record and record.goal and C.goalDone or C.goalBar))
        local _, m, d = holder.key:match("(%d+)-(%d+)-(%d+)")
        holder.label:SetText((i % 2 == 0) and tostring(tonumber(d)) or "")
    end
    page.goalLine:ClearAllPoints()
    page.goalLine:SetPoint("BOTTOMLEFT", page.chart, "BOTTOMLEFT", 8, 20 + CHART_HEIGHT * goal / top)
    page.goalLine:SetPoint("RIGHT", page.chart, "RIGHT", -8, 0)

    local total = ns.char.total
    local best, bestKey = ns.BestDay()
    local week, weekDays = 0, 0
    for i = 0, 6 do
        local r = ns.Day(i)
        week = week + (r and r.steps or 0)
        weekDays = weekDays + 1
    end
    local accountSteps, accountFoot, chars = ns.AccountTotal()
    local l = page.stats.lines
    SetLine(l[1], L["BEST_DAY"], bestKey and (string.format(L["STEPS_N"], ns.Steps(best)) .. " (" ..
        FormatDate(bestKey, true) .. ")") or "-")
    SetLine(l[2], L["WEEK_AVERAGE"], string.format(L["STEPS_N"], ns.Steps(week / weekDays)))
    SetLine(l[3], L["GOAL_DAYS_LINE"], ns.Steps(ns.char.goalDays))
    SetLine(l[4], L["CHAR_TOTAL"], string.format(L["STEPS_N"], ns.Steps(total.steps)) .. ", " ..
        ns.Distance(ns.FootYards(total)))
    SetLine(l[5], L["CHAR_TIME_JUMPS"], ns.Duration(total.time) .. ", " ..
        string.format(L["JUMPS_N"], ns.Steps(total.jumps)))
    SetLine(l[6], string.format(L["ACCOUNT_TOTAL"], chars), string.format(L["STEPS_N"], ns.Steps(accountSteps))
        .. ", " .. ns.Distance(accountFoot))

    page.zonesTitle:SetText(L["ZONES_TITLE"] .. "  ·  " .. string.format(L["ZONES_EXPLORED"], ns.ZonesExplored()))
    local list = {}
    for mapID, steps in pairs(ns.char.zones) do
        list[#list + 1] = { id = mapID, steps = steps }
    end
    table.sort(list, function(a, b) return a.steps > b.steps end)
    for i, line in ipairs(page.zones) do
        local entry = list[i]
        if entry then
            SetLine(line, ZoneName(entry.id), string.format(L["STEPS_N"], ns.Steps(entry.steps)))
            line:Show()
        elseif i == 1 then
            SetLine(line, L["ZONES_NONE"], "")
            line:Show()
        else
            line:Hide()
        end
    end
end

----------------------------------------------------------------------
-- Badges page
----------------------------------------------------------------------

local BADGE_ROW = 40

local function BuildBadgesPage()
    local page = CreateFrame("Frame", nil, ui.body)
    page:SetAllPoints()

    page.count = Text(page, "GameFontNormal", C.sand)
    page.count:SetPoint("TOPLEFT", 0, -2)

    local scroll = CreateFrame("ScrollFrame", nil, page)
    scroll:SetPoint("TOPLEFT", page.count, "BOTTOMLEFT", 0, -6)
    scroll:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -6, 14)
    scroll:EnableMouseWheel(true)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(INNER - 8, #ns.BADGES * BADGE_ROW)
    scroll:SetScrollChild(content)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local max = math.max(0, content:GetHeight() - self:GetHeight())
        local value = math.min(max, math.max(0, self:GetVerticalScroll() - delta * BADGE_ROW * 2))
        self:SetVerticalScroll(value)
    end)
    page.scroll = scroll

    page.rows = {}
    for i, badge in ipairs(ns.BADGES) do
        local row = CreateFrame("Frame", nil, content)
        row:SetSize(INNER - 8, BADGE_ROW - 4)
        row:SetPoint("TOPLEFT", 0, -(i - 1) * BADGE_ROW)
        local bg = row:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(unpack(C.card))
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(30, 30)
        row.icon:SetPoint("LEFT", 4, 0)
        row.icon:SetTexture(badge.icon)
        row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        row.name = Text(row, "GameFontHighlight", C.text)
        row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 8, -1)
        row.state = Text(row, "GameFontHighlightSmall", C.muted)
        row.state:SetPoint("TOPRIGHT", -6, -4)
        row.state:SetJustifyH("RIGHT")
        row.goal = Text(row, "GameFontDisableSmall", C.muted)
        row.goal:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 8, 1)
        row.goal:SetPoint("RIGHT", row, "RIGHT", -96, 0)
        row.bar = Bar(row, 4, C.goalBar)
        row.bar:SetPoint("BOTTOMRIGHT", -6, 5)
        row.bar:SetWidth(84)
        row.badge = badge
        page.rows[i] = row
    end
    return page
end

local function RefreshBadgesPage(page)
    local earned, count = ns.char.badges, 0
    for _, row in ipairs(page.rows) do
        local badge = row.badge
        local date = earned[badge.key]
        row.name:SetText(ns.BadgeName(badge))
        row.goal:SetText(ns.BadgeGoalText(badge))
        if date then
            count = count + 1
            row.icon:SetDesaturated(false)
            row.icon:SetAlpha(1)
            row.name:SetTextColor(unpack(C.sand))
            row.state:SetText(FormatDate(date))
            row.state:SetTextColor(unpack(C.green))
            row.bar:Hide()
        else
            row.icon:SetDesaturated(true)
            row.icon:SetAlpha(0.6)
            row.name:SetTextColor(unpack(C.text))
            local progress = ns.BadgeProgress(badge)
            local ratio = math.min(1, progress / badge.value)
            if badge.kind == "zones" then
                row.state:SetText(math.min(progress, badge.value) .. " / " .. badge.value)
            else
                row.state:SetText(math.floor(ratio * 100) .. " %")
            end
            row.state:SetTextColor(unpack(C.muted))
            row.bar:SetValue(ratio)
            row.bar:Show()
        end
    end
    page.count:SetText(string.format(L["BADGES_COUNT"], count, #ns.BADGES))
end

----------------------------------------------------------------------
-- Ranking page
----------------------------------------------------------------------

local RANK_ROW = 20
local RANK_MAX = 100

local function Choose(buttons, key)
    for k, b in pairs(buttons) do
        b.selected = (k == key)
        b:SetBackdropColor(unpack(b.selected and C.tabOn or C.tabOff))
        b:SetBackdropBorderColor(unpack(b.selected and C.border or C.cardBorder))
    end
end

local function Ordinal(n)
    if L["ORDINAL_FR"] == "yes" then
        return n == 1 and "1er" or (n .. "e")
    end
    local last2, last = n % 100, n % 10
    if last2 >= 11 and last2 <= 13 then
        return n .. "th"
    end
    return n .. (last == 1 and "st" or last == 2 and "nd" or last == 3 and "rd" or "th")
end
ns.Ordinal = Ordinal

local function BuildRankPage()
    local page = CreateFrame("Frame", nil, ui.body)
    page:SetAllPoints()

    local half = (INNER - 6) / 2
    page.scope = {}
    for i, key in ipairs({ "world", "friends" }) do
        local b = FlatButton(page, half, 24, key == "world" and L["RANK_WORLD"] or L["RANK_FRIENDS"])
        b:SetPoint("TOPLEFT", (i - 1) * (half + 6), 0)
        b:SetScript("OnClick", function()
            ns.db.rankScope = key
            ns.RefreshRanking(true)
        end)
        page.scope[key] = b
    end

    page.metric = {}
    for i, key in ipairs({ "total", "today" }) do
        local b = FlatButton(page, 104, 20, key == "total" and L["RANK_TOTAL"] or L["RANK_TODAY"])
        b.label:SetFontObject("GameFontNormalSmall")
        ns.ThemeFont(b.label, "GameFontNormalSmall")
        b:SetPoint("TOPLEFT", (i - 1) * 110, -30)
        b:SetScript("OnClick", function()
            ns.db.rankMetric = key
            ns.RefreshRanking(true)
        end)
        page.metric[key] = b
    end

    page.refresh = FlatButton(page, 104, 20, L["RANK_REFRESH"])
    page.refresh.label:SetFontObject("GameFontNormalSmall")
    ns.ThemeFont(page.refresh.label, "GameFontNormalSmall")
    page.refresh:SetPoint("TOPRIGHT", 0, -30)
    page.refresh:SetScript("OnClick", function()
        if ns.db.share == false then
            page.status:SetText(L["RANK_SHARE_OFF"])
        elseif ns.RequestRanking() then
            page.status:SetText(L["RANK_WAIT"])
        else
            page.status:SetText(L["RANK_TOO_SOON"])
        end
    end)

    page.place = Text(page, "GameFontNormal", C.sand)
    page.place:SetPoint("TOPLEFT", 0, -60)
    page.status = Text(page, "GameFontHighlightSmall", C.muted, INNER)
    page.status:SetPoint("TOPLEFT", page.place, "BOTTOMLEFT", 0, -3)

    local listBox = Box(page, C.card, C.cardBorder)
    listBox:SetPoint("TOPLEFT", 0, -96)
    listBox:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 40)
    page.empty = Text(listBox, "GameFontHighlightSmall", C.muted, INNER - 24)
    page.empty:SetPoint("TOPLEFT", 12, -12)

    local scroll = CreateFrame("ScrollFrame", nil, listBox)
    scroll:SetPoint("TOPLEFT", 4, -4)
    scroll:SetPoint("BOTTOMRIGHT", -4, 4)
    scroll:EnableMouseWheel(true)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(INNER - 8, RANK_ROW)
    scroll:SetScrollChild(content)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local max = math.max(0, content:GetHeight() - self:GetHeight())
        local value = math.min(max, math.max(0, self:GetVerticalScroll() - delta * RANK_ROW * 3))
        self:SetVerticalScroll(value)
    end)
    page.scroll, page.content = scroll, content
    page.rows = {}

    page.note = Text(page, "GameFontDisableSmall", C.muted, INNER)
    page.note:SetPoint("TOPLEFT", listBox, "BOTTOMLEFT", 0, -5)
    return page
end

local function RankRow(page, i)
    local row = page.rows[i]
    if row then
        return row
    end
    row = CreateFrame("Frame", nil, page.content)
    row:SetSize(INNER - 8, RANK_ROW)
    row:SetPoint("TOPLEFT", 0, -(i - 1) * RANK_ROW)
    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()
    row.bg:SetColorTexture(C.green[1], C.green[2], C.green[3], 0.16)
    row.place = Text(row, "GameFontHighlightSmall", C.muted)
    row.place:SetPoint("LEFT", 2, 0)
    row.place:SetWidth(34)
    row.place:SetJustifyH("RIGHT")
    row.value = Text(row, "GameFontHighlightSmall", C.text)
    row.value:SetPoint("RIGHT", -6, 0)
    row.value:SetJustifyH("RIGHT")
    row.name = Text(row, "GameFontHighlightSmall", C.text)
    row.name:SetPoint("LEFT", row.place, "RIGHT", 8, 0)
    row.name:SetPoint("RIGHT", row.value, "LEFT", -8, 0)
    page.rows[i] = row
    return row
end

local function RankName(entry)
    local name, realm = entry.name:match("^(.-)%-(.+)$")
    name = name or entry.name
    if realm and realm ~= ns.MyRealm() then
        name = name .. "-" .. realm
    end
    local colors = RAID_CLASS_COLORS and entry.class and RAID_CLASS_COLORS[entry.class]
    if colors and colors.colorStr then
        name = "|c" .. colors.colorStr .. name .. "|r"
    end
    if entry.me then
        name = name .. " |cff9fb0a6(" .. L["RANK_YOU"] .. ")|r"
    elseif entry.tag then
        name = name .. " |cff9fb0a6" .. entry.tag .. "|r"
    end
    return name
end

local function RefreshRankPage(page)
    local scope = ns.db.rankScope == "friends" and "friends" or "world"
    local metric = ns.db.rankMetric == "today" and "today" or "total"
    Choose(page.scope, scope)
    Choose(page.metric, metric)
    local list, place = ns.Ranking(scope, metric)
    local shown = math.min(#list, RANK_MAX)
    for i = 1, shown do
        local entry, row = list[i], RankRow(page, i)
        row.place:SetText(Ordinal(i))
        row.name:SetText(RankName(entry))
        row.value:SetText(ns.Steps(entry.value))
        row.bg:SetShown(entry.me == true)
        row:Show()
    end
    for i = shown + 1, #page.rows do
        page.rows[i]:Hide()
    end
    page.content:SetHeight(math.max(RANK_ROW, shown * RANK_ROW))
    local alone = #list <= 1
    page.empty:SetShown(alone)
    page.scroll:SetShown(not alone)
    page.empty:SetText(scope == "friends" and L["RANK_EMPTY_FRIENDS"] or L["RANK_EMPTY_WORLD"])
    page.place:SetText(string.format(L["RANK_PLACE"], Ordinal(place or 1), #list))
    if ns.db.share == false then
        page.note:SetText(L["RANK_SHARE_OFF"])
    else
        page.note:SetText(scope == "friends" and L["RANK_NOTE_FRIENDS"] or L["RANK_NOTE_WORLD"])
    end
end

local lastRankRefresh = 0

-- Called when numbers come in from other players.
function ns.RefreshRanking(force)
    if not (frame and frame:IsShown() and ns.db.tab == "rank") then
        return
    end
    if force or GetTime() - lastRankRefresh > 1 then
        lastRankRefresh = GetTime()
        RefreshRankPage(ui.pages.rank)
    end
end

----------------------------------------------------------------------
-- Pocket counter
----------------------------------------------------------------------

local function CounterTooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine(L["TITLE"])
    local today, s, total = ns.Today(), ns.session, ns.char.total
    GameTooltip:AddDoubleLine(L["TT_TODAY"], string.format(L["STEPS_N"], ns.Steps(today.steps)) .. ", " ..
        ns.Distance(ns.FootYards(today)), 0.8, 0.8, 0.8, 1, 1, 1)
    GameTooltip:AddDoubleLine(L["TT_SESSION"], string.format(L["STEPS_N"], ns.Steps(s.steps)), 0.8, 0.8, 0.8, 1, 1, 1)
    GameTooltip:AddDoubleLine(L["TT_TOTAL"], string.format(L["STEPS_N"], ns.Steps(total.steps)), 0.8, 0.8, 0.8, 1, 1, 1)
    local streak = ns.Streak()
    if streak > 0 then
        GameTooltip:AddLine(string.format(L["STREAK"], streak), C.sand[1], C.sand[2], C.sand[3])
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L["TT_HINT_LEFT"], 0.6, 0.7, 0.65)
    GameTooltip:AddLine(L["TT_HINT_RIGHT"], 0.6, 0.7, 0.65)
    GameTooltip:AddLine(ns.db.lockCounter and L["TT_HINT_LOCKED"] or L["TT_HINT_DRAG"], 0.6, 0.7, 0.65)
    GameTooltip:Show()
end

local function BuildCounter()
    counter = CreateFrame("Button", "StepByStepCounter", UIParent, "BackdropTemplate")
    counter:SetSize(150, 34)
    counter:SetFrameStrata("LOW")
    counter:SetClampedToScreen(true)
    Paint(counter, C.bg, C.cardBorder)
    counter:SetMovable(true)
    counter:RegisterForDrag("LeftButton")
    counter:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    counter:SetScript("OnDragStart", function(self)
        if not ns.db.lockCounter then
            self:StartMoving()
        end
    end)
    counter:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SavePosition(self, "counterPosition")
    end)
    counter:SetScript("OnClick", function(_, button)
        if button == "RightButton" then
            ns.OpenSettings()
        else
            ns.ToggleWindow()
        end
    end)
    counter:SetScript("OnEnter", CounterTooltip)
    counter:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    local icon = counter:CreateTexture(nil, "ARTWORK")
    icon:SetSize(24, 24)
    icon:SetPoint("LEFT", 5, 1)
    icon:SetTexture(LOGO)

    counter.text = Text(counter, "GameFontHighlight", C.text)
    counter.text:SetPoint("TOPLEFT", icon, "TOPRIGHT", 6, -1)
    counter.text:SetPoint("RIGHT", -6, 0)

    counter.bar = Bar(counter, 4, C.goalBar)
    counter.bar:SetPoint("BOTTOMLEFT", icon, "BOTTOMRIGHT", 6, 1)
    counter.bar:SetPoint("RIGHT", -6, 0)

    RestorePosition(counter, "counterPosition", "TOP", 0, -24)
end

local lastWindowRefresh = 0

function ns.RefreshCounter()
    if counter and counter:IsShown() then
        local today = ns.Today()
        local goal = ns.db.goal or ns.DEFAULT_GOAL
        counter.text:SetText(string.format(L["STEPS_N"], ns.Steps(today.steps)))
        counter.bar:SetValue(math.min(1, today.steps / goal))
        counter.bar:SetStatusBarColor(unpack(today.goal and C.goalDone or C.goalBar))
    end
    if frame and frame:IsShown() and GetTime() - lastWindowRefresh > 1 then
        lastWindowRefresh = GetTime()
        ns.Refresh()
    end
end

function ns.SetCounterShown(show, quiet)
    ns.db.showCounter = show and true or false
    if counter then
        counter:SetShown(ns.db.showCounter)
        ns.RefreshCounter()
    end
    if not quiet then
        ns.Print(ns.db.showCounter and L["COUNTER_ON"] or L["COUNTER_OFF"])
    end
end

----------------------------------------------------------------------
-- Toast for badges and the daily goal
----------------------------------------------------------------------

local function BuildToast()
    toast = Box(UIParent, C.bg, C.border)
    toast:SetSize(300, 52)
    toast:SetFrameStrata("HIGH")
    toast:SetPoint("TOP", UIParent, "TOP", 0, -150)
    toast:Hide()
    local icon = toast:CreateTexture(nil, "ARTWORK")
    icon:SetSize(36, 36)
    icon:SetPoint("LEFT", 8, 0)
    icon:SetTexture(LOGO)
    toast.title = Text(toast, "GameFontNormal", C.sand)
    toast.title:SetPoint("TOPLEFT", icon, "TOPRIGHT", 8, -2)
    toast.title:SetPoint("RIGHT", -8, 0)
    toast.text = Text(toast, "GameFontHighlightSmall", C.text)
    toast.text:SetPoint("BOTTOMLEFT", icon, "BOTTOMRIGHT", 8, 2)
    toast.text:SetPoint("RIGHT", -8, 0)
    toast.token = 0
end

function ns.ShowToast(title, text)
    if not toast then
        BuildToast()
    end
    toast.title:SetText(title)
    toast.text:SetText(text)
    toast:SetAlpha(1)
    toast:Show()
    toast.token = toast.token + 1
    local token = toast.token
    C_Timer.After(5, function()
        if toast.token == token then
            toast:Hide()
        end
    end)
end

----------------------------------------------------------------------
-- Public functions
----------------------------------------------------------------------

function ns.CreateUI()
    if frame then
        return
    end
    BuildShell()
    ui.pages.today = BuildTodayPage()
    ui.pages.history = BuildHistoryPage()
    ui.pages.badges = BuildBadgesPage()
    ui.pages.rank = BuildRankPage()
    BuildCounter()
    counter:SetShown(ns.db.showCounter)
    ns.RefreshCounter()
end

function ns.SelectTab(key)
    ns.db.tab = key
    for k, tab in pairs(ui.tabs) do
        local on = (k == key)
        tab.selected = on
        tab.underline:SetShown(on)
        tab.label:SetTextColor(unpack(on and C.sand or C.muted))
        tab.icon:SetDesaturated(not on)
        tab.icon:SetAlpha(on and 1 or 0.65)
        ui.pages[k]:SetShown(on)
    end
    if key == "rank" and ns.db.share ~= false then
        ns.RequestRanking()
    end
    ns.Refresh()
end

function ns.ShowWindow(tab)
    ns.CreateUI()
    frame:Show()
    ns.SelectTab(tab or ns.db.tab or "today")
end

function ns.HideWindow()
    if frame then
        frame:Hide()
    end
end

function ns.ToggleWindow()
    if frame and frame:IsShown() then
        ns.HideWindow()
    else
        ns.ShowWindow()
    end
end

function ns.Refresh()
    if counter then
        local wasShown = frame and frame:IsShown()
        if counter:IsShown() then
            local today = ns.Today()
            counter.text:SetText(string.format(L["STEPS_N"], ns.Steps(today.steps)))
            counter.bar:SetValue(math.min(1, today.steps / (ns.db.goal or ns.DEFAULT_GOAL)))
        end
        if not wasShown then
            return
        end
    end
    if not frame or not frame:IsShown() then
        return
    end
    local key = ns.db.tab or "today"
    if key == "history" then
        RefreshHistoryPage(ui.pages.history)
    elseif key == "badges" then
        RefreshBadgesPage(ui.pages.badges)
    elseif key == "rank" then
        RefreshRankPage(ui.pages.rank)
    else
        RefreshTodayPage(ui.pages.today)
    end
end
