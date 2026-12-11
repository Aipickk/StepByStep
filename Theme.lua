local addonName, ns = ...

----------------------------------------------------------------------
-- Look of the window: "Boussole".
--
-- Colours, the window art (Media\Art: background; Media\Frame: border
-- and ornaments) and two bundled fonts (SIL Open Font License, see
-- Media\Fonts). If a font can't be loaded, the game's font is kept.
----------------------------------------------------------------------

local MEDIA = "Interface\\AddOns\\" .. addonName .. "\\Media\\"

ns.THEME = {
    name = "Boussole",
    art = MEDIA .. "Art",
    frame = MEDIA .. "Frame",
    titleFont = MEDIA .. "Fonts\\Cinzel-Bold.ttf",
    bodyFont = MEDIA .. "Fonts\\Inter-Regular.ttf",
    titleScale = 1.0,
    bodyScale = 0.95,
    colors = {
        bg = { 0.059, 0.11, 0.18, 1.0 },
        border = { 0.839, 0.678, 0.353, 1.0 },
        header = { 0.0, 0.0, 0.0, 0 },
        card = { 1.0, 1.0, 1.0, 0.04 },
        cardBorder = { 0.18, 0.259, 0.384, 1.0 },
        banner = { 0.839, 0.678, 0.353, 0.12 },
        gold = { 0.91, 0.78, 0.478, 1.0 },
        sand = { 0.91, 0.78, 0.478, 1.0 },
        text = { 0.933, 0.949, 0.969, 1.0 },
        muted = { 0.639, 0.694, 0.769, 1.0 },
        green = { 0.561, 0.89, 0.69, 1.0 },
        red = { 1.0, 0.561, 0.561, 1.0 },
        barBg = { 0.039, 0.078, 0.133, 1.0 },
        skillBar = { 0.435, 0.624, 0.847, 1.0 },
        goalBar = { 0.435, 0.624, 0.847, 1.0 },
        goalDone = { 0.91, 0.78, 0.478, 1.0 },
        tabOn = { 0.106, 0.173, 0.271, 1.0 },
        tabOff = { 1.0, 1.0, 1.0, 0.04 },
        rowHover = { 0.91, 0.78, 0.478, 0.1 },
    },
}

-- Game font objects that become the title font; every other one
-- becomes the body font. Sizes follow the game's font objects.
local TITLE = {
    GameFontNormalHuge = true, GameFontNormalLarge = true, GameFontHighlightLarge = true,
    GameFontNormal = true, GameFontNormalSmall = true,
}

function ns.ThemeFont(fs, template)
    if not (fs and fs.GetFont and fs.SetFont) then
        return
    end
    local _, size, flags = fs:GetFont()
    if not size then
        return
    end
    local theme = ns.THEME
    local isTitle = TITLE[template]
    local path = isTitle and theme.titleFont or theme.bodyFont
    local scale = isTitle and theme.titleScale or theme.bodyScale
    local ok, done = pcall(fs.SetFont, fs, path, math.floor(size * scale + 0.5), flags or "")
    if not ok or done == false then
        if template then
            fs:SetFontObject(template)
        end
    end
end

local decorated = setmetatable({}, { __mode = "k" })

-- Puts the window art behind the content and the border over it.
function ns.ThemeDecorate(frame)
    if not frame or decorated[frame] then
        return
    end
    decorated[frame] = true
    if frame.SetBackdropColor then
        frame:SetBackdropColor(0, 0, 0, 0)
        frame:SetBackdropBorderColor(0, 0, 0, 0)
    end
    local art = frame:CreateTexture(nil, "BACKGROUND", nil, -7)
    art:SetAllPoints()
    art:SetTexture(ns.THEME.art)
    local holder = CreateFrame("Frame", nil, frame)
    holder:SetAllPoints()
    holder:SetFrameLevel((frame:GetFrameLevel() or 1) + 40)
    if holder.EnableMouse then
        holder:EnableMouse(false)
    end
    local border = holder:CreateTexture(nil, "OVERLAY")
    border:SetAllPoints()
    border:SetTexture(ns.THEME.frame)
end

----------------------------------------------------------------------
-- The game loads an addon font file in the background the first time
-- it is used: a text written before the file is ready can stay empty
-- until /reload. Both fonts are loaded at once in a hidden text, and
-- every themed text is written again a moment after the window opens.
----------------------------------------------------------------------
do
    local themed = setmetatable({}, { __mode = "k" })
    local applyFont = ns.ThemeFont
    ns.ThemeFont = function(fs, template)
        applyFont(fs, template)
        if fs and fs.GetFont then
            themed[fs] = true
        end
    end

    -- Load the two font files now, off screen.
    local holder = CreateFrame("Frame", nil, UIParent)
    holder:SetSize(1, 1)
    holder:SetPoint("BOTTOMRIGHT", UIParent, "TOPLEFT", -200, 200)
    for _, path in ipairs({ ns.THEME.titleFont, ns.THEME.bodyFont }) do
        if path then
            local fs = holder:CreateFontString(nil, "ARTWORK")
            local ok, done = pcall(fs.SetFont, fs, path, 12, "")
            if ok and done ~= false then
                fs:SetText("Aa Éé 0123")
            end
        end
    end

    local redrawing = false

    -- Puts every themed text on the game's font for an instant, then back
    -- on the addon's font: setting the same font again changes nothing,
    -- but this switch makes the game draw the text (tested in game on
    -- 11 December 2026). Then the window lays itself out again.
    local function Redraw()
        redrawing = true
        for fs in pairs(themed) do
            local font, size, flags = fs:GetFont()
            if font and size then
                pcall(fs.SetFont, fs, STANDARD_TEXT_FONT, size, "")
                pcall(fs.SetFont, fs, font, size, flags or "")
            end
        end
        local layout = ns.UpdateWindow or ns.Refresh
        if type(layout) == "function" then
            pcall(layout)
        end
        redrawing = false
    end
    ns.ThemeRedraw = Redraw

    -- When the window refreshes, redraw it a little later (at most once
    -- every 5 seconds, 20 times per session): the font file may still be
    -- loading when the window first opens.
    local passes, last = 0, -100
    local function Schedule()
        if redrawing or passes >= 20 or not (C_Timer and C_Timer.After) then
            return
        end
        local now = GetTime and GetTime() or 0
        if now - last < 5 then
            return
        end
        last = now
        passes = passes + 1
        C_Timer.After(0.5, Redraw)
        C_Timer.After(2, Redraw)
        C_Timer.After(5, Redraw)
    end

    local watcher = CreateFrame("Frame")
    watcher:RegisterEvent("PLAYER_LOGIN")
    watcher:SetScript("OnEvent", function(self)
        self:UnregisterAllEvents()
        if type(ns.Refresh) == "function" and hooksecurefunc then
            hooksecurefunc(ns, "Refresh", Schedule)
        end
        if C_Timer and C_Timer.After then
            C_Timer.After(2, Redraw)
        end
    end)
end
