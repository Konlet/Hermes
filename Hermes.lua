local _, Hermes = ...
Hermes = Hermes or {}
_G.Hermes = Hermes
Hermes.Settings = {}

local DEFAULTS = {
    shown = true,
    locked = false,
    width = 640,
    iconSize = 22,
    fov = 140,
    range = 400,
    opacity = 1,
    cluster = true,
    clusterRange = 120,
    maxIcons = 40,
    theme = "dusk",
    point = "TOP",
    relativePoint = "TOP",
    x = 0,
    y = -12,
}

-- Available quests, townsfolk, and points of interest are off so a city does not fill the bar.
Hermes.FilterDefaults = {
    questKill = true,
    questObject = true,
    questItem = true,
    questEvent = true,
    complete = true,
    available = false,
    townsfolk = false,
    node = true,
    waypoint = true,
    guide = false,
    group = true,
    poi = false,
    vignette = true,
    corpse = true,
    other = false,
}

Hermes.FilterList = {
    { key = "questKill", label = "Kill objectives" },
    { key = "questObject", label = "Object objectives" },
    { key = "questItem", label = "Item objectives" },
    { key = "questEvent", label = "Event objectives" },
    { key = "complete", label = "Quest turn-ins" },
    { key = "available", label = "Available quests" },
    { key = "townsfolk", label = "Townsfolk" },
    { key = "node", label = "Gathering nodes" },
    { key = "waypoint", label = "Waypoints" },
    { key = "guide", label = "Guide pins" },
    { key = "group", label = "Group members" },
    { key = "poi", label = "Points of interest" },
    { key = "vignette", label = "Rares and treasures" },
    { key = "corpse", label = "Corpse" },
    { key = "other", label = "Other map icons" },
}

Hermes.Themes = {
    dusk = {
        label = "Dusk",
        background = { 0, 0, 0, 0.55 },
        border = { 1, 1, 1, 0.20 },
        center = { 1, 0.92, 0.75, 0.95 },
        north = { 1, 1, 1, 1 },
        letter = { 0.78, 0.78, 0.78, 0.95 },
        tickMajor = { 1, 1, 1, 0.70 },
        tickMinor = { 1, 1, 1, 0.35 },
        fontFlags = "OUTLINE",
        centerWidth = 2,
    },
    night = {
        label = "Night",
        background = { 0.02, 0.02, 0.03, 0.88 },
        border = { 0.55, 0.62, 0.75, 0.35 },
        center = { 0.75, 0.86, 1, 1 },
        north = { 0.85, 0.92, 1, 1 },
        letter = { 0.55, 0.62, 0.72, 0.90 },
        tickMajor = { 0.70, 0.78, 0.90, 0.55 },
        tickMinor = { 0.50, 0.55, 0.65, 0.28 },
        fontFlags = "OUTLINE",
        centerWidth = 2,
    },
    parchment = {
        label = "Parchment",
        background = { 0.82, 0.74, 0.58, 0.92 },
        border = { 0.42, 0.30, 0.16, 0.95 },
        center = { 0.28, 0.16, 0.08, 0.95 },
        north = { 0.22, 0.12, 0.05, 1 },
        letter = { 0.35, 0.24, 0.12, 0.95 },
        tickMajor = { 0.35, 0.22, 0.10, 0.80 },
        tickMinor = { 0.35, 0.22, 0.10, 0.35 },
        fontFlags = "",
        centerWidth = 2,
    },
    arcane = {
        label = "Arcane",
        background = { 0.04, 0.07, 0.14, 0.78 },
        border = { 0.35, 0.72, 1, 0.65 },
        center = { 0.45, 0.90, 1, 1 },
        north = { 0.70, 0.95, 1, 1 },
        letter = { 0.62, 0.78, 0.92, 0.95 },
        tickMajor = { 0.40, 0.80, 1, 0.70 },
        tickMinor = { 0.35, 0.60, 0.85, 0.35 },
        fontFlags = "OUTLINE",
        centerWidth = 2,
    },
    ember = {
        label = "Ember",
        background = { 0.10, 0.03, 0.03, 0.82 },
        border = { 0.86, 0.42, 0.16, 0.75 },
        center = { 1, 0.72, 0.28, 1 },
        north = { 1, 0.86, 0.55, 1 },
        letter = { 0.95, 0.70, 0.48, 0.95 },
        tickMajor = { 1, 0.55, 0.25, 0.75 },
        tickMinor = { 0.80, 0.35, 0.18, 0.35 },
        fontFlags = "OUTLINE",
        centerWidth = 2,
    },
    glass = {
        label = "Glass",
        background = { 0, 0, 0, 0.22 },
        border = { 1, 1, 1, 0.12 },
        center = { 1, 1, 1, 0.90 },
        north = { 1, 1, 1, 1 },
        letter = { 1, 1, 1, 0.75 },
        tickMajor = { 1, 1, 1, 0.45 },
        tickMinor = { 1, 1, 1, 0.18 },
        fontFlags = "OUTLINE",
        centerWidth = 1,
    },
}

Hermes.ThemeList = { "dusk", "night", "parchment", "arcane", "ember", "glass" }

local PI2 = math.pi * 2

function Hermes.Print(message)
    DEFAULT_CHAT_FRAME:AddMessage("|cffd4af37Hermes|r  " .. message)
end

function Hermes.InitDB()
    if type(HermesDB) ~= "table" then
        HermesDB = {}
    end
    for key, value in pairs(DEFAULTS) do
        if HermesDB[key] == nil then
            HermesDB[key] = value
        end
    end
    if type(HermesDB.filters) ~= "table" then
        HermesDB.filters = {}
    end
    -- The first build stored 0 as "no limit", which filled the bar with the whole continent.
    if (HermesDB.dbVersion or 1) < 2 then
        if HermesDB.range == 0 then
            HermesDB.range = 400
        end
        HermesDB.dbVersion = 2
    end
    -- Active quests used to be one switch. Keep that choice on each objective type.
    if (HermesDB.dbVersion or 1) < 3 then
        if HermesDB.filters.quest ~= nil then
            local enabled = HermesDB.filters.quest and true or false
            HermesDB.filters.questKill = enabled
            HermesDB.filters.questObject = enabled
            HermesDB.filters.questItem = enabled
            HermesDB.filters.questEvent = enabled
        end
        HermesDB.dbVersion = 3
    end
    for key, value in pairs(Hermes.FilterDefaults) do
        if HermesDB.filters[key] == nil then
            HermesDB.filters[key] = value
        end
    end
    Hermes.db = HermesDB
end

function Hermes.TrackKind(kind)
    local filters = Hermes.db and Hermes.db.filters
    if type(filters) == "table" and filters[kind] ~= nil then
        return filters[kind] and true or false
    end
    if Hermes.FilterDefaults[kind] ~= nil then
        return Hermes.FilterDefaults[kind]
    end
    return false
end

function Hermes.FilterLabel(kind)
    for index = 1, #Hermes.FilterList do
        local entry = Hermes.FilterList[index]
        if entry.key == kind then
            return entry.label
        end
    end
end

-- Same angle space as HereBeDragons:GetWorldVector. 0 is north.
-- Returns bearing in [0, 2pi) and distance in yards.
function Hermes.Bearing(originX, originY, destX, destY)
    local deltaX = destX - originX
    local deltaY = destY - originY
    local distance = (deltaX * deltaX + deltaY * deltaY) ^ 0.5
    local angle = math.atan2(-deltaX, deltaY)
    if angle > 0 then
        angle = PI2 - angle
    else
        angle = -angle
    end
    return angle, distance
end

-- Signed shortest difference, in (-pi, pi].
function Hermes.Wrap(angle)
    return math.atan2(math.sin(angle), math.cos(angle))
end

function Hermes.Clamp(value, low, high)
    if value < low then return low end
    if value > high then return high end
    return value
end

local function MapPoint(position)
    if not position then return nil, nil end
    if type(position.GetXY) == "function" then
        return position:GetXY()
    end
    return position.x, position.y
end

-- The map pin is the character. UnitPosition can sit on the camera, which
-- orbits while the camera turns and makes nearby markers cross the range.
local function PlayerMapPosition(hbd)
    if not hbd or not hbd.GetWorldCoordinatesFromZone then return nil end
    if not C_Map or not C_Map.GetBestMapForUnit or not C_Map.GetPlayerMapPosition then return nil end
    local mapID = C_Map.GetBestMapForUnit("player")
    if not mapID then return nil end
    local px, py = MapPoint(C_Map.GetPlayerMapPosition(mapID, "player"))
    if px == nil or py == nil then return nil end
    return hbd:GetWorldCoordinatesFromZone(px, py, mapID)
end

local function CameraOrbit()
    local zoom = 50
    if type(GetCameraZoom) == "function" then
        local ok, value = pcall(GetCameraZoom)
        if ok and type(value) == "number" and value > zoom then
            zoom = value
        end
    end
    return zoom + 40
end

-- Stick with one origin until the gap clearly changes. Crossing the
-- threshold every few yards makes a grouped icon jump between two bearings.
local originUsesMap = {}

-- Player world yards in one pin library's coordinate space.
-- A nil library means raw UnitPosition, with x/y swapped into HBD order.
function Hermes.PlayerPosition(hbd)
    local unitX, unitY, unitInstance
    if hbd and hbd.GetPlayerWorldPosition then
        unitX, unitY, unitInstance = hbd:GetPlayerWorldPosition()
    else
        local posY, posX, _, instanceID = UnitPosition("player")
        unitX, unitY, unitInstance = posX, posY, instanceID
    end
    local mapX, mapY, mapInstance = PlayerMapPosition(hbd)
    local sourceKey = hbd or false
    local useMap = originUsesMap[sourceKey]
    if mapX ~= nil and mapY ~= nil and unitX ~= nil and unitY ~= nil and mapInstance == unitInstance then
        local dx = mapX - unitX
        local dy = mapY - unitY
        local gap = dx * dx + dy * dy
        local limit = CameraOrbit()
        if useMap then
            if gap < (3 * 3) or gap > (limit * limit) then
                useMap = false
            end
        elseif gap > (12 * 12) and gap <= (limit * limit) then
            useMap = true
        end
    else
        useMap = false
    end
    originUsesMap[sourceKey] = useMap
    if useMap then
        return mapX, mapY, mapInstance
    end
    if unitX ~= nil and unitY ~= nil then
        return unitX, unitY, unitInstance
    end
    return mapX, mapY, mapInstance
end

function Hermes.UnitPosition(hbd, unit)
    if hbd and hbd.GetUnitWorldPosition then
        return hbd:GetUnitWorldPosition(unit)
    end
    local posY, posX, _, instanceID = UnitPosition(unit)
    return posX, posY, instanceID
end

local function PositiveQuest(questId)
    if type(questId) == "number" and questId > 0 then
        return questId
    end
end

-- Forever reports the quest picked in the tracker. Classic has no super
-- tracking, so the Questie focus comes next, then the quest log selection.
function Hermes.SelectedQuest()
    if C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID then
        return PositiveQuest(C_SuperTrack.GetSuperTrackedQuestID())
    end
    if Questie and Questie.db and Questie.db.char then
        local questId = PositiveQuest(Questie.db.char.TrackerFocus)
        if questId then
            return questId
        end
    end
    if C_QuestLog and C_QuestLog.GetSelectedQuest then
        local questId = PositiveQuest(C_QuestLog.GetSelectedQuest())
        if questId then
            return questId
        end
    end
    if GetQuestLogSelection and GetQuestLogTitle then
        local index = GetQuestLogSelection()
        if type(index) == "number" and index > 0 then
            local _, _, _, isHeader, _, _, _, questId = GetQuestLogTitle(index)
            if not isHeader then
                return PositiveQuest(questId)
            end
        end
    end
end

function Hermes.PreferredHBD()
    if not LibStub then return nil end
    return LibStub("HereBeDragonsQuestie-2.0", true) or LibStub("HereBeDragons-2.0", true)
end

local function RefreshWidgets()
    if Hermes.RefreshSettingsWidgets then
        Hermes.RefreshSettingsWidgets()
    end
end

function Hermes.SetShown(shown)
    Hermes.db.shown = shown and true or false
    if Hermes.Compass and Hermes.Compass.ApplyShown then
        Hermes.Compass.ApplyShown()
    end
    RefreshWidgets()
end

function Hermes.Toggle()
    Hermes.SetShown(not Hermes.db.shown)
    Hermes.Print(Hermes.db.shown and "Compass shown." or "Compass hidden.")
end

function Hermes.SetLocked(locked)
    Hermes.db.locked = locked and true or false
    Hermes.Print(Hermes.db.locked and "Compass locked." or "Compass unlocked.")
    RefreshWidgets()
end

function Hermes.ResetPosition()
    Hermes.db.point = DEFAULTS.point
    Hermes.db.relativePoint = DEFAULTS.relativePoint
    Hermes.db.x = DEFAULTS.x
    Hermes.db.y = DEFAULTS.y
    if Hermes.Compass and Hermes.Compass.Layout then
        Hermes.Compass.Layout()
    end
    Hermes.Print("Compass position reset.")
end

function Hermes.SetWidth(width)
    width = tonumber(width)
    if not width then
        Hermes.Print("Usage: /hermes width <pixels>")
        return
    end
    Hermes.db.width = Hermes.Clamp(math.floor(width + 0.5), 200, 2000)
    if Hermes.Compass and Hermes.Compass.Layout then
        Hermes.Compass.Layout()
    end
    Hermes.Print("Width set to " .. Hermes.db.width .. ".")
    RefreshWidgets()
end

function Hermes.SetIconSize(size)
    size = tonumber(size)
    if not size then return end
    Hermes.db.iconSize = Hermes.Clamp(math.floor(size + 0.5), 12, 48)
    if Hermes.Compass and Hermes.Compass.Layout then
        Hermes.Compass.Layout()
    end
    RefreshWidgets()
end

function Hermes.SetFov(degrees)
    degrees = tonumber(degrees)
    if not degrees then
        Hermes.Print("Usage: /hermes fov <degrees>")
        return
    end
    Hermes.db.fov = Hermes.Clamp(math.floor(degrees + 0.5), 20, 360)
    Hermes.Print("Facing window set to " .. Hermes.db.fov .. " degrees.")
    RefreshWidgets()
end

function Hermes.SetRange(yards)
    yards = tonumber(yards)
    if not yards then
        Hermes.Print("Usage: /hermes range <yards|0>")
        return
    end
    if yards < 0 then yards = 0 end
    Hermes.db.range = math.floor(yards + 0.5)
    if Hermes.db.range == 0 then
        Hermes.Print("Maximum distance removed.")
    else
        Hermes.Print("Maximum distance set to " .. Hermes.db.range .. " yards.")
    end
    RefreshWidgets()
end

function Hermes.SetOpacity(percent)
    percent = tonumber(percent)
    if not percent then
        Hermes.Print("Usage: /hermes opacity <10-100>")
        return
    end
    Hermes.db.opacity = Hermes.Clamp(math.floor(percent + 0.5), 10, 100) / 100
    if Hermes.Compass and Hermes.Compass.Layout then
        Hermes.Compass.Layout()
    end
    Hermes.Print("Opacity set to " .. math.floor(Hermes.db.opacity * 100 + 0.5) .. "%.")
    RefreshWidgets()
end

function Hermes.SetCluster(enabled)
    Hermes.db.cluster = enabled and true or false
    Hermes.Print(Hermes.db.cluster and "Distant quest spawns are grouped." or "Quest spawns are shown separately.")
    RefreshWidgets()
end

function Hermes.SetClusterRange(yards)
    yards = tonumber(yards)
    if not yards then
        Hermes.Print("Usage: /hermes cluster <yards>")
        return
    end
    Hermes.db.cluster = true
    Hermes.db.clusterRange = Hermes.Clamp(math.floor(yards + 0.5), 20, 500)
    Hermes.Print("Quest spawns group beyond " .. Hermes.db.clusterRange .. " yards.")
    RefreshWidgets()
end

function Hermes.SetTheme(themeId, quiet)
    themeId = strlower(themeId or "")
    local theme = Hermes.Themes[themeId]
    if not theme then
        Hermes.Print("Themes: dusk, night, parchment, arcane, ember, glass.")
        return
    end
    Hermes.db.theme = themeId
    if Hermes.Compass and Hermes.Compass.ApplyTheme then
        Hermes.Compass.ApplyTheme()
    end
    if not quiet then
        Hermes.Print("Theme set to " .. theme.label .. ".")
    end
    RefreshWidgets()
end

function Hermes.SetFilter(kind, enabled, quiet)
    kind = strlower(kind or "")
    if Hermes.FilterDefaults[kind] == nil then
        Hermes.Print("Unknown icon type. Use /hermes track to list them.")
        return
    end
    Hermes.db.filters[kind] = enabled and true or false
    if Hermes.Compass and Hermes.Compass.RequestRefresh then
        Hermes.Compass.RequestRefresh()
    end
    if not quiet then
        local label = Hermes.FilterLabel(kind) or kind
        Hermes.Print(label .. (Hermes.db.filters[kind] and " shown." or " hidden."))
    end
    RefreshWidgets()
end

local function SlashCommand(message)
    if not Hermes.db then
        Hermes.InitDB()
    end
    local command, rest = strmatch(strtrim(message or ""), "^(%S*)%s*(.-)$")
    command = strlower(command or "")
    if command == "" or command == "toggle" then
        Hermes.Toggle()
    elseif command == "lock" then
        Hermes.SetLocked(not Hermes.db.locked)
    elseif command == "reset" then
        Hermes.ResetPosition()
    elseif command == "range" or command == "distance" then
        Hermes.SetRange(rest)
    elseif command == "fov" then
        Hermes.SetFov(rest)
    elseif command == "width" then
        Hermes.SetWidth(rest)
    elseif command == "opacity" then
        Hermes.SetOpacity(rest)
    elseif command == "cluster" then
        local value = strlower(rest or "")
        if value == "off" then
            Hermes.SetCluster(false)
        elseif value == "on" then
            Hermes.SetCluster(true)
        elseif tonumber(value) then
            Hermes.SetClusterRange(value)
        else
            Hermes.Print("Usage: /hermes cluster <yards|on|off>")
        end
    elseif command == "theme" then
        Hermes.SetTheme(rest)
    elseif command == "track" then
        local kind, state = strmatch(strlower(rest or ""), "^(%S*)%s*(%S*)$")
        if not kind or kind == "" or kind == "list" then
            local shown = {}
            for index = 1, #Hermes.FilterList do
                local entry = Hermes.FilterList[index]
                if Hermes.TrackKind(entry.key) then
                    shown[#shown + 1] = entry.key
                end
            end
            Hermes.Print("Showing: " .. (#shown > 0 and table.concat(shown, ", ") or "nothing") .. ".")
            Hermes.Print("Toggle with /hermes track <type> [on|off]. Types: quest, kill, object, item, event, complete, available, townsfolk, node, waypoint, guide, group, poi, vignette, corpse, other.")
        elseif kind == "quest" or kind == "kill" or kind == "object" or kind == "item" or kind == "event" then
            local keys = kind == "quest" and { "questKill", "questObject", "questItem", "questEvent" }
                or { kind == "kill" and "questKill" or kind == "object" and "questObject" or kind == "item" and "questItem" or "questEvent" }
            local enabled = state == "on" or (state ~= "off" and not Hermes.TrackKind(keys[1]))
            if state == "off" then enabled = false end
            if state == "on" then enabled = true end
            for index = 1, #keys do
                Hermes.SetFilter(keys[index], enabled, true)
            end
            Hermes.Print((kind == "quest" and "Active quests" or Hermes.FilterLabel(keys[1])) .. (enabled and " shown." or " hidden."))
        elseif state == "" then
            Hermes.SetFilter(kind, not Hermes.TrackKind(kind))
        elseif state == "on" or state == "off" then
            Hermes.SetFilter(kind, state == "on")
        else
            Hermes.Print("Usage: /hermes track <type> [on|off]")
        end
    else
        Hermes.Print("Commands: toggle, lock, reset, distance <yards|0>, opacity <10-100>, cluster <yards|on|off>, fov <degrees>, width <pixels>, theme <name>, track <type>.")
    end
end

SLASH_HERMES1 = "/hermes"
SLASH_HERMES2 = "/hermescompass"
SlashCmdList.HERMES = SlashCommand

local function Checkbox(parent, label, x, y)
    local button = CreateFrame("CheckButton", nil, parent)
    button:SetSize(26, 26)
    button:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    button:SetNormalTexture("Interface\\Buttons\\UI-CheckBox-Up")
    button:SetPushedTexture("Interface\\Buttons\\UI-CheckBox-Down")
    button:SetHighlightTexture("Interface\\Buttons\\UI-CheckBox-Highlight")
    button:SetCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check")
    local text = button:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    text:SetPoint("LEFT", button, "RIGHT", 2, 0)
    text:SetText(label)
    button.label = text
    return button
end

local function Slider(parent, label, x, y, width, low, high, step)
    local slider = CreateFrame("Slider", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    slider:SetOrientation("HORIZONTAL")
    slider:SetSize(width, 16)
    slider:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    slider:SetMinMaxValues(low, high)
    slider:SetValueStep(step)
    if slider.SetObeyStepOnDrag then
        slider:SetObeyStepOnDrag(true)
    end
    if slider.SetBackdrop then
        slider:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            insets = { left = 0, right = 0, top = 6, bottom = 6 },
        })
        slider:SetBackdropColor(1, 1, 1, 0.15)
    end
    local thumb = slider:CreateTexture(nil, "ARTWORK")
    thumb:SetTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    thumb:SetSize(24, 24)
    slider:SetThumbTexture(thumb)
    local caption = slider:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    caption:SetPoint("BOTTOMLEFT", slider, "TOPLEFT", 0, 4)
    caption:SetText(label)
    slider.caption = caption
    return slider
end

local function Header(parent, text, x, y)
    local font = parent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    font:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    font:SetText(text)
    return font
end

local function ThemeButton(parent, themeId, x, y)
    local theme = Hermes.Themes[themeId]
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(104, 22)
    button:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    local background = button:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints()
    if background.SetColorTexture then
        background:SetColorTexture(1, 1, 1, 0.08)
    else
        background:SetTexture("Interface\\Buttons\\WHITE8X8")
        background:SetVertexColor(1, 1, 1, 0.08)
    end
    button.background = background
    local text = button:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    text:SetPoint("CENTER")
    text:SetText(theme.label)
    button.label = text
    button.themeId = themeId
    return button
end

local function PaintThemeButton(button, active)
    local alpha = active and 0.24 or 0.08
    if button.background.SetColorTexture then
        button.background:SetColorTexture(1, 1, 1, alpha)
    else
        button.background:SetVertexColor(1, 1, 1, alpha)
    end
    if active then
        button.label:SetTextColor(1, 0.86, 0.55)
    else
        button.label:SetTextColor(0.85, 0.85, 0.85)
    end
end

function Hermes.Settings.Build(panel)
    local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 4, -4)
    scroll:SetPoint("BOTTOMRIGHT", -28, 4)

    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(500, 1120)
    scroll:SetScrollChild(content)

    local title = content:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -12)
    title:SetText("Hermes")

    local note = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    note:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    note:SetWidth(460)
    note:SetJustifyH("LEFT")
    note:SetText("Icons follow your character's facing. Turn types off when the bar is crowded, and set a maximum distance so distant pins stay off it.")

    local show = Checkbox(content, "Show compass", 16, -68)
    local lock = Checkbox(content, "Lock position", 240, -68)

    Header(content, "Theme", 16, -108)
    local themeButtons = {}
    for index = 1, #Hermes.ThemeList do
        local column = (index - 1) % 3
        local row = math.floor((index - 1) / 3)
        local button = ThemeButton(content, Hermes.ThemeList[index], 16 + column * 112, -132 - row * 28)
        themeButtons[#themeButtons + 1] = button
    end

    Header(content, "Bar", 16, -204)
    local width = Slider(content, "Width", 28, -252, 280, 200, 2000, 10)
    local iconSize = Slider(content, "Icon size", 28, -308, 280, 12, 48, 1)
    local fov = Slider(content, "Facing window", 28, -364, 280, 20, 360, 5)
    local range = Slider(content, "Maximum distance", 28, -420, 280, 0, 5000, 25)
    local opacity = Slider(content, "Opacity", 28, -476, 280, 10, 100, 5)

    Header(content, "Tracked icons", 16, -532)
    local filterNote = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    filterNote:SetPoint("TOPLEFT", 16, -554)
    filterNote:SetWidth(460)
    filterNote:SetJustifyH("LEFT")
    filterNote:SetText("Kill, object, item, and event objectives are separate because Questie draws a marker for every spawn. Available quests, townsfolk, and points of interest start off.")

    local filters = {}
    for index = 1, #Hermes.FilterList do
        local entry = Hermes.FilterList[index]
        local column = (index - 1) % 2
        local row = math.floor((index - 1) / 2)
        local button = Checkbox(content, entry.label, 16 + column * 230, -596 - row * 28)
        button.filterKey = entry.key
        filters[entry.key] = button
    end

    Header(content, "Quest spawns", 16, -860)
    local clusterNote = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    clusterNote:SetPoint("TOPLEFT", 16, -882)
    clusterNote:SetWidth(460)
    clusterNote:SetJustifyH("LEFT")
    clusterNote:SetText("Markers for the same objective share one icon while you are farther than this. Inside that distance, each spawn is shown on its own.")
    local cluster = Checkbox(content, "Group distant quest spawns", 16, -928)
    local clusterRange = Slider(content, "Separate within", 28, -990, 280, 20, 500, 10)

    local widgets = {
        show = show,
        lock = lock,
        width = width,
        iconSize = iconSize,
        fov = fov,
        range = range,
        opacity = opacity,
        cluster = cluster,
        clusterRange = clusterRange,
        themes = themeButtons,
        filters = filters,
    }
    Hermes.settingsWidgets = widgets

    local function guarded(apply)
        return function(self, value)
            if widgets.silent then return end
            apply(self, value)
        end
    end

    show:SetScript("OnClick", function(self)
        if widgets.silent then return end
        Hermes.SetShown(self:GetChecked() and true or false)
    end)
    lock:SetScript("OnClick", function(self)
        if widgets.silent then return end
        Hermes.db.locked = self:GetChecked() and true or false
        Hermes.Print(Hermes.db.locked and "Compass locked." or "Compass unlocked.")
    end)
    for index = 1, #themeButtons do
        local button = themeButtons[index]
        button:SetScript("OnClick", function(self)
            if widgets.silent then return end
            Hermes.SetTheme(self.themeId, true)
        end)
    end
    for key, button in pairs(filters) do
        button:SetScript("OnClick", function(self)
            if widgets.silent then return end
            Hermes.SetFilter(key, self:GetChecked() and true or false, true)
        end)
    end
    width:SetScript("OnValueChanged", guarded(function(_, value)
        Hermes.db.width = Hermes.Clamp(math.floor(value + 0.5), 200, 2000)
        width.caption:SetText("Width: " .. Hermes.db.width)
        if Hermes.Compass and Hermes.Compass.Layout then
            Hermes.Compass.Layout()
        end
    end))
    iconSize:SetScript("OnValueChanged", guarded(function(_, value)
        Hermes.db.iconSize = Hermes.Clamp(math.floor(value + 0.5), 12, 48)
        iconSize.caption:SetText("Icon size: " .. Hermes.db.iconSize)
        if Hermes.Compass and Hermes.Compass.Layout then
            Hermes.Compass.Layout()
        end
    end))
    fov:SetScript("OnValueChanged", guarded(function(_, value)
        Hermes.db.fov = Hermes.Clamp(math.floor(value + 0.5), 20, 360)
        fov.caption:SetText("Facing window: " .. Hermes.db.fov .. " degrees")
    end))
    range:SetScript("OnValueChanged", guarded(function(_, value)
        Hermes.db.range = math.floor(value + 0.5)
        if Hermes.db.range <= 0 then
            Hermes.db.range = 0
            range.caption:SetText("Maximum distance: no limit")
        else
            range.caption:SetText("Maximum distance: " .. Hermes.db.range .. " yards")
        end
    end))
    opacity:SetScript("OnValueChanged", guarded(function(_, value)
        local percent = Hermes.Clamp(math.floor(value + 0.5), 10, 100)
        Hermes.db.opacity = percent / 100
        opacity.caption:SetText("Opacity: " .. percent .. "%")
        if Hermes.Compass and Hermes.Compass.frame then
            Hermes.Compass.frame:SetAlpha(Hermes.db.opacity)
        end
    end))
    cluster:SetScript("OnClick", function(self)
        if widgets.silent then return end
        Hermes.db.cluster = self:GetChecked() and true or false
    end)
    clusterRange:SetScript("OnValueChanged", guarded(function(_, value)
        Hermes.db.clusterRange = Hermes.Clamp(math.floor(value + 0.5), 20, 500)
        clusterRange.caption:SetText("Separate within: " .. Hermes.db.clusterRange .. " yards")
    end))

    function Hermes.RefreshSettingsWidgets()
        if not Hermes.db or not Hermes.settingsWidgets then return end
        local current = Hermes.settingsWidgets
        current.silent = true
        current.show:SetChecked(Hermes.db.shown)
        current.lock:SetChecked(Hermes.db.locked)
        current.width:SetValue(Hermes.db.width)
        current.iconSize:SetValue(Hermes.db.iconSize)
        current.fov:SetValue(Hermes.db.fov)
        current.range:SetValue(Hermes.db.range)
        current.opacity:SetValue((Hermes.db.opacity or 1) * 100)
        current.cluster:SetChecked(Hermes.db.cluster)
        current.clusterRange:SetValue(Hermes.db.clusterRange or 120)
        current.width.caption:SetText("Width: " .. Hermes.db.width)
        current.iconSize.caption:SetText("Icon size: " .. Hermes.db.iconSize)
        current.fov.caption:SetText("Facing window: " .. Hermes.db.fov .. " degrees")
        if Hermes.db.range <= 0 then
            current.range.caption:SetText("Maximum distance: no limit")
        else
            current.range.caption:SetText("Maximum distance: " .. Hermes.db.range .. " yards")
        end
        current.opacity.caption:SetText("Opacity: " .. math.floor((Hermes.db.opacity or 1) * 100 + 0.5) .. "%")
        current.clusterRange.caption:SetText("Separate within: " .. (Hermes.db.clusterRange or 120) .. " yards")
        for index = 1, #current.themes do
            local button = current.themes[index]
            PaintThemeButton(button, button.themeId == Hermes.db.theme)
        end
        for key, button in pairs(current.filters) do
            button:SetChecked(Hermes.TrackKind(key))
        end
        current.silent = false
    end

    panel:SetScript("OnShow", Hermes.RefreshSettingsWidgets)
    Hermes.RefreshSettingsWidgets()
end

function Hermes.Settings.Init()
    if Hermes.settingsReady then return end
    Hermes.settingsReady = true
    local panel = CreateFrame("Frame")
    panel.name = "Hermes"
    Hermes.Settings.Build(panel)
    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        local category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
        Settings.RegisterAddOnCategory(category)
        Hermes.settingsCategory = category
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(panel)
    end
end

function Hermes.Start()
    if Hermes.started then return end
    Hermes.started = true
    Hermes.InitDB()
    Hermes.Compass.Init()
    Hermes.Settings.Init()

    local events = CreateFrame("Frame")
    local function SafeRegister(event)
        pcall(events.RegisterEvent, events, event)
    end
    SafeRegister("PLAYER_ENTERING_WORLD")
    SafeRegister("ZONE_CHANGED")
    SafeRegister("ZONE_CHANGED_INDOORS")
    SafeRegister("ZONE_CHANGED_NEW_AREA")
    SafeRegister("QUEST_LOG_UPDATE")
    SafeRegister("GROUP_ROSTER_UPDATE")
    SafeRegister("PLAYER_DEAD")
    SafeRegister("PLAYER_UNGHOST")
    SafeRegister("USER_WAYPOINT_UPDATED")
    SafeRegister("VIGNETTES_UPDATED")
    SafeRegister("VIGNETTE_MINIMAP_UPDATED")
    SafeRegister("AREA_POIS_UPDATED")
    SafeRegister("SUPER_TRACKING_CHANGED")
    events:SetScript("OnEvent", function()
        if Hermes.Compass and Hermes.Compass.RequestRefresh then
            Hermes.Compass.RequestRefresh()
        end
    end)
end
