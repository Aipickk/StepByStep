local addonName, ns = ...
local L = ns.L

----------------------------------------------------------------------
-- Walk trail on the world map
--
-- While the character walks or runs (or runs back as a ghost), its
-- position on the zone map is saved now and then, only after it has
-- really moved. Mounts, flight paths, vehicles, flying forms and
-- swimming cut the trail. Nothing is saved where the game gives no
-- position (dungeons and raids).
--
-- Saved in StepByStepCharDB.trail:
--   trail["2026-12-03"][mapID] = { y = yards walked, n = points,
--                                  "XXXXYYYY...", "XXXXYYYY...", ... }
-- Each string is one unbroken stretch of walk. Each point takes 8
-- digits: x and y on the zone map, from 0000 to 9999.
-- Points that carry on in a straight line replace the previous point,
-- so a long straight road only keeps its two ends.
----------------------------------------------------------------------

ns.TRAIL_DAYS = 7            -- days of trail kept
local SAMPLE = 0.5           -- seconds between two position readings
local MIN_STEP = 8           -- yards: a point is saved after moving this far
local MAX_GAP = 40           -- yards: a longer jump starts a new stretch (teleport)
local MERGE_LIMIT = 80       -- yards: longest straight line made of merged points
local MERGE_COS = 0.99       -- about 8 degrees: smaller turns are merged
local MAX_POINTS = 10000     -- points per zone and per day, to keep the file light
local MAX_SEGMENT = 2000     -- points per stretch (one saved string)
local DEFAULT_SIZE = 3000    -- yards, when the game gives no zone size

local DRAW_MAX = 4000        -- lines drawn at most on one map
local PANEL_MIN = 262        -- narrowest width of the map panel
local PANEL_SIDES = 116      -- logo, mode button, arrows and margins
local GOLD = { 0.91, 0.78, 0.478 }
local SHADOW = { 0.039, 0.078, 0.133 }
local GREEN = { 0.561, 0.89, 0.69 }
local SHAPES = "Interface\\AddOns\\" .. addonName .. "\\Media\\Shapes\\"
local LOGO = "Interface\\AddOns\\" .. addonName .. "\\Media\\Logo"
local WHITE = "Interface\\Buttons\\WHITE8X8"

local function Call(fn, ...)
    if not fn then
        return nil
    end
    local ok, a, b, c, d = pcall(fn, ...)
    if not ok then
        return nil
    end
    if issecretvalue and (issecretvalue(a) or issecretvalue(b) or issecretvalue(c) or issecretvalue(d)) then
        return nil
    end
    return a, b, c, d
end

local function TrailDB()
    if not ns.char then
        return nil
    end
    ns.char.trail = ns.char.trail or {}
    return ns.char.trail
end

function ns.PruneTrail()
    local trail = TrailDB()
    if not trail then
        return
    end
    local keep = {}
    for i = 0, ns.TRAIL_DAYS - 1 do
        keep[ns.DayKey(i)] = true
    end
    for key in pairs(trail) do
        if not keep[key] then
            trail[key] = nil
        end
    end
end

----------------------------------------------------------------------
-- Recording
----------------------------------------------------------------------

local sizes = {}

-- Width and height of a map in yards.
local function MapSize(mapID)
    local size = sizes[mapID]
    if not size then
        local w, h = Call(C_Map and C_Map.GetMapWorldSize, mapID)
        if type(w) ~= "number" or type(h) ~= "number" or w <= 0 or h <= 0 then
            w, h = DEFAULT_SIZE, DEFAULT_SIZE
        end
        size = { w, h }
        sizes[mapID] = size
    end
    return size[1], size[2]
end
ns.MapSize = MapSize

local function Encode(x, y)
    local ix = math.max(0, math.min(9999, math.floor(x * 10000 + 0.5)))
    local iy = math.max(0, math.min(9999, math.floor(y * 10000 + 0.5)))
    return string.format("%04d%04d", ix, iy)
end

-- Open stretch: day, map, index of its string, and the last two points
-- (in yards) for merging straight lines.
local rec = {}
local lastSample = 0
ns.trailVersion = 0

function ns.TrailBreak()
    rec.seg = nil
end

local function InDungeon()
    local inside, kind = Call(IsInInstance)
    return inside and (kind == "party" or kind == "raid") or false
end

-- Where the player is: map, x, y (0 to 1), or nil.
local function PlayerPosition()
    if InDungeon() then
        return nil
    end
    local mapID = Call(C_Map and C_Map.GetBestMapForUnit, "player")
    if type(mapID) ~= "number" then
        return nil
    end
    local pos = Call(C_Map.GetPlayerMapPosition, mapID, "player")
    if not pos then
        return nil
    end
    local x, y = Call(pos.GetXY, pos)
    if type(x) ~= "number" or type(y) ~= "number" then
        return nil
    end
    if x <= 0 or y <= 0 or x >= 1 or y >= 1 then
        return nil
    end
    return mapID, x, y
end
ns.PlayerPosition = PlayerPosition

local function Distance(ax, ay, bx, by)
    local dx, dy = bx - ax, by - ay
    return math.sqrt(dx * dx + dy * dy)
end

local function Straight(ax, ay, bx, by, cx, cy)
    local ux, uy = bx - ax, by - ay
    local vx, vy = cx - bx, cy - by
    local lu = math.sqrt(ux * ux + uy * uy)
    local lv = math.sqrt(vx * vx + vy * vy)
    if lu <= 0 or lv <= 0 then
        return false
    end
    return (ux * vx + uy * vy) / (lu * lv) >= MERGE_COS
end

local function Record()
    local mapID, x, y = PlayerPosition()
    if not mapID then
        rec.seg = nil
        return
    end
    local trail = TrailDB()
    if not trail then
        return
    end
    local day = ns.DayKey()
    local w, h = MapSize(mapID)
    local px, py = x * w, y * h

    if rec.day ~= day then
        ns.PruneTrail()
    end
    trail[day] = trail[day] or {}
    local entry = trail[day][mapID]
    if not entry then
        entry = { y = 0, n = 0 }
        trail[day][mapID] = entry
    end

    local open = rec.seg and rec.day == day and rec.map == mapID and entry[rec.seg]
    if open then
        local d = Distance(rec.bx, rec.by, px, py)
        if d < MIN_STEP then
            return
        end
        if d > MAX_GAP then
            open = false
        end
    end

    if open then
        local d = Distance(rec.bx, rec.by, px, py)
        local s = entry[rec.seg]
        entry.y = (entry.y or 0) + d
        if ns.HeatSegment then
            ns.HeatSegment(mapID, rec.bx / w, rec.by / h, x, y, d)
        end
        if rec.ax and Straight(rec.ax, rec.ay, rec.bx, rec.by, px, py)
            and Distance(rec.ax, rec.ay, px, py) <= MERGE_LIMIT then
            -- Still going straight: move the last point forward.
            entry[rec.seg] = s:sub(1, -9) .. Encode(x, y)
        else
            if (entry.n or 0) >= MAX_POINTS then
                rec.seg = nil
                return
            end
            if #s >= MAX_SEGMENT * 8 then
                -- Long stretch: carry on in a new string from the last point.
                entry[#entry + 1] = s:sub(-8) .. Encode(x, y)
                rec.seg = #entry
            else
                entry[rec.seg] = s .. Encode(x, y)
            end
            entry.n = (entry.n or 0) + 1
            rec.ax, rec.ay = rec.bx, rec.by
        end
        rec.bx, rec.by = px, py
    else
        if (entry.n or 0) >= MAX_POINTS then
            rec.seg = nil
            return
        end
        entry[#entry + 1] = Encode(x, y)
        entry.n = (entry.n or 0) + 1
        rec.seg = #entry
        rec.day, rec.map = day, mapID
        rec.ax, rec.ay = nil, nil
        rec.bx, rec.by = px, py
    end
    ns.trailVersion = ns.trailVersion + 1
end

-- Called by the movement tick with the way the character is moving.
function ns.TrailTick(mode)
    if not ns.STEP_MODES[mode] then
        rec.seg = nil
        return
    end
    local now = GetTime()
    if now - lastSample < SAMPLE then
        return
    end
    lastSample = now
    local ok = pcall(Record)
    if not ok then
        rec.seg = nil
    end
end

function ns.ClearTrail(todayOnly)
    local trail = TrailDB()
    if not trail then
        return
    end
    if todayOnly then
        trail[ns.DayKey()] = nil
    else
        ns.char.trail = {}
    end
    rec.seg = nil
    ns.trailVersion = ns.trailVersion + 1
    if ns.RefreshTrailMap then
        ns.RefreshTrailMap(true)
    end
end

----------------------------------------------------------------------
-- Drawing on the world map
----------------------------------------------------------------------

local overlay, panel
local lines, dots = {}, {}
local dayOffset = 0          -- 0 = today, 1 = yesterday...
ns.TrailDBGet = TrailDB
local drawnVersion, drawnKey = -1, nil

local function IsAncestor(childID, mapID)
    local guard = 0
    local id = childID
    while id and id ~= 0 and guard < 12 do
        if id == mapID then
            return true
        end
        local info = Call(C_Map and C_Map.GetMapInfo, id)
        id = info and info.parentMapID
        guard = guard + 1
    end
    return false
end

-- Function that turns a point of "fromID" into a point of "toID", or nil.
local function Projector(fromID, toID)
    if fromID == toID then
        return function(x, y) return x, y end
    end
    if not IsAncestor(fromID, toID) then
        return nil
    end
    local minX, maxX, minY, maxY = Call(C_Map and C_Map.GetMapRectOnMap, fromID, toID)
    if type(minX) ~= "number" or type(maxX) ~= "number" or type(minY) ~= "number" or type(maxY) ~= "number" then
        return nil
    end
    if maxX <= minX or maxY <= minY then
        return nil
    end
    return function(x, y)
        return minX + x * (maxX - minX), minY + y * (maxY - minY)
    end
end
ns.Projector = Projector

-- What the world map shows: "trail" (walk of one day) or "heat" (the
-- places walked the most, every day together).
local function HeatMode()
    return ns.db.mapMode == "heat" and ns.DrawHeat ~= nil
end

-- Stretches of one day that can be drawn on "mapID": a list of
-- { project, strings }, the yards walked there and the number of points.
local function DayParts(day, mapID)
    local trail = TrailDB()
    local byMap = trail and trail[day]
    if not byMap then
        return nil
    end
    local parts, yards, points = {}, 0, 0
    for fromID, entry in pairs(byMap) do
        if type(fromID) == "number" and type(entry) == "table" and #entry > 0 then
            local project = Projector(fromID, mapID)
            if project then
                parts[#parts + 1] = { project = project, entry = entry }
                yards = yards + (entry.y or 0)
                points = points + (entry.n or 0)
            end
        end
    end
    if #parts == 0 then
        return nil
    end
    return parts, yards, points
end

local function GetLine(i)
    local line = lines[i]
    if not line then
        line = overlay:CreateLine(nil, "ARTWORK")
        line:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.95)
        lines[i] = line
    end
    return line
end

local function GetDot(i)
    local dot = dots[i]
    if not dot then
        dot = overlay:CreateTexture(nil, "OVERLAY")
        dot:SetTexture(SHAPES .. "Disc")
        dots[i] = dot
    end
    return dot
end

local function HideFrom(list, first)
    for i = first, #list do
        list[i]:Hide()
    end
end

local function ShownMap()
    if not WorldMapFrame then
        return nil
    end
    local id = Call(WorldMapFrame.GetMapID, WorldMapFrame)
    return type(id) == "number" and id or nil
end

local function DayLabel(offset)
    if offset == 0 then
        return L["TRAIL_TODAY"]
    elseif offset == 1 then
        return L["TRAIL_YESTERDAY"]
    end
    local t = time() - offset * 86400
    if L["DATE_DAY_FIRST"] == "yes" then
        return date("%d/%m", t)
    end
    return date("%m/%d", t)
end

local function UpdatePanel(mapID, yards)
    if not panel then
        return
    end
    -- Something to show on this map: a walk in the last days, or heat.
    local any = mapID and ns.HeatOnMap and ns.HeatOnMap(mapID) or false
    if mapID and not any then
        for i = 0, ns.TRAIL_DAYS - 1 do
            if DayParts(ns.DayKey(i), mapID) then
                any = true
                break
            end
        end
    end
    if not any or ns.db.showTrail == false then
        panel:Hide()
        return
    end
    local heat = HeatMode()
    if heat then
        panel.day:SetText(L["HEAT_TITLE"])
        if yards and yards > 0 then
            panel.info:SetText(string.format(L["HEAT_HERE"], ns.Distance(yards)))
        else
            panel.info:SetText(L["HEAT_NONE"])
        end
    else
        panel.day:SetText(DayLabel(dayOffset))
        if yards and yards > 0 then
            panel.info:SetText(string.format(L["TRAIL_HERE"], ns.Distance(yards)))
        else
            panel.info:SetText(L["TRAIL_NONE"])
        end
    end
    panel.prev:SetShown(not heat)
    panel.next:SetShown(not heat)
    panel.prev:SetEnabled(dayOffset < ns.TRAIL_DAYS - 1)
    panel.next:SetEnabled(dayOffset > 0)
    if panel.mode then
        panel.mode.Refresh()
    end
    -- Wide enough for the longest line, so nothing wraps.
    local need = 0
    for _, fs in ipairs({ panel.day, panel.info }) do
        local width = fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or fs:GetStringWidth()
        if type(width) == "number" and width > need then
            need = width
        end
    end
    panel:SetWidth(math.max(PANEL_MIN, math.ceil(need) + PANEL_SIDES))
    panel:Show()
end

local function Draw()
    if not overlay then
        return
    end
    local mapID = ShownMap()
    local w, h = overlay:GetWidth(), overlay:GetHeight()
    local count, dotCount = 0, 0
    local yards
    local heat = HeatMode()
    if ns.HideHeat and not (heat and ns.db.showTrail ~= false) then
        ns.HideHeat()
    end
    if heat and mapID and w and h and w > 0 and h > 0 and ns.db.showTrail ~= false then
        yards = ns.DrawHeat(overlay, mapID, w, h)
    elseif mapID and w and h and w > 0 and h > 0 and ns.db.showTrail ~= false then
        local parts, total, points = DayParts(ns.DayKey(dayOffset), mapID)
        yards = total
        if parts then
            local stride = math.max(1, math.ceil((points or 0) / DRAW_MAX))
            local thickness = math.max(1.5, w / 380)
            local firstX, firstY, lastX, lastY
            for _, part in ipairs(parts) do
                local project = part.project
                for _, s in ipairs(part.entry) do
                    local n = math.floor(#s / 8)
                    local px, py
                    local k = 1
                    while k <= n do
                        local i = (k - 1) * 8 + 1
                        local x = (tonumber(s:sub(i, i + 3)) or 0) / 10000
                        local y = (tonumber(s:sub(i + 4, i + 7)) or 0) / 10000
                        x, y = project(x, y)
                        if px and count < DRAW_MAX then
                            count = count + 1
                            local line = GetLine(count)
                            line:SetThickness(thickness)
                            line:SetStartPoint("TOPLEFT", overlay, px * w, -py * h)
                            line:SetEndPoint("TOPLEFT", overlay, x * w, -y * h)
                            line:Show()
                        end
                        if not firstX then
                            firstX, firstY = x, y
                        end
                        lastX, lastY = x, y
                        px, py = x, y
                        if k < n and k + stride > n then
                            k = n
                        else
                            k = k + stride
                        end
                    end
                end
            end
            -- Start of the day (green) and last point (brass).
            local size = thickness * 4
            if firstX then
                dotCount = dotCount + 1
                local dot = GetDot(dotCount)
                dot:SetSize(size, size)
                dot:SetVertexColor(GREEN[1], GREEN[2], GREEN[3], 1)
                dot:ClearAllPoints()
                dot:SetPoint("CENTER", overlay, "TOPLEFT", firstX * w, -firstY * h)
                dot:Show()
            end
            if lastX then
                dotCount = dotCount + 1
                local dot = GetDot(dotCount)
                dot:SetSize(size * 1.2, size * 1.2)
                dot:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 1)
                dot:ClearAllPoints()
                dot:SetPoint("CENTER", overlay, "TOPLEFT", lastX * w, -lastY * h)
                dot:Show()
            end
        end
    end
    HideFrom(lines, count + 1)
    HideFrom(dots, dotCount + 1)
    UpdatePanel(mapID, yards)
end

function ns.RefreshTrailMap(force)
    if not overlay or not overlay:IsVisible() then
        return
    end
    local key = tostring(ShownMap()) .. ":" .. dayOffset .. ":" .. tostring(ns.db.mapMode)
    if not force and drawnVersion == ns.trailVersion and drawnKey == key then
        return
    end
    drawnVersion, drawnKey = ns.trailVersion, key
    local ok = pcall(Draw)
    if not ok then
        HideFrom(lines, 1)
        HideFrom(dots, 1)
        if ns.HideHeat then
            pcall(ns.HideHeat)
        end
        if panel then
            panel:Hide()
        end
    end
end

local function ArrowButton(parent, left)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(18, 18)
    local path = left and "Interface\\Buttons\\UI-SpellbookIcon-PrevPage-" or "Interface\\Buttons\\UI-SpellbookIcon-NextPage-"
    b:SetNormalTexture(path .. "Up")
    b:SetPushedTexture(path .. "Down")
    b:SetDisabledTexture(path .. "Disabled")
    b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    return b
end

local function CreatePanel(container)
    local p = CreateFrame("Frame", nil, container, "BackdropTemplate")
    p:SetSize(PANEL_MIN, 40)
    p:SetPoint("BOTTOMLEFT", container, "BOTTOMLEFT", 10, 10)
    p:SetFrameLevel((container:GetFrameLevel() or 1) + 20)
    p:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    p:SetBackdropColor(0.059, 0.11, 0.18, 0.92)
    p:SetBackdropBorderColor(0.839, 0.678, 0.353, 1)
    p:EnableMouse(true)

    local logo = p:CreateTexture(nil, "ARTWORK")
    logo:SetSize(26, 26)
    logo:SetPoint("LEFT", 7, 0)
    logo:SetTexture(LOGO)

    p.prev = ArrowButton(p, true)
    p.next = ArrowButton(p, false)
    p.next:SetPoint("RIGHT", -4, 0)
    p.prev:SetPoint("RIGHT", p.next, "LEFT", 0, 0)

    -- Switch between the walk of one day and the heat map.
    local mode = CreateFrame("Button", nil, p, "BackdropTemplate")
    mode:SetSize(24, 24)
    mode:SetPoint("RIGHT", -42, 0)
    mode:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    mode.icon = mode:CreateTexture(nil, "ARTWORK")
    mode.icon:SetPoint("TOPLEFT", 2, -2)
    mode.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    mode.icon:SetTexture("Interface\\Icons\\Spell_Fire_Fire")
    mode.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    mode:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    function mode.Refresh()
        local on = HeatMode()
        mode:SetBackdropColor(0.039, 0.078, 0.133, 1)
        if on then
            mode:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 1)
            mode.icon:SetDesaturated(false)
            mode.icon:SetAlpha(1)
        else
            mode:SetBackdropBorderColor(0.18, 0.259, 0.384, 1)
            mode.icon:SetDesaturated(true)
            mode.icon:SetAlpha(0.75)
        end
    end
    mode:SetScript("OnClick", function(self)
        ns.SetMapMode(HeatMode() and "trail" or "heat")
        if self:IsMouseOver() and self:GetScript("OnEnter") then
            self:GetScript("OnEnter")(self)
        end
    end)
    mode:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(HeatMode() and L["HEAT_BUTTON_OFF"] or L["HEAT_BUTTON_ON"], 1, 1, 1)
        GameTooltip:AddLine(L["HEAT_TIP"], GOLD[1], GOLD[2], GOLD[3], true)
        GameTooltip:Show()
    end)
    mode:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    p.mode = mode

    p.day = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    if ns.ThemeFont then ns.ThemeFont(p.day, "GameFontNormalSmall") end
    p.day:SetPoint("TOPLEFT", logo, "TOPRIGHT", 7, 1)
    p.day:SetPoint("RIGHT", mode, "LEFT", -4, 0)
    p.day:SetJustifyH("LEFT")
    p.day:SetWordWrap(false)
    p.day:SetTextColor(GOLD[1], GOLD[2], GOLD[3])

    p.info = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    if ns.ThemeFont then ns.ThemeFont(p.info, "GameFontHighlightSmall") end
    p.info:SetPoint("BOTTOMLEFT", logo, "BOTTOMRIGHT", 7, -1)
    p.info:SetPoint("RIGHT", mode, "LEFT", -4, 0)
    p.info:SetJustifyH("LEFT")
    p.info:SetWordWrap(false)

    p.prev:SetScript("OnClick", function()
        dayOffset = math.min(ns.TRAIL_DAYS - 1, dayOffset + 1)
        ns.RefreshTrailMap(true)
    end)
    p.next:SetScript("OnClick", function()
        dayOffset = math.max(0, dayOffset - 1)
        ns.RefreshTrailMap(true)
    end)
    p:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L["TITLE"], 1, 1, 1)
        GameTooltip:AddLine(HeatMode() and L["HEAT_TIP"] or L["TRAIL_TIP"], GOLD[1], GOLD[2], GOLD[3], true)
        GameTooltip:Show()
    end)
    p:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    p:Hide()
    return p
end

local function Attach()
    if overlay or not WorldMapFrame then
        return
    end
    local canvas = Call(WorldMapFrame.GetCanvas, WorldMapFrame)
        or (WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child)
    if not canvas or not canvas.GetFrameLevel then
        return
    end
    local probe = CreateFrame("Frame")
    if not probe.CreateLine then
        return -- no line drawing on this client
    end

    overlay = CreateFrame("Frame", nil, canvas)
    overlay:SetAllPoints(canvas)
    -- Above the map and its fog, below the icons and the player arrow.
    local level
    local manager = Call(WorldMapFrame.GetPinFrameLevelsManager, WorldMapFrame)
    if manager and manager.GetValidFrameLevel then
        level = Call(manager.GetValidFrameLevel, manager, "PIN_FRAME_LEVEL_MAP_HIGHLIGHT")
    end
    if type(level) ~= "number" then
        level = (canvas:GetFrameLevel() or 1) + 2000
    end
    overlay:SetFrameLevel(math.min(9000, level))
    if overlay.EnableMouse then
        overlay:EnableMouse(false)
    end
    overlay:SetScript("OnSizeChanged", function()
        ns.RefreshTrailMap(true)
    end)
    overlay:SetScript("OnShow", function()
        dayOffset = 0
        ns.RefreshTrailMap(true)
    end)
    local elapsed = 0
    overlay:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed >= 1 then
            elapsed = 0
            ns.RefreshTrailMap(false)
        end
    end)

    local container = WorldMapFrame.ScrollContainer or WorldMapFrame
    panel = CreatePanel(container)

    if WorldMapFrame.OnMapChanged then
        hooksecurefunc(WorldMapFrame, "OnMapChanged", function()
            ns.RefreshTrailMap(true)
        end)
    end
    ns.RefreshTrailMap(true)
end

function ns.SetTrailShown(show)
    ns.db.showTrail = show and true or false
    ns.RefreshTrailMap(true)
end

function ns.SetMapMode(mode)
    ns.db.mapMode = (mode == "heat") and "heat" or "trail"
    ns.RefreshTrailMap(true)
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(self, event, name)
    if event == "PLAYER_LOGIN" then
        ns.PruneTrail()
        pcall(Attach)
    elseif name == "Blizzard_WorldMap" then
        pcall(Attach)
    end
    if overlay then
        self:UnregisterAllEvents()
    end
end)
