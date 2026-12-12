local _, Hermes = ...

Hermes.Sources = {}

local reported = {}

local function Guard(name, callback)
    local ok, err = pcall(callback)
    if not ok and not reported[name] then
        reported[name] = true
        Hermes.Print(name .. " failed: " .. tostring(err))
    end
end

local function TimedGuard(name, callback)
    if Hermes.PerfActive and Hermes.PerfAdd and debugprofilestop then
        local start = debugprofilestop()
        Guard(name, callback)
        Hermes.PerfAdd("collect:" .. name, debugprofilestop() - start)
        return
    end
    Guard(name, callback)
end

local function AddonLoaded(name)
    if C_AddOns and C_AddOns.IsAddOnLoaded then
        return C_AddOns.IsAddOnLoaded(name)
    end
    if IsAddOnLoaded then
        return IsAddOnLoaded(name)
    end
    return false
end

local function Snapshot(texture)
    if not texture or not texture.GetTexture then return nil end
    local atlas
    if texture.GetAtlas then
        local ok, value = pcall(texture.GetAtlas, texture)
        if ok and type(value) == "string" and value ~= "" then
            atlas = value
        end
    end
    local path = texture:GetTexture()
    if not atlas and (path == nil or path == "") then return nil end
    local coords
    if texture.GetTexCoord then
        local packed = { texture:GetTexCoord() }
        if packed[1] then
            coords = packed
        end
    end
    local red, green, blue = texture:GetVertexColor()
    return {
        atlas = atlas,
        texture = path,
        coords = coords,
        r = red or 1,
        g = green or 1,
        b = blue or 1,
        a = 1,
    }
end

-- Weak caches so TTL refreshes do not re-Snapshot every Questie pin texture.
local captureCache = setmetatable({}, { __mode = "k" })
local kindCache = setmetatable({}, { __mode = "k" })

local function Capture(frame)
    if type(frame) ~= "table" then return nil end
    local cached = captureCache[frame]
    if cached ~= nil then
        if cached == false then
            return nil
        end
        return cached.icon, cached.overlay
    end
    local icon
    if frame.texture and frame.texture.GetTexture then
        icon = Snapshot(frame.texture)
    end
    if not icon and frame.icon and frame.icon.GetTexture then
        icon = Snapshot(frame.icon)
    end
    if not icon and frame.GetRegions then
        local regions = { frame:GetRegions() }
        for index = 1, #regions do
            local region = regions[index]
            if region and region ~= frame.glowTexture and region ~= frame.arrow and region ~= frame.overlayTexture then
                icon = Snapshot(region)
                if icon then break end
            end
        end
    end
    if not icon then
        captureCache[frame] = false
        return nil
    end
    local overlay
    if frame.overlayTexture and frame.overlayTexture.IsShown and frame.overlayTexture:IsShown() then
        overlay = Snapshot(frame.overlayTexture)
    end
    captureCache[frame] = { icon = icon, overlay = overlay }
    return icon, overlay
end

local function TexturePath(texture)
    if not texture or not texture.GetTexture then return "" end
    local path = texture:GetTexture()
    if type(path) ~= "string" then return "" end
    return path:lower()
end

-- Questie stamps data.Type on each pin. Gathering nodes, waypoints, and guide
-- icons are recognized from the frame or the texture path.
local function ClassifyFrame(frame)
    if type(frame) ~= "table" then return "other" end
    local cached = kindCache[frame]
    if cached then
        return cached
    end
    local kind = "other"
    if frame.nodeType then
        kind = "node"
    elseif type(frame.uid) == "table" then
        kind = "waypoint"
    else
        local data = frame.data
        if type(data) == "table" and type(data.Type) == "string" then
            local iconType = data.Type
            if iconType == "available" then kind = "available"
            elseif iconType == "complete" then kind = "complete"
            elseif iconType == "manual" then kind = "townsfolk"
            elseif iconType == "monster" then kind = "questKill"
            elseif iconType == "object" then kind = "questObject"
            elseif iconType == "item" then kind = "questItem"
            elseif iconType == "event" then kind = "questEvent"
            end
        else
            local path = TexturePath(frame.texture)
            if path == "" then
                path = TexturePath(frame.icon)
            end
            if path:find("tomtom", 1, true) then kind = "waypoint"
            elseif path:find("rxpguides", 1, true) or path:find("restedxp", 1, true) then kind = "guide"
            elseif path:find("gathermate", 1, true) then kind = "node"
            elseif path:find("questie", 1, true) then
                if path:find("complete", 1, true) then kind = "complete"
                elseif path:find("available", 1, true) or path:find("repeatable", 1, true) then kind = "available"
                elseif path:find("slay", 1, true) then kind = "questKill"
                elseif path:find("loot", 1, true) then kind = "questItem"
                elseif path:find("event", 1, true) then kind = "questEvent"
                elseif path:find("object", 1, true) then kind = "questObject"
                else kind = "questObject"
                end
            end
        end
    end
    kindCache[frame] = kind
    return kind
end

local function PinName(frame)
    if type(frame) ~= "table" then return nil end
    if type(frame.title) == "string" and frame.title ~= "" then return frame.title end
    if type(frame.name) == "string" and frame.name ~= "" then return frame.name end
    if type(frame.Name) == "string" and frame.Name ~= "" then return frame.Name end
    if type(frame.data) == "table" then
        if type(frame.data.Name) == "string" and frame.data.Name ~= "" then return frame.data.Name end
        local manual = frame.data.ManualTooltipData
        if type(manual) == "table" and type(manual.Title) == "string" and manual.Title ~= "" then
            return manual.Title
        end
        if type(frame.data.title) == "string" and frame.data.title ~= "" then
            return frame.data.title
        end
    end
    if type(frame.waypoint) == "table" and type(frame.waypoint.title) == "string" and frame.waypoint.title ~= "" then
        return frame.waypoint.title
    end
    if type(frame.uid) == "table" and type(frame.uid.title) == "string" and frame.uid.title ~= "" then
        return frame.uid.title
    end
end

local function TexKey(icon)
    return tostring(icon.atlas or icon.texture or "?")
end

local function GroupInfo(frame, kind)
    local grouped = kind == "questKill" or kind == "questObject" or kind == "questItem"
        or kind == "questEvent" or kind == "complete" or kind == "available"
    if not grouped or type(frame) ~= "table" or type(frame.data) ~= "table" then
        return nil
    end
    local data = frame.data
    local questId = data.Id
    local quest = data.QuestData
    if type(questId) ~= "number" and type(quest) == "table" then
        questId = quest.Id or quest.id
    end
    if type(questId) ~= "number" then return nil end
    local objective = data.ObjectiveData
    local objectiveName
    local itemId
    if type(objective) == "table" then
        if type(objective.Description) == "string" and objective.Description ~= "" then
            objectiveName = objective.Description
        elseif type(objective.text) == "string" and objective.text ~= "" then
            objectiveName = objective.text
        end
        if objective.Type == "item" and type(objective.Id) == "number" then
            itemId = objective.Id
        end
    end
    local questName
    if type(quest) == "table" then
        questName = quest.name or quest.Name
        if questName == "" then questName = nil end
    end
    local key
    if kind == "complete" or kind == "available" then
        key = kind .. ":" .. questId
    else
        local index = data.ObjectiveIndex
        if type(index) ~= "number" and type(objective) == "table" then
            index = objective.Index
        end
        key = kind .. ":" .. questId .. ":" .. tostring(index or 0)
    end
    return key, objectiveName, questName, questId, itemId
end

local function Add(out, seen, space, x, y, instanceID, icon, overlay, name, scale, kind, groupKey, objectiveName, questName, questId, itemId)
    if x == nil or y == nil or not icon then return end
    local spaceName = space and tostring(space) or "raw"
    local key = spaceName .. ":" .. math.floor(x / 8 + 0.5) .. ":" .. math.floor(y / 8 + 0.5) .. ":" .. TexKey(icon)
    local existing = seen[key]
    if objectiveName and objectiveName ~= "" then
        name = objectiveName
    end
    if existing then
        if (not existing.name or existing.name == "") and name and name ~= "" then
            existing.name = name
        end
        if not existing.groupKey and groupKey then
            existing.groupKey = groupKey
        end
        if not existing.questName and questName then
            existing.questName = questName
        end
        if not existing.questId and questId then
            existing.questId = questId
        end
        if not existing.itemId and itemId then
            existing.itemId = itemId
        end
        return
    end
    local marker = {
        x = x,
        y = y,
        instanceID = instanceID,
        space = space,
        icon = icon,
        overlay = overlay,
        name = name,
        scale = scale,
        kind = kind or "other",
        groupKey = groupKey,
        questName = questName,
        questId = questId,
        itemId = itemId,
        id = string.format("%s:%d:%d:%s", spaceName, math.floor(x + 0.5), math.floor(y + 0.5), TexKey(icon)),
    }
    seen[key] = marker
    out[#out + 1] = marker
    return marker
end

local function SameInstance(pinInstance, playerInstance)
    return type(pinInstance) == "number" and type(playerInstance) == "number" and pinInstance == playerInstance
end

local function ScanPins(pinTable, hbd, playerInstance, out, seen)
    if type(pinTable) ~= "table" or type(playerInstance) ~= "number" then return end
    for frame, data in pairs(pinTable) do
        if type(data) == "table" and type(data.x) == "number" and type(data.y) == "number" and SameInstance(data.instanceID, playerInstance) then
            local kind = ClassifyFrame(frame)
            if Hermes.TrackKind(kind) then
                local icon, overlay = Capture(frame)
                if icon then
                    local groupKey, objectiveName, questName, questId, itemId = GroupInfo(frame, kind)
                    Add(out, seen, hbd, data.x, data.y, data.instanceID, icon, overlay, PinName(frame), nil, kind, groupKey, objectiveName, questName, questId, itemId)
                end
            end
        end
    end
end

local function ScanPinLibrary(pins, hbd, out, seen)
    if type(pins) ~= "table" or not hbd then return end
    local _, _, playerInstance = Hermes.PlayerPosition(hbd)
    -- Minimap pins are enough for the compass. Worldmap pins mostly duplicate
    -- the same Questie icons and roughly doubled Capture() cost.
    ScanPins(pins.minimapPins, hbd, playerInstance, out, seen)
end

-- Questie pin Capture() dominates Collect. Reuse the last scan for a few
-- seconds; quest pins do not need sub-second refresh for a compass.
local addonPinCache = {
    at = 0,
    markers = nil,
}
local ADDON_PIN_TTL = 8.0

local function AppendCached(out, seen, markers)
    if type(markers) ~= "table" then return end
    for index = 1, #markers do
        local marker = markers[index]
        local key = marker.id
        if key and not seen[key] then
            seen[key] = marker
            out[#out + 1] = marker
        end
    end
end

local function CollectAddonPins(out, seen)
    local now = GetTime and GetTime() or 0
    if type(addonPinCache.markers) == "table" and (now - (addonPinCache.at or 0)) < ADDON_PIN_TTL then
        AppendCached(out, seen, addonPinCache.markers)
        return
    end

    local batch = {}
    local batchSeen = {}
    -- The same pin table can appear as Questie's module and as a LibStub
    -- HereBeDragons-Pins library. Capture() is expensive; only scan once.
    local scanned = {}
    local function scanOnce(pins, hbd)
        if type(pins) ~= "table" or not hbd or scanned[pins] then
            return
        end
        scanned[pins] = true
        ScanPinLibrary(pins, hbd, batch, batchSeen)
    end

    -- Questie 12.8+ no longer registers HereBeDragons with LibStub.
    if Hermes.QuestieHBDPins and Hermes.QuestieHBD then
        scanOnce(Hermes.QuestieHBDPins(), Hermes.QuestieHBD())
    end
    if LibStub and LibStub.IterateLibraries then
        for major, lib in LibStub:IterateLibraries() do
            if type(major) == "string" and strfind(major, "HereBeDragons", 1, true) and strfind(major, "-Pins-", 1, true) and type(lib) == "table" then
                local hbd = LibStub(major:gsub("%-Pins", ""), true)
                scanOnce(lib, hbd)
            end
        end
    end

    addonPinCache.markers = batch
    addonPinCache.at = now
    AppendCached(out, seen, batch)
end

-- Map percent to world yards. Uses the same HereBeDragons object the player
-- position will be read from. GetWorldPosFromMapPos is only used when no
-- HereBeDragons is loaded, and its axes are swapped into that same order.
local function MapToWorld(hbd, uiMapID, mapX, mapY)
    if not uiMapID or not mapX or not mapY then return nil end
    if hbd and hbd.GetWorldCoordinatesFromZone then
        local x, y, instanceID = hbd:GetWorldCoordinatesFromZone(mapX, mapY, uiMapID)
        if x and y then
            return x, y, instanceID, hbd
        end
        return nil
    end
    if C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D then
        local continent, world = C_Map.GetWorldPosFromMapPos(uiMapID, CreateVector2D(mapX, mapY))
        if world and world.GetXY then
            local top, left = world:GetXY()
            if left ~= nil and top ~= nil then
                return left, top, continent, nil
            end
        end
    end
end

local function VecXY(vector)
    if not vector then return nil, nil end
    if type(vector.GetXY) == "function" then
        return vector:GetXY()
    end
    return vector.x, vector.y
end

local function NativeIcon(atlas, texture, red, green, blue)
    return {
        atlas = atlas,
        texture = texture,
        r = red or 1,
        g = green or 1,
        b = blue or 1,
        a = 1,
    }
end

local function AddMapPoint(out, seen, hbd, uiMapID, mapX, mapY, icon, name, scale, kind, questId)
    if not Hermes.TrackKind(kind) then return end
    local x, y, instanceID, space = MapToWorld(hbd, uiMapID, mapX, mapY)
    if x == nil or y == nil then return end
    local _, _, playerInstance = Hermes.PlayerPosition(space)
    if not SameInstance(instanceID, playerInstance) then return end
    Add(out, seen, space, x, y, instanceID, icon, nil, name, scale, kind, nil, nil, nil, questId)
end

local function PlayerMap()
    if C_Map and C_Map.GetBestMapForUnit then
        return C_Map.GetBestMapForUnit("player")
    end
end

local function CollectAreaPOI(out, seen, hbd, mapID)
    if not mapID or not C_AreaPoiInfo or not C_AreaPoiInfo.GetAreaPOIForMap or not C_AreaPoiInfo.GetAreaPOIInfo then return end
    local ids = C_AreaPoiInfo.GetAreaPOIForMap(mapID)
    if type(ids) ~= "table" then return end
    for index = 1, #ids do
        local info = C_AreaPoiInfo.GetAreaPOIInfo(mapID, ids[index])
        if type(info) == "table" and info.position and type(info.atlasName) == "string" and info.atlasName ~= "" then
            local x, y = VecXY(info.position)
            if x ~= nil and y ~= nil then
                AddMapPoint(out, seen, hbd, mapID, x, y, NativeIcon(info.atlasName), info.name, nil, "poi")
            end
        end
    end
end

local function CollectVignettes(out, seen, hbd, mapID)
    if not mapID or not C_VignetteInfo or not C_VignetteInfo.GetVignettes then return end
    local list = C_VignetteInfo.GetVignettes()
    if type(list) ~= "table" then return end
    for index = 1, #list do
        local guid = list[index]
        local info = C_VignetteInfo.GetVignetteInfo and C_VignetteInfo.GetVignetteInfo(guid)
        local position = C_VignetteInfo.GetVignettePosition and C_VignetteInfo.GetVignettePosition(guid, mapID)
        if type(info) == "table" and position and not (info.onWorldMap == false and info.onMinimap == false) then
            local x, y = VecXY(position)
            if x ~= nil and y ~= nil and type(info.atlasName) == "string" and info.atlasName ~= "" then
                AddMapPoint(out, seen, hbd, mapID, x, y, NativeIcon(info.atlasName), info.name, nil, "vignette")
            end
        end
    end
end

local function CollectCorpse(out, seen, hbd, mapID)
    if not mapID or not UnitIsDeadOrGhost or not UnitIsDeadOrGhost("player") then return end
    local position
    if C_DeathInfo and C_DeathInfo.GetCorpseMapPosition then
        position = C_DeathInfo.GetCorpseMapPosition(mapID)
    elseif GetCorpseMapPosition then
        local x, y = GetCorpseMapPosition()
        if x and y then
            position = { x = x, y = y }
        end
    end
    if not position then return end
    local x, y = VecXY(position)
    if x == nil or y == nil then return end
    AddMapPoint(out, seen, hbd, mapID, x, y, NativeIcon("poi-graveyard-neutral", "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01"), "Corpse", nil, "corpse")
end

local function CollectWaypoint(out, seen, hbd)
    if not C_Map or not C_Map.GetUserWaypoint then return end
    local waypoint = C_Map.GetUserWaypoint()
    if type(waypoint) ~= "table" or not waypoint.uiMapID or not waypoint.position then return end
    local x, y = VecXY(waypoint.position)
    if x == nil or y == nil then return end
    AddMapPoint(out, seen, hbd, waypoint.uiMapID, x, y, NativeIcon("Waypoint-MapPin-Tracked", "Interface\\Icons\\INV_Misc_Map_01"), "Waypoint", nil, "waypoint")
end

local function QuestTitle(questID)
    if questID and C_QuestLog and C_QuestLog.GetTitleForQuestID then
        local title = C_QuestLog.GetTitleForQuestID(questID)
        if type(title) == "string" and title ~= "" then
            return title
        end
    end
    return "Quest"
end

local function CollectQuests(out, seen, hbd, mapID)
    if not mapID or AddonLoaded("Questie") or not C_QuestLog or not C_QuestLog.GetQuestsOnMap then return end
    local quests = C_QuestLog.GetQuestsOnMap(mapID)
    if type(quests) ~= "table" then return end
    local icon = NativeIcon("QuestNormal", "Interface\\GossipFrame\\AvailableQuestIcon")
    for index = 1, #quests do
        local quest = quests[index]
        if type(quest) == "table" then
            local x, y = quest.x, quest.y
            if not x and quest.position then
                x, y = VecXY(quest.position)
            end
            if x ~= nil and y ~= nil then
                AddMapPoint(out, seen, hbd, mapID, x, y, icon, QuestTitle(quest.questID), nil, "quest", quest.questID)
            end
        end
    end
end

local function EachGroupUnit(callback)
    if IsInRaid and IsInRaid() then
        local count = GetNumGroupMembers and GetNumGroupMembers() or 0
        for index = 1, count do
            callback("raid" .. index)
        end
        return
    end
    local count = 0
    if GetNumSubgroupMembers then
        count = GetNumSubgroupMembers() or 0
    elseif GetNumPartyMembers then
        count = GetNumPartyMembers() or 0
    end
    for index = 1, count do
        callback("party" .. index)
    end
end

-- GatherMate2 draws its own frames instead of HereBeDragons-Pins.
-- Minimap pins store world yards on x1/y1. World map pins store a zone and an encoded coord.
local function CollectGatherMatePin(frame, hbd, playerInstance, out, seen)
    if type(frame) ~= "table" or not frame.nodeType then return end
    local x, y, instanceID
    if type(frame.x1) == "number" and type(frame.y1) == "number" then
        x, y, instanceID = frame.x1, frame.y1, playerInstance
    elseif frame.coords and frame.zone and GatherMate2 and GatherMate2.DecodeLoc and hbd.GetWorldCoordinatesFromZone then
        local mapX, mapY = GatherMate2:DecodeLoc(frame.coords)
        if mapX ~= nil and mapY ~= nil then
            x, y, instanceID = hbd:GetWorldCoordinatesFromZone(mapX, mapY, frame.zone)
        end
    end
    if x == nil or y == nil or not SameInstance(instanceID, playerInstance) then return end
    local icon, overlay = Capture(frame)
    if not icon then return end
    local name = frame.title
    if type(name) ~= "string" or name == "" then
        name = PinName(frame)
    end
    Add(out, seen, hbd, x, y, instanceID, icon, overlay, name, nil, "node")
end

local function CollectGatherMate(out, seen)
    if not Hermes.TrackKind("node") then return end
    local gm = GatherMate2
    if not gm or not gm.HBD then return end
    local hbd = gm.HBD
    local _, _, playerInstance = Hermes.PlayerPosition(hbd)
    if Minimap and Minimap.GetChildren then
        local children = { Minimap:GetChildren() }
        for index = 1, #children do
            CollectGatherMatePin(children[index], hbd, playerInstance, out, seen)
        end
    end
    if WorldMapFrame and WorldMapFrame.EnumerateAllPins then
        for pin in WorldMapFrame:EnumerateAllPins() do
            CollectGatherMatePin(pin, hbd, playerInstance, out, seen)
        end
    end
end

local function CollectGroup(out, seen, hbd)
    if not Hermes.TrackKind("group") then return end
    EachGroupUnit(function(unit)
        if not UnitExists(unit) or UnitIsUnit(unit, "player") then return end
        local x, y, instanceID = Hermes.UnitPosition(hbd, unit)
        local _, _, playerInstance = Hermes.PlayerPosition(hbd)
        if x == nil or y == nil or not SameInstance(instanceID, playerInstance) then return end
        local _, class = UnitClass(unit)
        local color = RAID_CLASS_COLORS and class and RAID_CLASS_COLORS[class]
        local icon = NativeIcon(nil, "Interface\\Buttons\\WHITE8X8", color and color.r, color and color.g, color and color.b)
        local marker = Add(out, seen, hbd, x, y, instanceID, icon, nil, UnitName(unit), 0.5, "group")
        if marker then
            marker.unit = unit
            marker.id = "group:" .. unit
        end
    end)
end

-- Waynotes world yards match UnitPosition space on Forever. Hermes only reads
-- the snapshot Waynotes refreshes after tracker updates; never triggers a rebuild.
local waynotesPinCache = {
    generation = nil,
    markers = nil,
}
local waynotesWarned

local function BuildWaynotesMarkers(pins, origin)
    local markers = {}
    local originInstance = origin and origin.instance
    for index = 1, #pins do
        local pin = pins[index]
        if type(pin) == "table" and type(pin.x) == "number" and type(pin.y) == "number"
            and not pin.skipCompass and not pin.followTracked then
            local instanceID = pin.instance
            if type(instanceID) ~= "number" then
                instanceID = originInstance
            end
            local icon = {
                atlas = string.format("HermesWaynotes:%s:%s", tostring(pin.number or index), tostring(pin.pinIndex or 1)),
                texture = "Interface\\Buttons\\WHITE8X8",
                r = pin.r or 0.85,
                g = pin.g or 0.65,
                b = pin.b or 0.2,
                a = 1,
            }
            local name = pin.name
            if type(pin.note) == "string" and pin.note ~= "" then
                name = (name and (name .. " · ") or "") .. pin.note
            end
            markers[#markers + 1] = {
                x = pin.x,
                y = pin.y,
                instanceID = instanceID,
                space = "waynotes",
                icon = icon,
                name = name,
                kind = "waynotes",
                questName = pin.questName,
                questId = pin.questId,
                waynotesOrigin = origin,
                badge = {
                    text = pin.text or tostring(pin.number or index),
                    r = icon.r,
                    g = icon.g,
                    b = icon.b,
                    round = pin.round and true or false,
                },
                id = string.format("waynotes:%s:%d:%d:%d", tostring(pin.number or index), pin.pinIndex or 1, math.floor(pin.x + 0.5), math.floor(pin.y + 0.5)),
            }
        end
    end
    return markers
end

local function CollectWaynotes(out, seen)
    if not Hermes.TrackKind("waynotes") then return end
    local api = rawget(_G, "Waynotes")
    if type(api) ~= "table" or type(api.GetDisplayedStepPins) ~= "function" then return end

    -- Refuse the expensive Guides.lua fallback (GuideObjectives + PinToPlayerWorld).
    if api.GetDisplayedStepPins == api.GetDisplayedStepPinsFromGuide or api.CompassPinsLive ~= true then
        if not waynotesWarned then
            waynotesWarned = true
            Hermes.Print("Waynotes live compass pins unavailable; step badges paused until Waynotes reloads.")
        end
        return
    end

    local ok, fresh = pcall(api.GetDisplayedStepPins)
    if not ok or type(fresh) ~= "table" then
        waynotesPinCache.generation = nil
        waynotesPinCache.markers = {}
        return
    end

    local generation = fresh.generation
    local pins = fresh.pins or fresh
    local origin = fresh.origin
    if generation ~= nil and generation == waynotesPinCache.generation and type(waynotesPinCache.markers) == "table" then
        if type(origin) == "table" then
            for index = 1, #waynotesPinCache.markers do
                waynotesPinCache.markers[index].waynotesOrigin = origin
            end
        end
    else
        if type(pins) ~= "table" or type(origin) ~= "table"
            or type(origin.x) ~= "number" or type(origin.y) ~= "number" then
            waynotesPinCache.generation = generation
            waynotesPinCache.markers = {}
            return
        end
        waynotesPinCache.generation = generation
        waynotesPinCache.markers = BuildWaynotesMarkers(pins, origin)
    end

    local markers = waynotesPinCache.markers
    if type(markers) ~= "table" or #markers == 0 then return end
    for index = 1, #markers do
        local marker = markers[index]
        local key = "waynotes:" .. marker.id
        if not seen[key] then
            seen[key] = marker
            out[#out + 1] = marker
        end
    end
end

function Hermes.Sources.InvalidateCaches()
    addonPinCache.at = 0
    addonPinCache.markers = nil
end

function Hermes.Sources.Collect()
    local out = {}
    local seen = {}
    local hbd = Hermes.PreferredHBD()
    local mapID = PlayerMap()
    TimedGuard("Map pins", function() CollectAddonPins(out, seen) end)
    TimedGuard("GatherMate", function() CollectGatherMate(out, seen) end)
    TimedGuard("Area POIs", function() CollectAreaPOI(out, seen, hbd, mapID) end)
    TimedGuard("Vignettes", function() CollectVignettes(out, seen, hbd, mapID) end)
    TimedGuard("Corpse", function() CollectCorpse(out, seen, hbd, mapID) end)
    TimedGuard("Waypoint", function() CollectWaypoint(out, seen, hbd) end)
    TimedGuard("Quests", function() CollectQuests(out, seen, hbd, mapID) end)
    TimedGuard("Group", function() CollectGroup(out, seen, hbd) end)
    TimedGuard("Waynotes", function() CollectWaynotes(out, seen) end)
    if Hermes.PerfActive then
        Hermes.perfLastMarkerCount = #out
    end
    return out
end
