local addonName, ns = ...

----------------------------------------------------------------------
-- Heat map: the places walked the most, every day together
--
-- Each zone map is cut into a grid of GRID x GRID squares. Every time a
-- point of the walk is saved (see Trail.lua), the yards walked since the
-- previous point are added to the squares the stretch crosses. Unlike
-- the walk of one day, nothing is ever thrown away: the heat map grows
-- with every walk.
--
-- Saved in StepByStepCharDB.heat:
--   heat[mapID] = { [square] = whole yards walked, ... }
--   square = row * GRID + column, from 0 to GRID * GRID - 1
----------------------------------------------------------------------

local GRID = 100             -- squares per side on every zone map
local SHOW = 90              -- squares per side on the map being looked at
local DRAW_MAX = 2500        -- glows drawn at most on one map
local REBUILD = 5            -- seconds between two rebuilds while walking
local GLOW = "Interface\\AddOns\\" .. addonName .. "\\Media\\Shapes\\Glow"

-- From little walked to walked the most: night blue, green, brass, light.
local RAMP = {
    { 0.00, 0.435, 0.624, 0.847 },
    { 0.40, 0.561, 0.890, 0.690 },
    { 0.75, 0.910, 0.780, 0.478 },
    { 1.00, 1.000, 0.960, 0.820 },
}

ns.heatVersion = 0

local function HeatDB()
    if not ns.char then
        return nil
    end
    ns.char.heat = ns.char.heat or {}
    return ns.char.heat
end

----------------------------------------------------------------------
-- Recording
----------------------------------------------------------------------

-- Bits of yards not saved yet (only whole yards go in the saved file).
local pending = {}
local cache = {}   -- [mapID shown] = { version, time, cells, total, max }

local function AddToSquare(byMap, mapID, x, y, yards)
    local gx = math.max(0, math.min(GRID - 1, math.floor(x * GRID)))
    local gy = math.max(0, math.min(GRID - 1, math.floor(y * GRID)))
    local square = gy * GRID + gx
    local key = mapID * 100000 + square
    local value = (pending[key] or 0) + yards
    local whole = math.floor(value)
    if whole >= 1 then
        byMap[square] = (byMap[square] or 0) + whole
        value = value - whole
    end
    pending[key] = value
end

-- A stretch of walk from (ax, ay) to (bx, by) on the zone map (0 to 1),
-- "yards" long: its yards are shared between the squares it crosses.
function ns.HeatSegment(mapID, ax, ay, bx, by, yards)
    local heat = HeatDB()
    if not heat or type(mapID) ~= "number" or not yards or yards <= 0 then
        return
    end
    local byMap = heat[mapID]
    if not byMap then
        byMap = {}
        heat[mapID] = byMap
    end
    local cells = math.abs(bx - ax) * GRID + math.abs(by - ay) * GRID
    local n = math.max(1, math.min(200, math.ceil(cells * 2)))
    local part = yards / n
    for i = 1, n do
        local t = (i - 0.5) / n
        AddToSquare(byMap, mapID, ax + (bx - ax) * t, ay + (by - ay) * t, part)
    end
    ns.heatVersion = ns.heatVersion + 1
end

-- First start with 1.4.0: the walks of the last days already saved on
-- the world map go into the heat map, so it is not empty.
local function Seed()
    local char = ns.char
    if not char or char.heatSeeded then
        return
    end
    char.heatSeeded = true
    local trail = char.trail
    if type(trail) ~= "table" then
        return
    end
    for _, byMap in pairs(trail) do
        if type(byMap) == "table" then
            for mapID, entry in pairs(byMap) do
                if type(mapID) == "number" and type(entry) == "table" then
                    local w, h = ns.MapSize(mapID)
                    for _, s in ipairs(entry) do
                        if type(s) == "string" then
                            local px, py
                            for i = 1, #s - 7, 8 do
                                local x = (tonumber(s:sub(i, i + 3)) or 0) / 10000
                                local y = (tonumber(s:sub(i + 4, i + 7)) or 0) / 10000
                                if px then
                                    local dx, dy = (x - px) * w, (y - py) * h
                                    local d = math.sqrt(dx * dx + dy * dy)
                                    if d > 0 and d < 200 then
                                        ns.HeatSegment(mapID, px, py, x, y, d)
                                    end
                                end
                                px, py = x, y
                            end
                        end
                    end
                end
            end
        end
    end
end

function ns.ClearHeat()
    if ns.char then
        ns.char.heat = {}
    end
    pending = {}
    cache = {}
    ns.heatVersion = ns.heatVersion + 1
    if ns.RefreshTrailMap then
        ns.RefreshTrailMap(true)
    end
end

----------------------------------------------------------------------
-- What to show on one map
----------------------------------------------------------------------

-- Squares of the map being looked at: { [square] = yards }, the yards
-- walked on this map, and the highest square.
local function Build(mapID)
    local heat = HeatDB()
    local cells, total, max = {}, 0, 0
    if not heat then
        return cells, 0, 0
    end
    for fromID, byMap in pairs(heat) do
        if type(fromID) == "number" and type(byMap) == "table" then
            local project = ns.Projector(fromID, mapID)
            if project then
                for square, yards in pairs(byMap) do
                    if type(square) == "number" and type(yards) == "number" and yards > 0 then
                        local gx = square % GRID
                        local gy = math.floor(square / GRID)
                        local x, y = project((gx + 0.5) / GRID, (gy + 0.5) / GRID)
                        if x >= 0 and x < 1 and y >= 0 and y < 1 then
                            local cell = math.floor(y * SHOW) * SHOW + math.floor(x * SHOW)
                            local value = (cells[cell] or 0) + yards
                            cells[cell] = value
                            if value > max then
                                max = value
                            end
                            total = total + yards
                        end
                    end
                end
            end
        end
    end
    return cells, total, max
end

local function Get(mapID)
    local entry = cache[mapID]
    local now = GetTime()
    if not entry or (entry.version ~= ns.heatVersion and now - entry.time >= REBUILD) then
        local cells, total, max = Build(mapID)
        entry = { version = ns.heatVersion, time = now, cells = cells, total = total, max = max }
        cache[mapID] = entry
    end
    return entry
end

function ns.HeatOnMap(mapID)
    local ok, entry = pcall(Get, mapID)
    return ok and entry.total > 0 or false
end

----------------------------------------------------------------------
-- Drawing on the world map
----------------------------------------------------------------------

local glows = {}

local function Color(t)
    for i = 2, #RAMP do
        local b = RAMP[i]
        if t <= b[1] then
            local a = RAMP[i - 1]
            local k = (t - a[1]) / (b[1] - a[1])
            return a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k, a[4] + (b[4] - a[4]) * k
        end
    end
    local last = RAMP[#RAMP]
    return last[2], last[3], last[4]
end

function ns.HideHeat()
    for _, glow in ipairs(glows) do
        glow:Hide()
    end
end

-- Draws the heat of "mapID" on the world map overlay (w x h pixels) and
-- gives back the yards walked on this map.
function ns.DrawHeat(overlay, mapID, w, h)
    local entry = Get(mapID)
    local list = {}
    for cell, yards in pairs(entry.cells) do
        list[#list + 1] = { cell, yards }
    end
    if #list > DRAW_MAX then
        table.sort(list, function(a, b) return a[2] > b[2] end)
    end
    local cw, ch = w / SHOW, h / SHOW
    local size = math.max(cw, ch) * 2.6
    local top = math.log(1 + entry.max)
    local count = 0
    for i = 1, math.min(#list, DRAW_MAX) do
        local cell, yards = list[i][1], list[i][2]
        local t = top > 0 and math.log(1 + yards) / top or 0
        count = count + 1
        local glow = glows[count]
        if not glow then
            glow = overlay:CreateTexture(nil, "ARTWORK")
            glow:SetTexture(GLOW)
            glow:SetBlendMode("ADD")
            glows[count] = glow
        end
        local r, g, b = Color(t)
        glow:SetVertexColor(r, g, b, 0.35 + 0.6 * t)
        local s = size * (0.8 + 0.5 * t)
        glow:SetSize(s, s)
        glow:ClearAllPoints()
        glow:SetPoint("CENTER", overlay, "TOPLEFT", ((cell % SHOW) + 0.5) * cw, -(math.floor(cell / SHOW) + 0.5) * ch)
        glow:Show()
    end
    for i = count + 1, #glows do
        glows[i]:Hide()
    end
    return entry.total
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function(self)
    pcall(Seed)
    self:UnregisterAllEvents()
end)
