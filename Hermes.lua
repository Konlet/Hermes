local addonName, Hermes = ...
Hermes = Hermes or {}
_G.Hermes = Hermes
Hermes.Settings = {}

-- Single work queue drained by the compass OnUpdate. Names coalesce, so a
-- burst of events cannot stack the same job. A heavy job runs by itself.
local loopQueue = {}
local loopHead = 1
local loopTail = 0
local loopPending = {}

function Hermes.Enqueue(name, run, heavy)
    if type(name) ~= "string" or type(run) ~= "function" or loopPending[name] then
        return
    end
    loopPending[name] = true
    loopTail = loopTail + 1
    loopQueue[loopTail] = {
        name = name,
        run = run,
        heavy = heavy and true or false,
    }
end

local function CompactLoop()
    if loopHead > loopTail then
        loopQueue = {}
        loopHead = 1
        loopTail = 0
        return
    end
    if loopHead <= 48 then
        return
    end
    local fresh = {}
    local count = 0
    for index = loopHead, loopTail do
        count = count + 1
        fresh[count] = loopQueue[index]
    end
    loopQueue = fresh
    loopHead = 1
    loopTail = count
end

function Hermes.Pump(budgetMs)
    local start = debugprofilestop and debugprofilestop() or nil
    while loopHead <= loopTail do
        local job = loopQueue[loopHead]
        loopQueue[loopHead] = nil
        loopHead = loopHead + 1
        loopPending[job.name] = nil
        job.run()
        if job.heavy then
            break
        end
        if start and budgetMs and (debugprofilestop() - start) >= budgetMs then
            break
        end
    end
    CompactLoop()
end

function Hermes.AddonVersion()
    local getter = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
    if getter then
        return getter(addonName or "Hermes", "Version") or ""
    end
    return ""
end

local DEFAULTS = {
    shown = true,
    locked = false,
    width = 640,
    barThickness = 3,
    iconSize = 22,
    fontSize = 11,
    fov = 140,
    range = 400,
    opacity = 1,
    cluster = true,
    clusterRange = 120,
    maxIcons = 40,
    waynotesSteps = true,
    theme = "dusk",
    profileName = "",
    point = "TOP",
    relativePoint = "TOP",
    x = 0,
    y = -12,
}

local SNAPSHOT_KEYS = {
    "shown", "locked", "width", "barThickness", "iconSize", "fontSize",
    "fov", "range", "opacity", "cluster", "clusterRange", "maxIcons",
    "waynotesSteps", "theme", "point", "relativePoint", "x", "y",
}

local THEME_COLOR_KEYS = {
    { key = "line", label = "Line" },
    { key = "center", label = "Center" },
    { key = "north", label = "North" },
    { key = "letter", label = "Letters" },
    { key = "tickMajor", label = "Major ticks" },
    { key = "tickMinor", label = "Minor ticks" },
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
        line = { 0.05, 0.05, 0.05, 0.78 },
        center = { 1, 0.94, 0.82, 0.98 },
        north = { 1, 1, 1, 1 },
        letter = { 0.82, 0.82, 0.82, 0.95 },
        tickMajor = { 0.12, 0.12, 0.12, 0.85 },
        tickMinor = { 0.10, 0.10, 0.10, 0.45 },
        fontFlags = "OUTLINE",
    },
    night = {
        label = "Night",
        line = { 0.08, 0.10, 0.14, 0.82 },
        center = { 0.78, 0.88, 1, 1 },
        north = { 0.85, 0.92, 1, 1 },
        letter = { 0.62, 0.70, 0.82, 0.92 },
        tickMajor = { 0.18, 0.22, 0.30, 0.75 },
        tickMinor = { 0.14, 0.16, 0.22, 0.40 },
        fontFlags = "OUTLINE",
    },
    parchment = {
        label = "Parchment",
        line = { 0.28, 0.18, 0.08, 0.70 },
        center = { 0.92, 0.82, 0.58, 0.98 },
        north = { 0.95, 0.88, 0.70, 1 },
        letter = { 0.88, 0.78, 0.58, 0.95 },
        tickMajor = { 0.32, 0.20, 0.10, 0.80 },
        tickMinor = { 0.28, 0.18, 0.08, 0.40 },
        fontFlags = "OUTLINE",
    },
    arcane = {
        label = "Arcane",
        line = { 0.05, 0.10, 0.18, 0.80 },
        center = { 0.55, 0.92, 1, 1 },
        north = { 0.70, 0.95, 1, 1 },
        letter = { 0.62, 0.78, 0.92, 0.95 },
        tickMajor = { 0.20, 0.40, 0.55, 0.75 },
        tickMinor = { 0.12, 0.28, 0.42, 0.40 },
        fontFlags = "OUTLINE",
    },
    ember = {
        label = "Ember",
        line = { 0.14, 0.05, 0.02, 0.80 },
        center = { 1, 0.78, 0.35, 1 },
        north = { 1, 0.86, 0.55, 1 },
        letter = { 0.95, 0.72, 0.50, 0.95 },
        tickMajor = { 0.45, 0.18, 0.08, 0.78 },
        tickMinor = { 0.32, 0.12, 0.05, 0.40 },
        fontFlags = "OUTLINE",
    },
    glass = {
        label = "Glass",
        line = { 1, 1, 1, 0.28 },
        center = { 1, 1, 1, 0.95 },
        north = { 1, 1, 1, 1 },
        letter = { 1, 1, 1, 0.80 },
        tickMajor = { 1, 1, 1, 0.42 },
        tickMinor = { 1, 1, 1, 0.18 },
        fontFlags = "OUTLINE",
    },
}

Hermes.ThemeList = { "dusk", "night", "parchment", "arcane", "ember", "glass", "custom" }

local PI2 = math.pi * 2

function Hermes.Print(message)
    DEFAULT_CHAT_FRAME:AddMessage("|cffd4af37Hermes|r  " .. message)
end

local function CloneColor(color)
    if type(color) ~= "table" then
        return { 1, 1, 1, 1 }
    end
    return { color[1] or 1, color[2] or 1, color[3] or 1, color[4] or 1 }
end

local function CloneTheme(theme)
    theme = theme or Hermes.Themes.dusk
    return {
        label = theme.label or "Custom",
        line = CloneColor(theme.line),
        center = CloneColor(theme.center),
        north = CloneColor(theme.north),
        letter = CloneColor(theme.letter),
        tickMajor = CloneColor(theme.tickMajor),
        tickMinor = CloneColor(theme.tickMinor),
        fontFlags = theme.fontFlags or "OUTLINE",
    }
end

local function CloneFilters(filters)
    local copy = {}
    if type(filters) == "table" then
        for key, value in pairs(filters) do
            copy[key] = value and true or false
        end
    end
    for key, value in pairs(Hermes.FilterDefaults) do
        if copy[key] == nil then
            copy[key] = value
        end
    end
    return copy
end

local function CloneSnapshot(db)
    local snap = {}
    for index = 1, #SNAPSHOT_KEYS do
        local key = SNAPSHOT_KEYS[index]
        snap[key] = db[key]
    end
    snap.filters = CloneFilters(db.filters)
    snap.customTheme = CloneTheme(db.customTheme or Hermes.Themes.dusk)
    snap.customTheme.label = "Custom"
    return snap
end

local function ApplyCompassState()
    if not Hermes.Compass then return end
    if Hermes.Compass.Layout then
        Hermes.Compass.Layout()
    end
    if Hermes.Compass.ApplyTheme then
        Hermes.Compass.ApplyTheme()
    end
    if Hermes.Compass.ApplyShown then
        Hermes.Compass.ApplyShown()
    end
    if Hermes.Compass.RequestRefresh then
        Hermes.Compass.RequestRefresh("hard")
    end
end

local function ApplySnapshot(snap)
    if type(snap) ~= "table" or not Hermes.db then return end
    for index = 1, #SNAPSHOT_KEYS do
        local key = SNAPSHOT_KEYS[index]
        if snap[key] ~= nil then
            Hermes.db[key] = snap[key]
        end
    end
    Hermes.db.filters = CloneFilters(snap.filters)
    Hermes.db.customTheme = CloneTheme(snap.customTheme or Hermes.Themes.dusk)
    Hermes.db.customTheme.label = "Custom"
    if Hermes.db.theme == "custom" then
        -- keep custom
    elseif not Hermes.Themes[Hermes.db.theme] then
        Hermes.db.theme = DEFAULTS.theme
    end
end

function Hermes.EnsureCustomTheme()
    if not Hermes.db then return end
    local custom = Hermes.db.customTheme
    if type(custom) ~= "table" or type(custom.line) ~= "table" then
        local source = Hermes.Themes[Hermes.db.theme]
        if Hermes.db.theme == "custom" or not source then
            source = Hermes.Themes.dusk
        end
        Hermes.db.customTheme = CloneTheme(source)
        Hermes.db.customTheme.label = "Custom"
    else
        custom.label = "Custom"
        custom.fontFlags = custom.fontFlags or "OUTLINE"
        for index = 1, #THEME_COLOR_KEYS do
            local key = THEME_COLOR_KEYS[index].key
            custom[key] = CloneColor(custom[key])
        end
    end
    return Hermes.db.customTheme
end

function Hermes.ActiveTheme()
    local db = Hermes.db
    if db and db.theme == "custom" then
        return Hermes.EnsureCustomTheme()
    end
    local theme = db and Hermes.Themes[db.theme]
    return theme or Hermes.Themes.dusk
end

function Hermes.BeginCustomEdit()
    if not Hermes.db then return end
    if Hermes.db.theme ~= "custom" then
        local source = Hermes.Themes[Hermes.db.theme] or Hermes.Themes.dusk
        Hermes.db.customTheme = CloneTheme(source)
        Hermes.db.customTheme.label = "Custom"
        Hermes.db.theme = "custom"
    else
        Hermes.EnsureCustomTheme()
    end
end

function Hermes.ListProfiles()
    local names = {}
    local profiles = Hermes.db and Hermes.db.profiles
    if type(profiles) ~= "table" then
        return names
    end
    for name in pairs(profiles) do
        if type(name) == "string" and name ~= "" then
            names[#names + 1] = name
        end
    end
    table.sort(names)
    return names
end

local function RefreshSettings()
    if Hermes.RefreshSettingsWidgets then
        Hermes.RefreshSettingsWidgets()
    end
end

function Hermes.SaveProfile(name)
    if not Hermes.db then return end
    name = strtrim(name or "")
    if name == "" then
        Hermes.Print("Enter a profile name.")
        return
    end
    if type(Hermes.db.profiles) ~= "table" then
        Hermes.db.profiles = {}
    end
    Hermes.EnsureCustomTheme()
    Hermes.db.profiles[name] = CloneSnapshot(Hermes.db)
    Hermes.db.profileName = name
    RefreshSettings()
    Hermes.Print("Profile saved: " .. name)
end

function Hermes.LoadProfile(name)
    if not Hermes.db then return end
    name = strtrim(name or "")
    local snap = type(Hermes.db.profiles) == "table" and Hermes.db.profiles[name]
    if type(snap) ~= "table" then
        Hermes.Print(name ~= "" and ("Profile not found: " .. name) or "Enter a profile name.")
        return
    end
    ApplySnapshot(snap)
    Hermes.db.profileName = name
    ApplyCompassState()
    RefreshSettings()
    Hermes.Print("Profile loaded: " .. name)
end

function Hermes.DeleteProfile(name)
    if not Hermes.db then return end
    name = strtrim(name or "")
    if type(Hermes.db.profiles) ~= "table" or Hermes.db.profiles[name] == nil then
        Hermes.Print(name ~= "" and ("Profile not found: " .. name) or "Enter a profile name.")
        return
    end
    Hermes.db.profiles[name] = nil
    if Hermes.db.profileName == name then
        Hermes.db.profileName = ""
    end
    RefreshSettings()
    Hermes.Print("Profile deleted: " .. name)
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
    if type(HermesDB.profiles) ~= "table" then
        HermesDB.profiles = {}
    end
    if type(HermesDB.profileName) ~= "string" then
        HermesDB.profileName = ""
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
    Hermes.EnsureCustomTheme()
end

function Hermes.AddonLoaded(name)
    if C_AddOns and C_AddOns.IsAddOnLoaded then
        return C_AddOns.IsAddOnLoaded(name)
    end
    if IsAddOnLoaded then
        return IsAddOnLoaded(name)
    end
    return false
end

function Hermes.WaynotesReady()
    if Hermes.AddonLoaded("Waynotes") then
        return true
    end
    if rawget(_G, "WaynotesTracker") then
        return true
    end
    local api = rawget(_G, "Waynotes")
    return type(api) == "table" and type(api.GetDisplayedStepPins) == "function"
end

function Hermes.TrackKind(kind)
    if kind == "waynotes" then
        -- Default on when unset so older saved vars still show guide badges.
        return not Hermes.db or Hermes.db.waynotesSteps ~= false
    end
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
    if kind == "waynotes" then
        return "Waynotes"
    end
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

-- Questie 12.8+ keeps its HereBeDragons as QuestieLoader modules, not LibStub.
local function QuestieModule(name)
    if not QuestieLoader or not QuestieLoader.ImportModule then return nil end
    local module = QuestieLoader:ImportModule(name)
    if type(module) == "table" then
        return module
    end
end

function Hermes.QuestieHBD()
    local hbd = QuestieModule("HBD")
    if hbd and hbd.GetPlayerWorldPosition then
        return hbd
    end
end

function Hermes.QuestieHBDPins()
    local pins = QuestieModule("HBDPins")
    if pins and (pins.minimapPins or pins.worldmapPins) then
        return pins
    end
end

function Hermes.PreferredHBD()
    local questie = Hermes.QuestieHBD()
    if questie then
        return questie
    end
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

function Hermes.OpenSettings()
    if Settings and Settings.OpenToCategory and Hermes.settingsCategory then
        Settings.OpenToCategory(Hermes.settingsCategory:GetID())
        return
    end
    if Hermes.settingsPanel and InterfaceOptionsFrame_OpenToCategory then
        InterfaceOptionsFrame_OpenToCategory(Hermes.settingsPanel)
        InterfaceOptionsFrame_OpenToCategory(Hermes.settingsPanel)
    end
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

function Hermes.ResetDefaults()
    if not Hermes.db then return end
    local profiles = Hermes.db.profiles
    for key, value in pairs(DEFAULTS) do
        Hermes.db[key] = value
    end
    Hermes.db.filters = {}
    for key, value in pairs(Hermes.FilterDefaults) do
        Hermes.db.filters[key] = value
    end
    Hermes.db.profiles = type(profiles) == "table" and profiles or {}
    Hermes.db.profileName = ""
    Hermes.db.customTheme = CloneTheme(Hermes.Themes.dusk)
    Hermes.db.customTheme.label = "Custom"
    ApplyCompassState()
    RefreshWidgets()
    Hermes.Print("Settings reset to defaults.")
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
    if themeId == "custom" then
        Hermes.EnsureCustomTheme()
        Hermes.db.theme = "custom"
        if Hermes.Compass and Hermes.Compass.ApplyTheme then
            Hermes.Compass.ApplyTheme()
        end
        if not quiet then
            Hermes.Print("Theme set to Custom.")
        end
        RefreshWidgets()
        return
    end
    local theme = Hermes.Themes[themeId]
    if not theme then
        Hermes.Print("Themes: dusk, night, parchment, arcane, ember, glass, custom.")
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
        Hermes.Compass.RequestRefresh("hard")
    end
    if not quiet then
        local label = Hermes.FilterLabel(kind) or kind
        Hermes.Print(label .. (Hermes.db.filters[kind] and " shown." or " hidden."))
    end
    RefreshWidgets()
end

-- /hermes perf [seconds] [spikeMs]
-- Times Collect (per source) and every-frame Update while you walk around.
local PERF_SPIKE_MS = 8

function Hermes.PerfAdd(key, ms)
    local perf = Hermes.perf
    if not perf or type(key) ~= "string" or type(ms) ~= "number" then
        return
    end
    perf[key] = (perf[key] or 0) + ms
    Hermes.perfCalls[key] = (Hermes.perfCalls[key] or 0) + 1
    local maxes = Hermes.perfMax
    if maxes and (not maxes[key] or ms > maxes[key]) then
        maxes[key] = ms
    end
    local thresh = Hermes.perfSpikeMs or PERF_SPIKE_MS
    if ms >= thresh then
        Hermes.perfSpikes[key] = (Hermes.perfSpikes[key] or 0) + 1
        local log = Hermes.perfSpikeLog
        if type(log) == "table" and #log < 40 then
            log[#log + 1] = { key = key, ms = ms, t = GetTime() - (Hermes.perfStarted or GetTime()) }
        end
        Hermes.Print(string.format("spike %s %.1f ms", key, ms))
    end
end

local function FinishPerf()
    local perf = Hermes.perf
    if not perf then
        return
    end
    local span = math.max(0.001, GetTime() - (Hermes.perfStarted or 0))
    local maxes = Hermes.perfMax or {}
    local spikes = Hermes.perfSpikes or {}
    local calls = Hermes.perfCalls or {}
    local log = Hermes.perfSpikeLog or {}
    Hermes.PerfActive = false
    Hermes.perf = nil
    Hermes.perfMax = nil
    Hermes.perfSpikes = nil
    Hermes.perfSpikeLog = nil
    Hermes.perfCalls = nil

    local keys, total = {}, 0
    for key, ms in pairs(perf) do
        keys[#keys + 1] = key
        total = total + ms
    end
    table.sort(keys, function(a, b)
        local ma, mb = maxes[a] or 0, maxes[b] or 0
        if ma ~= mb then
            return ma > mb
        end
        return perf[a] > perf[b]
    end)

    -- update:frame is wall time for OnUpdate. collect:* nests inside
    -- update:collect, which nests inside update:frame, so do not sum all keys.
    local frameTotal = perf["update:frame"] or total
    Hermes.Print(string.format(
        "Perf %.1fs | markers=%s candidates=%s visible=%s | OnUpdate %.0f ms (%.1f ms/s)",
        span,
        tostring(Hermes.perfLastMarkerCount or "?"),
        tostring(Hermes.perfLastCandidates or "?"),
        tostring(Hermes.perfLastVisible or "?"),
        frameTotal,
        frameTotal / span
    ))
    local limit = math.min(14, #keys)
    for index = 1, limit do
        local key = keys[index]
        local ms = perf[key]
        local n = calls[key] or 0
        Hermes.Print(string.format(
            "  %s  sum=%.0f max=%.1f avg=%.2f n=%d spikes=%d",
            key,
            ms,
            maxes[key] or 0,
            n > 0 and (ms / n) or 0,
            n,
            spikes[key] or 0
        ))
    end
    if #log > 0 then
        Hermes.Print("First spikes:")
        for index = 1, math.min(8, #log) do
            local entry = log[index]
            Hermes.Print(string.format("  t+%.1fs %s %.1f ms", entry.t, entry.key, entry.ms))
        end
    end
end

function Hermes.StartPerf(seconds, spikeMs)
    if type(debugprofilestop) ~= "function" then
        Hermes.Print("Profiling is not available on this client.")
        return
    end
    seconds = tonumber(seconds) or 10
    spikeMs = tonumber(spikeMs) or PERF_SPIKE_MS
    Hermes.perf = {}
    Hermes.perfCalls = {}
    Hermes.perfMax = {}
    Hermes.perfSpikes = {}
    Hermes.perfSpikeLog = {}
    Hermes.perfSpikeMs = spikeMs
    Hermes.perfStarted = GetTime()
    Hermes.PerfActive = true
    Hermes.perfLastMarkerCount = nil
    Hermes.perfLastCandidates = nil
    Hermes.perfLastVisible = nil
    if Hermes.Compass and Hermes.Compass.RequestRefresh then
        Hermes.Compass.RequestRefresh("soon")
    end
    Hermes.Print(string.format(
        "Profiling %ds (spike >= %.1f ms). Keep the compass open and walk a bit.",
        seconds,
        spikeMs
    ))
    if Hermes.perfTicker then
        Hermes.perfTicker:Cancel()
        Hermes.perfTicker = nil
    end
    if C_Timer and C_Timer.NewTimer then
        Hermes.perfTicker = C_Timer.NewTimer(seconds, FinishPerf)
    elseif C_Timer and C_Timer.After then
        C_Timer.After(seconds, FinishPerf)
    end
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
    elseif command == "profile" then
        local action, name = strmatch(strtrim(rest or ""), "^(%S*)%s*(.-)$")
        action = strlower(action or "")
        name = strtrim(name or "")
        if action == "save" then
            Hermes.SaveProfile(name)
        elseif action == "load" then
            Hermes.LoadProfile(name)
        elseif action == "delete" then
            Hermes.DeleteProfile(name)
        elseif action == "list" or action == "" then
            local names = Hermes.ListProfiles()
            if #names == 0 then
                Hermes.Print("No saved profiles.")
            else
                Hermes.Print("Profiles: " .. table.concat(names, ", ") .. ".")
            end
            if action == "" then
                Hermes.Print("Usage: /hermes profile save|load|delete <name>")
            end
        else
            Hermes.Print("Usage: /hermes profile save|load|delete <name>")
        end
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
    elseif command == "perf" then
        local seconds, spikeMs = strmatch(strtrim(rest or ""), "^(%S*)%s*(%S*)$")
        Hermes.StartPerf(seconds, spikeMs)
    else
        Hermes.Print("Commands: toggle, lock, reset, distance <yards|0>, opacity <10-100>, cluster <yards|on|off>, fov <degrees>, width <pixels>, theme <name>, profile save|load|delete <name>, track <type>, perf [seconds].")
    end
end

SLASH_HERMES1 = "/hermes"
SLASH_HERMES2 = "/hermescompass"
SlashCmdList.HERMES = SlashCommand

local function SolidFill(texture, red, green, blue, alpha)
    if texture.SetColorTexture then
        texture:SetColorTexture(red, green, blue, alpha)
    else
        texture:SetTexture("Interface\\Buttons\\WHITE8X8")
        texture:SetVertexColor(red, green, blue, alpha)
    end
end

local function Checkbox(parent, label)
    local button = CreateFrame("CheckButton", nil, parent)
    button:SetSize(26, 26)
    button:SetNormalTexture("Interface\\Buttons\\UI-CheckBox-Up")
    button:SetPushedTexture("Interface\\Buttons\\UI-CheckBox-Down")
    button:SetHighlightTexture("Interface\\Buttons\\UI-CheckBox-Highlight")
    button:SetCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check")
    local text = button:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    text:SetPoint("LEFT", button, "RIGHT", 4, 0)
    text:SetText(label)
    button.label = text
    return button
end

local function Slider(parent, label, width, low, high, step)
    local slider = CreateFrame("Slider", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    slider:SetOrientation("HORIZONTAL")
    slider:SetSize(width, 16)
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
        slider:SetBackdropColor(1, 1, 1, 0.12)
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

local function Header(parent, text)
    local font = parent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    font:SetText(text)
    return font
end

local function Note(parent, text, width)
    local font = parent:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    font:SetWidth(width or 460)
    font:SetJustifyH("LEFT")
    font:SetSpacing(2)
    font:SetText(text)
    return font
end

local function PanelButton(parent, label, width)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetSize(width or 80, 24)
    button:SetText(label)
    return button
end

local function ThemeButton(parent, themeId)
    local theme = Hermes.Themes[themeId]
    local button = CreateFrame("Button", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    button:SetSize(108, 24)
    if button.SetBackdrop then
        button:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            edgeSize = 1,
        })
        button:SetBackdropColor(1, 1, 1, 0.06)
        button:SetBackdropBorderColor(1, 1, 1, 0.12)
    else
        local background = button:CreateTexture(nil, "BACKGROUND")
        background:SetAllPoints()
        SolidFill(background, 1, 1, 1, 0.06)
        button.background = background
    end
    local text = button:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    text:SetPoint("CENTER")
    text:SetText(themeId == "custom" and "Custom" or (theme and theme.label) or themeId)
    button.label = text
    button.themeId = themeId
    return button
end

local function SetSwatchColor(texture, color)
    local red, green, blue, alpha = 1, 1, 1, 1
    if type(color) == "table" then
        red, green, blue, alpha = color[1] or 1, color[2] or 1, color[3] or 1, color[4] or 1
    end
    if texture.SetColorTexture then
        texture:SetColorTexture(red, green, blue, alpha)
    else
        texture:SetTexture("Interface\\Buttons\\WHITE8X8")
        texture:SetVertexColor(red, green, blue, alpha)
    end
end

local function OpenThemeColorPicker(colorKey, onChanged)
    local theme = Hermes.EnsureCustomTheme()
    local color = theme[colorKey] or { 1, 1, 1, 1 }
    local previous = CloneColor(color)

    local function apply(red, green, blue, alpha)
        theme[colorKey] = {
            Hermes.Clamp(red, 0, 1),
            Hermes.Clamp(green, 0, 1),
            Hermes.Clamp(blue, 0, 1),
            Hermes.Clamp(alpha, 0, 1),
        }
        if onChanged then
            onChanged()
        end
    end

    local function readOpacity()
        if ColorPickerFrame.GetColorAlpha then
            return ColorPickerFrame:GetColorAlpha()
        end
        if OpacitySliderFrame and OpacitySliderFrame.GetValue then
            return 1 - OpacitySliderFrame:GetValue()
        end
        return color[4] or 1
    end

    local function changed()
        local red, green, blue = ColorPickerFrame:GetColorRGB()
        apply(red, green, blue, readOpacity())
    end

    local function cancelled()
        apply(previous[1], previous[2], previous[3], previous[4])
    end

    if ColorPickerFrame.SetupColorPickerAndShow then
        ColorPickerFrame:SetupColorPickerAndShow({
            r = color[1],
            g = color[2],
            b = color[3],
            opacity = color[4],
            hasOpacity = true,
            swatchFunc = changed,
            opacityFunc = changed,
            cancelFunc = cancelled,
        })
        return
    end

    ColorPickerFrame.func = changed
    ColorPickerFrame.opacityFunc = changed
    ColorPickerFrame.cancelFunc = cancelled
    ColorPickerFrame.hasOpacity = true
    ColorPickerFrame.opacity = 1 - (color[4] or 1)
    ColorPickerFrame:SetColorRGB(color[1], color[2], color[3])
    if OpacitySliderFrame and OpacitySliderFrame.SetValue then
        OpacitySliderFrame:SetValue(ColorPickerFrame.opacity)
    end
    ColorPickerFrame:Show()
end

local function ColorRow(parent, label, colorKey, onChanged)
    local row = CreateFrame("Frame", nil, parent)
    row:SetSize(220, 24)
    local text = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    text:SetPoint("LEFT", 0, 0)
    text:SetText(label)
    local swatch = CreateFrame("Button", nil, row)
    swatch:SetSize(44, 18)
    swatch:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    local border = swatch:CreateTexture(nil, "BACKGROUND")
    border:SetAllPoints()
    SolidFill(border, 0, 0, 0, 0.9)
    local fill = swatch:CreateTexture(nil, "ARTWORK")
    fill:SetPoint("TOPLEFT", 1, -1)
    fill:SetPoint("BOTTOMRIGHT", -1, 1)
    SetSwatchColor(fill, { 1, 1, 1, 1 })
    swatch.fill = fill
    swatch.colorKey = colorKey
    swatch:SetScript("OnClick", function()
        Hermes.BeginCustomEdit()
        OpenThemeColorPicker(colorKey, onChanged)
        if Hermes.Compass and Hermes.Compass.ApplyTheme then
            Hermes.Compass.ApplyTheme()
        end
        RefreshSettings()
    end)
    row.swatch = swatch
    row.label = text
    return row
end

local function EditBox(parent, width)
    local box = CreateFrame("EditBox", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    box:SetSize(width, 24)
    box:SetAutoFocus(false)
    box:SetFontObject(GameFontHighlight)
    box:SetTextInsets(8, 8, 0, 0)
    if box.SetBackdrop then
        box:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            edgeSize = 1,
            insets = { left = 0, right = 0, top = 0, bottom = 0 },
        })
        box:SetBackdropColor(0, 0, 0, 0.4)
        box:SetBackdropBorderColor(1, 1, 1, 0.18)
    end
    box:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)
    box:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
    end)
    return box
end

local function PaintThemeButton(button, active)
    if button.SetBackdropColor then
        button:SetBackdropColor(1, 1, 1, active and 0.18 or 0.05)
        button:SetBackdropBorderColor(1, 0.86, 0.55, active and 0.55 or 0.10)
    elseif button.background then
        SolidFill(button.background, 1, 1, 1, active and 0.18 or 0.05)
    end
    if active then
        button.label:SetTextColor(1, 0.9, 0.65)
    else
        button.label:SetTextColor(0.82, 0.82, 0.82)
    end
end

function Hermes.Settings.Build(panel)
    local PAD = 18
    local COL = 230
    local SLIDER_W = 300
    local TEXT_W = 470

    local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 6, -8)
    scroll:SetPoint("BOTTOMRIGHT", -28, 8)

    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(520, 2000)
    scroll:SetScrollChild(content)

    local cursor = -PAD
    local function Place(frame, x, height)
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", content, "TOPLEFT", x or PAD, cursor)
        cursor = cursor - (height or 0)
    end
    local function Gap(amount)
        cursor = cursor - (amount or 10)
    end
    local function Rule()
        local line = content:CreateTexture(nil, "ARTWORK")
        SolidFill(line, 1, 1, 1, 0.08)
        line:SetSize(TEXT_W, 1)
        Place(line, PAD, 1)
        Gap(14)
        return line
    end
    local function Section(title)
        Gap(6)
        local header = Header(content, title)
        Place(header, PAD, 18)
        Gap(6)
        return header
    end

    local title = content:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetText("Hermes")
    Place(title, PAD, 22)
    local version = Hermes.AddonVersion()
    if version ~= "" then
        local versionText = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        versionText:SetText("v" .. version)
        versionText:SetTextColor(0.65, 0.65, 0.65)
        versionText:ClearAllPoints()
        versionText:SetPoint("LEFT", title, "RIGHT", 8, 0)
    end
    Gap(4)
    local intro = Note(content, "Icons follow your facing. Trim tracked types or distance when the bar gets crowded.", TEXT_W)
    Place(intro, PAD, 32)

    local show = Checkbox(content, "Show compass")
    Place(show, PAD, 0)
    local lock = Checkbox(content, "Lock position")
    lock:ClearAllPoints()
    lock:SetPoint("TOPLEFT", content, "TOPLEFT", PAD + COL, cursor)
    Gap(34)
    Rule()

    Section("Theme")
    local themeButtons = {}
    local themeStart = cursor
    for index = 1, #Hermes.ThemeList do
        local column = (index - 1) % 4
        local row = math.floor((index - 1) / 4)
        local button = ThemeButton(content, Hermes.ThemeList[index])
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", content, "TOPLEFT", PAD + column * 116, themeStart - row * 30)
        themeButtons[#themeButtons + 1] = button
    end
    cursor = themeStart - math.ceil(#Hermes.ThemeList / 4) * 30
    Gap(8)
    Rule()

    Section("Customize")
    local customizeNote = Note(content, "Changing a color switches to Custom. Built-in themes stay untouched.", TEXT_W)
    Place(customizeNote, PAD, 28)

    local function RefreshThemeSwatches()
        local current = Hermes.settingsWidgets
        if not current or not current.colorRows then return end
        local theme = Hermes.ActiveTheme and Hermes.ActiveTheme() or Hermes.Themes.dusk
        for index = 1, #current.colorRows do
            local row = current.colorRows[index]
            SetSwatchColor(row.swatch.fill, theme[row.swatch.colorKey])
        end
    end

    local colorRows = {}
    local colorStart = cursor
    for index = 1, #THEME_COLOR_KEYS do
        local entry = THEME_COLOR_KEYS[index]
        local column = (index - 1) % 2
        local row = math.floor((index - 1) / 2)
        local colorRow = ColorRow(content, entry.label, entry.key, function()
            if Hermes.Compass and Hermes.Compass.ApplyTheme then
                Hermes.Compass.ApplyTheme()
            end
            RefreshThemeSwatches()
            if Hermes.settingsWidgets then
                local themes = Hermes.settingsWidgets.themes
                for themeIndex = 1, #themes do
                    PaintThemeButton(themes[themeIndex], themes[themeIndex].themeId == Hermes.db.theme)
                end
            end
        end)
        colorRow:ClearAllPoints()
        colorRow:SetPoint("TOPLEFT", content, "TOPLEFT", PAD + column * COL, colorStart - row * 28)
        colorRows[#colorRows + 1] = colorRow
    end
    cursor = colorStart - math.ceil(#THEME_COLOR_KEYS / 2) * 28
    Gap(8)
    Rule()

    Section("Bar")
    local function PlaceSlider(slider)
        Gap(16)
        Place(slider, PAD + 8, 22)
        Gap(12)
    end
    local width = Slider(content, "Width", SLIDER_W, 200, 2000, 10)
    PlaceSlider(width)
    local barThickness = Slider(content, "Thickness", SLIDER_W, 1, 12, 1)
    PlaceSlider(barThickness)
    local iconSize = Slider(content, "Icon size", SLIDER_W, 12, 48, 1)
    PlaceSlider(iconSize)
    local fontSize = Slider(content, "Direction text", SLIDER_W, 8, 24, 1)
    PlaceSlider(fontSize)
    local fov = Slider(content, "Facing window", SLIDER_W, 20, 360, 5)
    PlaceSlider(fov)
    local range = Slider(content, "Maximum distance", SLIDER_W, 0, 5000, 25)
    PlaceSlider(range)
    local opacity = Slider(content, "Opacity", SLIDER_W, 10, 100, 5)
    PlaceSlider(opacity)
    Gap(2)
    Rule()

    Section("Tracked icons")
    local filterNote = Note(content, "Quest objective kinds stay separate so each spawn type can be toggled. Available quests, townsfolk, and POIs start off.", TEXT_W)
    Place(filterNote, PAD, 36)
    local filters = {}
    local filterStart = cursor
    for index = 1, #Hermes.FilterList do
        local entry = Hermes.FilterList[index]
        local column = (index - 1) % 2
        local row = math.floor((index - 1) / 2)
        local button = Checkbox(content, entry.label)
        button.filterKey = entry.key
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", content, "TOPLEFT", PAD + column * COL, filterStart - row * 28)
        filters[entry.key] = button
    end
    cursor = filterStart - math.ceil(#Hermes.FilterList / 2) * 28
    Gap(8)
    Rule()

    Section("Quest spawns")
    local clusterNote = Note(content, "Far spawns of one objective share an icon. Closer than this range, each spawn stands alone.", TEXT_W)
    Place(clusterNote, PAD, 32)
    local cluster = Checkbox(content, "Group distant quest spawns")
    Place(cluster, PAD, 30)
    local clusterRange = Slider(content, "Separate within", SLIDER_W, 20, 500, 10)
    PlaceSlider(clusterRange)
    Gap(4)
    local afterCluster = cursor

    local waynotesHeader = Header(content, "Waynotes")
    local waynotesNote = Note(content, "Numbered badges for steps currently listed on the Waynotes tracker.", TEXT_W)
    local waynotesSteps = Checkbox(content, "Show Waynotes steps")
    local waynotesRule = content:CreateTexture(nil, "ARTWORK")
    SolidFill(waynotesRule, 1, 1, 1, 0.08)
    waynotesRule:SetSize(TEXT_W, 1)

    local profilesHeader = Header(content, "Profiles")
    local profilesNote = Note(content, "Save theme, filters, and bar settings under a name. Reset keeps your profiles.", TEXT_W)
    local profileName = EditBox(content, 320)
    local profileSave = PanelButton(content, "Save", 64)
    local profileLoad = PanelButton(content, "Load", 64)
    local profileDelete = PanelButton(content, "Delete", 70)
    local profilePrev = PanelButton(content, "<", 28)
    local profileNext = PanelButton(content, ">", 28)
    local profileStatus = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    profileStatus:SetWidth(280)
    profileStatus:SetJustifyH("LEFT")
    profileStatus:SetText("No saved profiles.")
    local footerRule = content:CreateTexture(nil, "ARTWORK")
    SolidFill(footerRule, 1, 1, 1, 0.08)
    footerRule:SetSize(TEXT_W, 1)
    local reset = PanelButton(content, "Reset to defaults", 150)

    local function LayoutTail(waynotesReady)
        cursor = afterCluster
        if waynotesReady then
            Gap(6)
            Place(waynotesHeader, PAD, 18)
            Gap(6)
            Place(waynotesNote, PAD, 28)
            Place(waynotesSteps, PAD, 30)
            Gap(6)
            Place(waynotesRule, PAD, 1)
            Gap(14)
            waynotesHeader:Show()
            waynotesNote:Show()
            waynotesSteps:Show()
            waynotesRule:Show()
        else
            waynotesHeader:Hide()
            waynotesNote:Hide()
            waynotesSteps:Hide()
            waynotesRule:Hide()
            Gap(6)
        end

        Place(profilesHeader, PAD, 18)
        Gap(6)
        Place(profilesNote, PAD, 28)
        Place(profileName, PAD, 30)
        Place(profileSave, PAD, 0)
        profileLoad:ClearAllPoints()
        profileLoad:SetPoint("LEFT", profileSave, "RIGHT", 8, 0)
        profileDelete:ClearAllPoints()
        profileDelete:SetPoint("LEFT", profileLoad, "RIGHT", 8, 0)
        Gap(32)
        Place(profilePrev, PAD, 0)
        profileNext:ClearAllPoints()
        profileNext:SetPoint("LEFT", profilePrev, "RIGHT", 6, 0)
        profileStatus:ClearAllPoints()
        profileStatus:SetPoint("LEFT", profileNext, "RIGHT", 10, 0)
        Gap(32)
        Gap(8)
        Place(footerRule, PAD, 1)
        Gap(14)
        Place(reset, PAD, 28)
        Gap(24)
        content:SetHeight(math.max(640, -cursor + 20))
    end

    local widgets = {
        show = show,
        lock = lock,
        width = width,
        barThickness = barThickness,
        iconSize = iconSize,
        fontSize = fontSize,
        fov = fov,
        range = range,
        opacity = opacity,
        cluster = cluster,
        clusterRange = clusterRange,
        waynotesHeader = waynotesHeader,
        waynotesNote = waynotesNote,
        waynotesSteps = waynotesSteps,
        waynotesRule = waynotesRule,
        profilesHeader = profilesHeader,
        profilesNote = profilesNote,
        profileName = profileName,
        profileSave = profileSave,
        profileLoad = profileLoad,
        profileDelete = profileDelete,
        profilePrev = profilePrev,
        profileNext = profileNext,
        profileStatus = profileStatus,
        reset = reset,
        themes = themeButtons,
        colorRows = colorRows,
        filters = filters,
        content = content,
        LayoutTail = LayoutTail,
        RefreshThemeSwatches = RefreshThemeSwatches,
    }
    Hermes.settingsWidgets = widgets
    LayoutTail(Hermes.WaynotesReady and Hermes.WaynotesReady())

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
    barThickness:SetScript("OnValueChanged", guarded(function(_, value)
        Hermes.db.barThickness = Hermes.Clamp(math.floor(value + 0.5), 1, 12)
        barThickness.caption:SetText("Thickness: " .. Hermes.db.barThickness)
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
    fontSize:SetScript("OnValueChanged", guarded(function(_, value)
        Hermes.db.fontSize = Hermes.Clamp(math.floor(value + 0.5), 8, 24)
        fontSize.caption:SetText("Direction text: " .. Hermes.db.fontSize)
        if Hermes.Compass then
            if Hermes.Compass.Layout then
                Hermes.Compass.Layout()
            end
            if Hermes.Compass.ApplyTheme then
                Hermes.Compass.ApplyTheme()
            end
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
    waynotesSteps:SetScript("OnClick", function(self)
        if widgets.silent then return end
        Hermes.db.waynotesSteps = self:GetChecked() and true or false
        if Hermes.Compass and Hermes.Compass.RequestRefresh then
            Hermes.Compass.RequestRefresh("hard")
        end
        Hermes.Print(Hermes.db.waynotesSteps and "Waynotes steps shown." or "Waynotes steps hidden.")
    end)
    local function ProfileNameText()
        return strtrim(profileName:GetText() or "")
    end
    profileSave:SetScript("OnClick", function()
        Hermes.SaveProfile(ProfileNameText())
    end)
    profileLoad:SetScript("OnClick", function()
        Hermes.LoadProfile(ProfileNameText())
    end)
    profileDelete:SetScript("OnClick", function()
        Hermes.DeleteProfile(ProfileNameText())
    end)
    local function CycleProfile(delta)
        local names = Hermes.ListProfiles()
        if #names == 0 then return end
        local currentName = ProfileNameText()
        if currentName == "" then
            currentName = Hermes.db.profileName or ""
        end
        local index = 1
        for nameIndex = 1, #names do
            if names[nameIndex] == currentName then
                index = nameIndex
                break
            end
        end
        index = ((index - 1 + delta) % #names) + 1
        profileName:SetText(names[index])
        widgets.profileStatus:SetText(string.format("Profile %d of %d: %s", index, #names, names[index]))
    end
    profilePrev:SetScript("OnClick", function()
        CycleProfile(-1)
    end)
    profileNext:SetScript("OnClick", function()
        CycleProfile(1)
    end)
    reset:SetScript("OnClick", function()
        Hermes.ResetDefaults()
    end)

    function Hermes.RefreshSettingsWidgets()
        if not Hermes.db or not Hermes.settingsWidgets then return end
        local current = Hermes.settingsWidgets
        current.silent = true
        current.show:SetChecked(Hermes.db.shown)
        current.lock:SetChecked(Hermes.db.locked)
        current.width:SetValue(Hermes.db.width)
        current.barThickness:SetValue(Hermes.db.barThickness or 3)
        current.iconSize:SetValue(Hermes.db.iconSize)
        current.fontSize:SetValue(Hermes.db.fontSize or 11)
        current.fov:SetValue(Hermes.db.fov)
        current.range:SetValue(Hermes.db.range)
        current.opacity:SetValue((Hermes.db.opacity or 1) * 100)
        current.cluster:SetChecked(Hermes.db.cluster)
        current.clusterRange:SetValue(Hermes.db.clusterRange or 120)
        current.width.caption:SetText("Width: " .. Hermes.db.width)
        current.barThickness.caption:SetText("Thickness: " .. (Hermes.db.barThickness or 3))
        current.iconSize.caption:SetText("Icon size: " .. Hermes.db.iconSize)
        current.fontSize.caption:SetText("Direction text: " .. (Hermes.db.fontSize or 11))
        current.fov.caption:SetText("Facing window: " .. Hermes.db.fov .. " degrees")
        if Hermes.db.range <= 0 then
            current.range.caption:SetText("Maximum distance: no limit")
        else
            current.range.caption:SetText("Maximum distance: " .. Hermes.db.range .. " yards")
        end
        current.opacity.caption:SetText("Opacity: " .. math.floor((Hermes.db.opacity or 1) * 100 + 0.5) .. "%")
        current.clusterRange.caption:SetText("Separate within: " .. (Hermes.db.clusterRange or 120) .. " yards")
        if not current.profileName:HasFocus() then
            current.profileName:SetText(Hermes.db.profileName or "")
        end
        local names = Hermes.ListProfiles()
        if #names == 0 then
            current.profileStatus:SetText("No saved profiles.")
        else
            local active = Hermes.db.profileName or ""
            local index = 0
            for nameIndex = 1, #names do
                if names[nameIndex] == active then
                    index = nameIndex
                    break
                end
            end
            if index > 0 then
                current.profileStatus:SetText(string.format("Profile %d of %d: %s", index, #names, names[index]))
            else
                current.profileStatus:SetText(#names .. " saved profile" .. (#names == 1 and "" or "s") .. ".")
            end
        end
        local waynotesReady = Hermes.WaynotesReady and Hermes.WaynotesReady()
        if current.LayoutTail then
            current.LayoutTail(waynotesReady)
        end
        if waynotesReady and current.waynotesSteps then
            current.waynotesSteps:SetChecked(Hermes.db.waynotesSteps ~= false)
        end
        for index = 1, #current.themes do
            local button = current.themes[index]
            PaintThemeButton(button, button.themeId == Hermes.db.theme)
        end
        if current.RefreshThemeSwatches then
            current.RefreshThemeSwatches()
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
    Hermes.settingsPanel = panel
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
    SafeRegister("ADDON_LOADED")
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
    events:SetScript("OnEvent", function(_, event, name)
        if event == "ADDON_LOADED" then
            if name == "Waynotes" and Hermes.RefreshSettingsWidgets then
                Hermes.RefreshSettingsWidgets()
            end
            return
        end
        if Hermes.Compass and Hermes.Compass.RequestRefresh then
            -- Quest log, vignette, and area-POI events fire constantly. The
            -- collect interval picks those up. Only a real context change
            -- jumps the queue, and only a new area drops the pin cache.
            if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
                Hermes.Compass.RequestRefresh("hard")
            elseif event == "USER_WAYPOINT_UPDATED" or event == "GROUP_ROSTER_UPDATE"
                or event == "SUPER_TRACKING_CHANGED" or event == "PLAYER_DEAD"
                or event == "PLAYER_UNGHOST" then
                Hermes.Compass.RequestRefresh("soon")
            end
        end
    end)
end
