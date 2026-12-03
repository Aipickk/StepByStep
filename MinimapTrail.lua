local addonName, ns = ...

----------------------------------------------------------------------
-- Today's walk drawn on the minimap
--
-- The same walk as on the world map (Trail.lua), drawn around the
-- player on the minimap. Every point is turned into yards on its
-- continent, so the stretches walked on other maps of the same
-- continent (a city, a cave, the next zone) join up. The minimap zoom,
-- indoor and outdoor zoom levels, the rotating minimap option and
-- square minimaps (from other addons) are followed.
----------------------------------------------------------------------

local GOLD = { 0.91, 0.78, 0.478 }
local LINES_MAX = 500        -- lines drawn at most on the minimap
local FRAME = 1 / 30         -- seconds between two redraws
local REBUILD = 0.5          -- seconds between two lists of nearby points
local EDGE = 3               -- pixels kept free inside the minimap edge

-- Width of the minimap in yards for each zoom level (0 to 5).
local SIZES = {
    indoor = { [0] = 300, 240, 180, 120, 80, 50 },
    outdoor = { [0] = 466 + 2 / 3, 400, 333 + 1 / 3, 266 + 2 / 3, 200, 133 + 1 / 3 },
}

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

local function CVar(name)
    if C_CVar and C_CVar.GetCVar then
        return Call(C_CVar.GetCVar, name)
    end
    return Call(GetCVar, name)
end

----------------------------------------------------------------------
-- From a zone map to yards on the continent
----------------------------------------------------------------------

local transforms = {}

-- { continent, east, south, width, height }: a point (x, y) of the map
-- is at east + x * width yards eastward and south + y * height yards
-- southward on its continent.
local function Transform(mapID)
    local t = transforms[mapID]
    if t ~= nil then
        return t or nil
    end
    t = false
    if C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D then
        local c1, a = Call(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(0, 0))
        local c2, b = Call(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(1, 1))
        if c1 and c1 == c2 and a and b then
            local ax, ay = Call(a.GetXY, a)
            local bx, by = Call(b.GetXY, b)
            if type(ax) == "number" and type(bx) == "number" and type(ay) == "number" and type(by) == "number" then
                -- World x grows to the north and world y to the west.
                local width, height = ay - by, ax - bx
                if width > 0 and height > 0 then
                    t = { c1, -ay, -ax, width, height }
                end
            end
        end
    end
    if not t then
        -- No world positions: only this map's own walk can be drawn.
        local w, h = ns.MapSize(mapID)
        t = { "map" .. mapID, 0, 0, w, h }
    end
    transforms[mapID] = t
    return t
end

----------------------------------------------------------------------
-- Points of today's walk, in yards on the continent
----------------------------------------------------------------------

local converted = {}         -- [mapID .. string] = { e1, s1, e2, s2, ... }

local function Convert(mapID, s, t)
    local key = mapID .. ":" .. s
    local points = converted[key]
    if points then
        return points, key
    end
    points = {}
    local e0, s0, w, h = t[2], t[3], t[4], t[5]
    for i = 1, #s - 7, 8 do
        local x = (tonumber(s:sub(i, i + 3)) or 0) / 10000
        local y = (tonumber(s:sub(i + 4, i + 7)) or 0) / 10000
        points[#points + 1] = e0 + x * w
        points[#points + 1] = s0 + y * h
    end
    converted[key] = points
    return points, key
end

-- Stretches near the player: a list of { e1, s1, e2, s2 }.
local nearby = {}

local function Rebuild(continent, pe, ps, reach)
    local trail = ns.TrailDBGet and ns.TrailDBGet()
    local byMap = trail and trail[ns.DayKey()]
    local list, used = {}, {}
    if byMap then
        for mapID, entry in pairs(byMap) do
            if type(mapID) == "number" and type(entry) == "table" then
                local t = Transform(mapID)
                if t and t[1] == continent then
                    for _, s in ipairs(entry) do
                        if type(s) == "string" then
                            local points, key = Convert(mapID, s, t)
                            used[key] = points
                            for i = 3, #points - 1, 2 do
                                local ae, as = points[i - 2], points[i - 1]
                                local be, bs = points[i], points[i + 1]
                                local near = math.abs(ae - pe) < reach and math.abs(as - ps) < reach
                                    or math.abs(be - pe) < reach and math.abs(bs - ps) < reach
                                if near then
                                    list[#list + 1] = { ae, as, be, bs }
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    converted = used
    nearby = list
end

----------------------------------------------------------------------
-- Minimap zoom and shape
----------------------------------------------------------------------

local indoors = "outdoor"
local checking = false

-- The game keeps one zoom level for outdoors and one for indoors: the
-- level in use tells where the player is.
local function UpdateIndoors()
    if checking or not Minimap or not Minimap.GetZoom then
        return
    end
    checking = true
    local zoom = Minimap:GetZoom()
    if CVar("minimapZoom") == CVar("minimapInsideZoom") then
        Minimap:SetZoom(zoom < 2 and zoom + 1 or zoom - 1)
    end
    indoors = (tonumber(CVar("minimapZoom")) or 0) == Minimap:GetZoom() and "outdoor" or "indoor"
    Minimap:SetZoom(zoom)
    checking = false
end

local function Square()
    if GetMinimapShape then
        local ok, shape = pcall(GetMinimapShape)
        return ok and shape == "SQUARE"
    end
    return false
end

-- Part of the line from (ax, ay) to (bx, by) inside the minimap: a
-- circle of radius r, or a square of side 2r. Nil when all outside.
local function Clip(ax, ay, bx, by, r, square)
    local dx, dy = bx - ax, by - ay
    local t0, t1 = 0, 1
    if square then
        local p = { -dx, dx, -dy, dy }
        local q = { ax + r, r - ax, ay + r, r - ay }
        for i = 1, 4 do
            if p[i] == 0 then
                if q[i] < 0 then
                    return nil
                end
            else
                local t = q[i] / p[i]
                if p[i] < 0 then
                    if t > t1 then return nil end
                    if t > t0 then t0 = t end
                else
                    if t < t0 then return nil end
                    if t < t1 then t1 = t end
                end
            end
        end
    else
        local a = dx * dx + dy * dy
        local b = 2 * (ax * dx + ay * dy)
        local c = ax * ax + ay * ay - r * r
        if a == 0 then
            return nil
        end
        local disc = b * b - 4 * a * c
        if disc <= 0 then
            return nil
        end
        local root = math.sqrt(disc)
        local u0, u1 = (-b - root) / (2 * a), (-b + root) / (2 * a)
        t0, t1 = math.max(0, u0), math.min(1, u1)
        if t0 >= t1 then
            return nil
        end
    end
    return ax + dx * t0, ay + dy * t0, ax + dx * t1, ay + dy * t1
end

----------------------------------------------------------------------
-- Drawing
----------------------------------------------------------------------

local holder
local lines = {}
local lastBuild, lastVersion, lastContinent = 0, -1, nil

local function HideAll(first)
    for i = first or 1, #lines do
        lines[i]:Hide()
    end
end

local function GetLine(i)
    local line = lines[i]
    if not line then
        line = holder:CreateLine(nil, "OVERLAY")
        line:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.9)
        lines[i] = line
    end
    return line
end

local function Draw()
    if ns.db.showMinimapTrail == false or not Minimap:IsVisible() then
        HideAll()
        return
    end
    local mapID, x, y = ns.PlayerPosition()
    if not mapID then
        HideAll()
        return
    end
    local t = Transform(mapID)
    if not t then
        HideAll()
        return
    end
    local pe, ps = t[2] + x * t[4], t[3] + y * t[5]

    local zoom = Minimap:GetZoom() or 0
    local diameter = SIZES[indoors][zoom] or SIZES.outdoor[0]
    local radius = diameter / 2

    local now = GetTime()
    if t[1] ~= lastContinent or (now - lastBuild >= REBUILD and ns.trailVersion ~= lastVersion)
        or now - lastBuild >= REBUILD * 4 then
        Rebuild(t[1], pe, ps, radius * 1.6 + 80)
        lastBuild, lastVersion, lastContinent = now, ns.trailVersion, t[1]
    end

    local width = Minimap:GetWidth()
    if not width or width <= 0 then
        HideAll()
        return
    end
    local scale = width / diameter
    local r = width / 2 - EDGE
    local square = Square()
    local rotate = CVar("rotateMinimap") == "1"
    local cosF, sinF = 1, 0
    if rotate then
        local facing = Call(GetPlayerFacing)
        if type(facing) == "number" then
            cosF, sinF = math.cos(facing), math.sin(facing)
        end
    end
    local thickness = math.max(1.5, width / 90)

    -- Point on the minimap, in pixels from its centre (right, up).
    local function Place(e, s)
        local de, dn = e - pe, ps - s
        local right, up = de, dn
        if rotate then
            right = de * cosF + dn * sinF
            up = -de * sinF + dn * cosF
        end
        return right * scale, up * scale
    end

    local count = 0
    for _, seg in ipairs(nearby) do
        if count >= LINES_MAX then
            break
        end
        local ax, ay = Place(seg[1], seg[2])
        local bx, by = Place(seg[3], seg[4])
        local cx, cy, dx, dy = Clip(ax, ay, bx, by, r, square)
        if cx then
            count = count + 1
            local line = GetLine(count)
            line:SetThickness(thickness)
            line:SetStartPoint("CENTER", Minimap, cx, cy)
            line:SetEndPoint("CENTER", Minimap, dx, dy)
            line:Show()
        end
    end
    HideAll(count + 1)
end

function ns.SetMinimapTrailShown(show)
    ns.db.showMinimapTrail = show and true or false
    if holder then
        holder:SetShown(ns.db.showMinimapTrail)
        if not ns.db.showMinimapTrail then
            HideAll()
        end
    end
end

local function Attach()
    if holder or not Minimap then
        return
    end
    local probe = CreateFrame("Frame")
    if not probe.CreateLine then
        return -- no line drawing on this client
    end
    holder = CreateFrame("Frame", nil, Minimap)
    holder:SetAllPoints(Minimap)
    holder:SetFrameLevel((Minimap:GetFrameLevel() or 1) + 2)
    if holder.EnableMouse then
        holder:EnableMouse(false)
    end
    local elapsed = 0
    holder:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed < FRAME then
            return
        end
        elapsed = 0
        local ok = pcall(Draw)
        if not ok then
            HideAll()
        end
    end)
    holder:SetShown(ns.db.showMinimapTrail ~= false)
    if not pcall(UpdateIndoors) then
        checking = false
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("MINIMAP_UPDATE_ZOOM")
events:RegisterEvent("ZONE_CHANGED_NEW_AREA")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        pcall(Attach)
    elseif event == "MINIMAP_UPDATE_ZOOM" then
        if not pcall(UpdateIndoors) then
            checking = false
        end
    else
        lastContinent = nil
        if C_Timer and C_Timer.After then
            C_Timer.After(1, function()
                if not pcall(UpdateIndoors) then
                    checking = false
                end
            end)
        end
    end
end)
