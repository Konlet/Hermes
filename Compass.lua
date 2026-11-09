local _, Hermes = ...

Hermes.Compass = {}

local FONT = "Fonts\\FRIZQT__.TTF"
local CARDINALS = {
    { angle = 0, label = "N" },
    { angle = math.pi * 0.25, label = "NW" },
    { angle = math.pi * 0.5, label = "W" },
    { angle = math.pi * 0.75, label = "SW" },
    { angle = math.pi, label = "S" },
    { angle = math.pi * 1.25, label = "SE" },
    { angle = math.pi * 1.5, label = "E" },
    { angle = math.pi * 1.75, label = "NE" },
}

local markers = {}
local refreshDue = true
local sinceRefresh = 0
local active = {}
local spare = {}
local hovered
local sticky = {}
local splitFar = {}
local groupPinned = {}

local function BarHeight()
    return (Hermes.db.iconSize or 22) + 20
end

local function Solid(texture, red, green, blue, alpha)
    if texture.SetColorTexture then
        texture:SetColorTexture(red, green, blue, alpha)
    else
        texture:SetTexture("Interface\\Buttons\\WHITE8X8")
        texture:SetVertexColor(red, green, blue, alpha)
    end
end

local function ApplySnap(widget, snap)
    if not snap then
        widget:Hide()
        return false
    end
    widget:Show()
    local applied = false
    if snap.atlas and widget.SetAtlas then
        local ok, result = pcall(widget.SetAtlas, widget, snap.atlas)
        applied = ok and result ~= false
        if applied and widget.GetAtlas then
            local readOk, current = pcall(widget.GetAtlas, widget)
            if readOk and current ~= snap.atlas then
                applied = false
            end
        end
    end
    if not applied then
        if not snap.texture then
            widget:Hide()
            return false
        end
        widget:SetTexture(snap.texture)
        if widget:GetTexture() == nil then
            widget:Hide()
            return false
        end
        if snap.coords and snap.coords[1] then
            widget:SetTexCoord(unpack(snap.coords))
        else
            widget:SetTexCoord(0, 1, 0, 1)
        end
    end
    widget:SetVertexColor(snap.r or 1, snap.g or 1, snap.b or 1, snap.a or 1)
    return true
end

local function ShowTooltip(frame)
    GameTooltip:SetOwner(frame, "ANCHOR_BOTTOM")
    local name = frame.marker and frame.marker.name
    local distText = frame.distText or ""
    local questName = frame.marker and frame.marker.questName
    if name and name ~= "" then
        GameTooltip:SetText(name, 1, 1, 1)
        if questName and questName ~= name then
            GameTooltip:AddLine(questName, 0.85, 0.78, 0.55)
        end
        GameTooltip:AddLine(distText, 0.75, 0.75, 0.75)
    else
        GameTooltip:SetText(distText, 0.9, 0.9, 0.9)
    end
    local kindLabel = frame.marker and Hermes.FilterLabel(frame.marker.kind)
    if kindLabel then
        GameTooltip:AddLine(kindLabel, 0.55, 0.55, 0.55)
    end
    GameTooltip:Show()
end

local function CreateIcon(parent)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetSize(22, 22)
    frame.texture = frame:CreateTexture(nil, "ARTWORK")
    frame.texture:SetAllPoints()
    frame.overlay = frame:CreateTexture(nil, "OVERLAY")
    frame.overlay:SetAllPoints()
    local glow = frame:CreateTexture(nil, "BACKGROUND")
    glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    glow:SetBlendMode("ADD")
    glow:SetPoint("CENTER")
    glow:Hide()
    frame.glow = glow
    frame:EnableMouse(true)
    frame:SetScript("OnEnter", function(self)
        hovered = self
        self.lastTip = self.distText
        ShowTooltip(self)
    end)
    frame:SetScript("OnLeave", function(self)
        if hovered == self then
            hovered = nil
        end
        GameTooltip:Hide()
    end)
    return frame
end

local function Take(id)
    for index = 1, #active do
        if active[index].markerId == id then
            return table.remove(active, index)
        end
    end
    local frame = table.remove(spare)
    if frame then return frame end
    return CreateIcon(Hermes.Compass.clip)
end

local function ReleaseActive()
    for index = 1, #active do
        local frame = active[index]
        frame:Hide()
        frame.markerId = nil
        frame.marker = nil
        if hovered == frame then
            hovered = nil
            GameTooltip:Hide()
        end
        spare[#spare + 1] = frame
    end
    active = {}
end

local function ScreenX(angle, facing, half, halfWidth)
    local offset = Hermes.Wrap(facing - angle)
    if math.abs(offset) > half + 0.0001 then return nil end
    return (offset / half) * halfWidth
end

local function PlaceBearings(facing, half, halfWidth)
    local labels = Hermes.Compass.labels
    local ticks = Hermes.Compass.ticks
    local clip = Hermes.Compass.clip
    if not facing then
        for index = 1, #labels do
            labels[index]:Hide()
        end
        for index = 1, #ticks do
            ticks[index]:Hide()
        end
        return
    end
    for index = 1, #labels do
        local text = labels[index]
        local x = ScreenX(text.angle, facing, half, halfWidth)
        if x then
            text:ClearAllPoints()
            text:SetPoint("TOP", clip, "TOP", x, -3)
            text:Show()
        else
            text:Hide()
        end
    end
    for index = 1, #ticks do
        local tick = ticks[index]
        local x = ScreenX(tick.angle, facing, half, halfWidth)
        if x then
            tick:SetSize(tick.major and 2 or 1, tick.major and 8 or 4)
            tick:ClearAllPoints()
            tick:SetPoint("BOTTOM", clip, "BOTTOM", x, 3)
            tick:Show()
        else
            tick:Hide()
        end
    end
end

local function ApplyGlow(frame, selected, size)
    local glow = frame.glow
    if not glow then return end
    if not selected then
        glow:Hide()
        return
    end
    local pulse = 0.72 + 0.28 * math.sin(GetTime() * 2.6)
    glow:SetSize(size * 2.1, size * 2.1)
    glow:SetVertexColor(1, 0.78, 0.28, pulse)
    glow:Show()
end

local function Present(visible, half, halfWidth)
    local clip = Hermes.Compass.clip
    local size = Hermes.db.iconSize or 22
    local base = clip:GetFrameLevel() + 1
    local nextActive = {}
    local count = #visible
    local selectedQuest = Hermes.SelectedQuest and Hermes.SelectedQuest()
    for index = count, 1, -1 do
        local entry = visible[index]
        local marker = entry.marker
        local id = entry.markerId or marker.id
        local frame = Take(id)
        local drawn = ApplySnap(frame.texture, marker.icon)
        if marker.overlay then
            ApplySnap(frame.overlay, marker.overlay)
        else
            frame.overlay:Hide()
        end
        if drawn then
            local scale = marker.scale or 1
            local drawnSize = size * scale
            local selected = selectedQuest and marker.questId == selectedQuest
            frame:SetSize(drawnSize, drawnSize)
            frame:ClearAllPoints()
            frame:SetPoint("CENTER", clip, "CENTER", (entry.offset / half) * halfWidth, -5)
            frame:SetFrameLevel(base + (count - index) + (selected and 20 or 0))
            ApplyGlow(frame, selected, drawnSize)
            frame.marker = marker
            frame.markerId = id
            frame.groupCount = entry.groupCount
            if entry.groupCount and entry.groupCount > 1 then
                frame.distText = string.format("%d locations, nearest %d yd", entry.groupCount, math.floor((entry.nearest or entry.distance) + 0.5))
            else
                frame.distText = string.format("%d yd", math.floor(entry.distance + 0.5))
            end
            frame:Show()
            if hovered == frame and frame.lastTip ~= frame.distText then
                frame.lastTip = frame.distText
                ShowTooltip(frame)
            end
            nextActive[#nextActive + 1] = frame
        else
            frame:Hide()
            frame.markerId = nil
            frame.marker = nil
            if hovered == frame then
                hovered = nil
                GameTooltip:Hide()
            end
            spare[#spare + 1] = frame
        end
    end
    for index = 1, #active do
        local frame = active[index]
        frame:Hide()
        frame.markerId = nil
        frame.marker = nil
        if hovered == frame then
            hovered = nil
            GameTooltip:Hide()
        end
        spare[#spare + 1] = frame
    end
    active = nextActive
end

function Hermes.Compass.ApplyTheme()
    local frame = Hermes.Compass.frame
    local db = Hermes.db
    if not frame or not db then return end
    local theme = Hermes.Themes[db.theme] or Hermes.Themes.dusk
    local background = theme.background
    local border = theme.border
    if frame.SetBackdropColor then
        frame:SetBackdropColor(background[1], background[2], background[3], background[4])
        frame:SetBackdropBorderColor(border[1], border[2], border[3], border[4])
    end
    if Hermes.Compass.background then
        Solid(Hermes.Compass.background, background[1], background[2], background[3], background[4])
    end
    local center = theme.center
    Solid(Hermes.Compass.center, center[1], center[2], center[3], center[4])
    Hermes.Compass.center:SetWidth(theme.centerWidth or 2)
    local ticks = Hermes.Compass.ticks
    for index = 1, #ticks do
        local tick = ticks[index]
        local color = tick.major and theme.tickMajor or theme.tickMinor
        Solid(tick, color[1], color[2], color[3], color[4])
    end
    local labels = Hermes.Compass.labels
    local fontFlags = theme.fontFlags
    if fontFlags == "" then
        fontFlags = nil
    end
    for index = 1, #labels do
        local text = labels[index]
        local north = text:GetText() == "N"
        local color = north and theme.north or theme.letter
        text:SetTextColor(color[1], color[2], color[3], color[4])
        text:SetFont(FONT, north and 13 or 11, fontFlags)
    end
end

function Hermes.Compass.Layout()
    local db = Hermes.db
    local frame = Hermes.Compass.frame
    if not frame or not db then return end
    frame:SetSize(db.width, BarHeight())
    frame:SetAlpha(db.opacity or 1)
    frame:ClearAllPoints()
    frame:SetPoint(db.point or "TOP", UIParent, db.relativePoint or "TOP", db.x or 0, db.y or -12)
    if Hermes.Compass.center then
        Hermes.Compass.center:SetHeight(frame:GetHeight())
    end
end

function Hermes.Compass.RequestRefresh()
    refreshDue = true
end

function Hermes.Compass.ApplyShown()
    local frame = Hermes.Compass.frame
    if not frame then return end
    if Hermes.db.shown then
        frame:Show()
        refreshDue = true
    else
        frame:Hide()
    end
end

local function PositionFor(cache, space)
    local key = space or false
    local cached = cache[key]
    if cached == nil then
        local x, y, instanceID = Hermes.PlayerPosition(space)
        if x ~= nil and y ~= nil then
            cached = { x = x, y = y, instanceID = instanceID }
        else
            cached = false
        end
        cache[key] = cached
    end
    if cached then
        return cached
    end
end

local function InWindow(offset, half)
    return math.abs(offset) <= half + 0.0001
end

-- A marker already on the bar may sit two degrees past the edge before it
-- drops, so a facing sample on the boundary does not hide and show it.
local function StaysVisible(id, offset, half)
    local limit = sticky[id] and (half + math.rad(2)) or half
    return math.abs(offset) <= limit + 0.0001
end

-- Far spawns of one quest objective become a single icon. Spawns inside
-- clusterRange stay separate, including when the rest of that objective is still grouped.
local function Cluster(candidates, cache, facing, half)
    local db = Hermes.db
    local split = db.cluster and (db.clusterRange or 120) or 0
    if split <= 0 then
        return candidates
    end
    local buckets = {}
    local order = {}
    local result = {}
    for index = 1, #candidates do
        local entry = candidates[index]
        local key = entry.marker.groupKey
        if not key then
            result[#result + 1] = entry
        else
            local bucket = buckets[key]
            if not bucket then
                bucket = {}
                buckets[key] = bucket
                order[#order + 1] = key
            end
            bucket[#bucket + 1] = entry
        end
    end
    local band = math.max(20, split * 0.15)
    local nextFar = {}
    local nextPinned = {}
    for index = 1, #order do
        local key = order[index]
        local bucket = buckets[key]
        local far = {}
        for member = 1, #bucket do
            local entry = bucket[member]
            local id = entry.marker.id
            local was = splitFar[id]
            local staysFar
            if was == true then
                staysFar = entry.distance > (split - band)
            elseif was == false then
                staysFar = entry.distance > (split + band)
            else
                staysFar = entry.distance > split
            end
            nextFar[id] = staysFar
            if staysFar then
                far[#far + 1] = entry
            else
                result[#result + 1] = entry
            end
        end
        if #far == 1 then
            result[#result + 1] = far[1]
        elseif #far > 1 then
            local sumX, sumY = 0, 0
            local iconEntry = far[1]
            local nearest = far[1].distance
            local inView
            for member = 1, #far do
                local entry = far[member]
                sumX = sumX + entry.marker.x
                sumY = sumY + entry.marker.y
                if entry.distance < nearest then
                    nearest = entry.distance
                    iconEntry = entry
                end
                if InWindow(entry.offset, half) and (not inView or math.abs(entry.offset) < math.abs(inView.offset)) then
                    inView = entry
                end
            end
            local count = #far
            local position = PositionFor(cache, iconEntry.marker.space)
            local bearing, distance
            if position then
                bearing, distance = Hermes.Bearing(position.x, position.y, sumX / count, sumY / count)
            end
            -- Distance stays the yards from the player to the middle of the
            -- spawns. Facing only decides whether that point is on the bar.
            local offset = bearing and Hermes.Wrap(facing - bearing) or iconEntry.offset
            local pinned = groupPinned[key]
            local inside = math.abs(offset) <= (half - math.rad(4))
            if pinned then
                if inside or not inView then
                    pinned = false
                else
                    offset = (offset >= 0 and half or -half)
                end
            elseif not InWindow(offset, half) and inView then
                pinned = true
                offset = (offset >= 0 and half or -half)
            end
            nextPinned[key] = pinned
            result[#result + 1] = {
                marker = iconEntry.marker,
                markerId = "group:" .. key,
                offset = offset,
                distance = distance or iconEntry.distance,
                nearest = nearest,
                groupCount = count,
            }
        end
    end
    splitFar = nextFar
    groupPinned = nextPinned
    return result
end

local function RefreshGroupMarkers(list)
    for index = 1, #list do
        local marker = list[index]
        if marker.unit then
            local x, y, instanceID = Hermes.UnitPosition(marker.space, marker.unit)
            if x ~= nil and y ~= nil then
                marker.x = x
                marker.y = y
                marker.instanceID = instanceID
            end
        end
    end
end

function Hermes.Compass.Update(elapsed)
    local frame = Hermes.Compass.frame
    local db = Hermes.db
    if not frame or not db or not frame:IsShown() then return end

    sinceRefresh = sinceRefresh + (elapsed or 0)
    if refreshDue or sinceRefresh >= 0.5 then
        refreshDue = false
        sinceRefresh = 0
        if Hermes.Sources and Hermes.Sources.Collect then
            markers = Hermes.Sources.Collect()
        end
    end

    local facing = GetPlayerFacing()
    local half = math.rad((db.fov or 140) * 0.5)
    local halfWidth = (db.width or 640) * 0.5
    if not facing or half <= 0 then
        ReleaseActive()
        PlaceBearings(nil)
        return
    end
    PlaceBearings(facing, half, halfWidth)
    RefreshGroupMarkers(markers)

    local cache = {}
    local candidates = {}
    local range = db.range or 0
    local playerKnown = false
    for index = 1, #markers do
        local marker = markers[index]
        local position = PositionFor(cache, marker.space)
        if position then
            playerKnown = true
            if type(marker.instanceID) == "number" and marker.instanceID == position.instanceID then
                local bearing, distance = Hermes.Bearing(position.x, position.y, marker.x, marker.y)
                if bearing and Hermes.TrackKind(marker.kind) and (range <= 0 or distance <= range) then
                    candidates[#candidates + 1] = {
                        marker = marker,
                        offset = Hermes.Wrap(facing - bearing),
                        distance = distance,
                    }
                end
            end
        end
    end
    if not playerKnown then
        ReleaseActive()
        return
    end

    local clustered = Cluster(candidates, cache, facing, half)
    local visible = {}
    for index = 1, #clustered do
        local entry = clustered[index]
        local id = entry.markerId or entry.marker.id
        if StaysVisible(id, entry.offset, half) then
            visible[#visible + 1] = entry
        end
    end

    table.sort(visible, function(a, b)
        return a.distance < b.distance
    end)
    local limit = db.maxIcons or 40
    if #visible > limit then
        for index = limit + 1, #visible do
            visible[index] = nil
        end
    end
    local nextSticky = {}
    for index = 1, #visible do
        local entry = visible[index]
        nextSticky[entry.markerId or entry.marker.id] = true
    end
    sticky = nextSticky
    Present(visible, half, halfWidth)
end

function Hermes.Compass.Init()
    if Hermes.Compass.frame then return end

    local template = BackdropTemplateMixin and "BackdropTemplate" or nil
    local frame = CreateFrame("Frame", "HermesCompass", UIParent, template)
    frame:SetFrameStrata("MEDIUM")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    if frame.SetBackdrop then
        frame:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            edgeSize = 1,
            insets = { left = 1, right = 1, top = 1, bottom = 1 },
        })
        frame:SetBackdropColor(0, 0, 0, 0.55)
        frame:SetBackdropBorderColor(1, 1, 1, 0.2)
    else
        local background = frame:CreateTexture(nil, "BACKGROUND")
        background:SetAllPoints()
        Solid(background, 0, 0, 0, 0.55)
        Hermes.Compass.background = background
    end
    frame:SetScript("OnDragStart", function(self)
        if Hermes.db.locked then return end
        self:StartMoving()
    end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relativePoint, x, y = self:GetPoint(1)
        if point then
            Hermes.db.point = point
            Hermes.db.relativePoint = relativePoint
            Hermes.db.x = x
            Hermes.db.y = y
        end
    end)
    frame:SetScript("OnUpdate", function(_, elapsed)
        local ok, err = pcall(Hermes.Compass.Update, elapsed)
        if not ok and not Hermes.Compass.updateError then
            Hermes.Compass.updateError = tostring(err)
            Hermes.Print("Compass update failed: " .. Hermes.Compass.updateError)
        elseif ok then
            Hermes.Compass.updateError = nil
        end
    end)

    local clip = CreateFrame("Frame", nil, frame)
    clip:SetAllPoints()
    if clip.SetClipsChildren then
        clip:SetClipsChildren(true)
    end
    clip:EnableMouse(false)

    local center = frame:CreateTexture(nil, "OVERLAY")
    Solid(center, 1, 0.92, 0.75, 0.95)
    center:SetWidth(2)
    center:SetPoint("CENTER")

    local ticks = {}
    for index = 0, 23 do
        local tick = clip:CreateTexture(nil, "ARTWORK")
        local major = (index % 3) == 0
        Solid(tick, 1, 1, 1, major and 0.7 or 0.35)
        tick.angle = index * (math.pi / 12)
        tick.major = major
        ticks[index + 1] = tick
    end

    local labels = {}
    for index = 1, #CARDINALS do
        local info = CARDINALS[index]
        local text = clip:CreateFontString(nil, "OVERLAY")
        local north = info.label == "N"
        text:SetFont(FONT, north and 13 or 11, "OUTLINE")
        text:SetText(info.label)
        if north then
            text:SetTextColor(1, 1, 1, 1)
        else
            text:SetTextColor(0.78, 0.78, 0.78, 0.95)
        end
        text.angle = info.angle
        labels[index] = text
    end

    Hermes.Compass.frame = frame
    Hermes.Compass.clip = clip
    Hermes.Compass.center = center
    Hermes.Compass.ticks = ticks
    Hermes.Compass.labels = labels
    Hermes.Compass.Layout()
    Hermes.Compass.ApplyTheme()
    Hermes.Compass.ApplyShown()
end

local boot = CreateFrame("Frame")
boot:RegisterEvent("ADDON_LOADED")
boot:SetScript("OnEvent", function(_, _, name)
    if name ~= "Hermes" then return end
    boot:UnregisterEvent("ADDON_LOADED")
    Hermes.Start()
end)
