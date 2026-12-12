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
local collectSoon = true
local sinceCollect = 0
local sinceCandidates = 0
local sinceLive = 0
local sinceDraw = 0
local markersDirty = true
local positionsDirty = true
local movedSinceBearings = true
local glowHold = false
local lastFacing
local facingAtBearings
local lastMoveX, lastMoveY
local lastVisibleKey
local lastVisibleCount = 0
local watchRange, watchCluster, watchClusterRange, watchMax, watchFov, watchWidth, watchIcon
local active = {}
local spare = {}
local hovered
local sticky = {}
local splitFar = {}
local groupPinned = {}

local function BarHeight()
    local icon = Hermes.db.iconSize or 22
    local font = Hermes.db.fontSize or 11
    return math.max(icon + 36, (16 + font) * 2 + 4)
end

local function Solid(texture, red, green, blue, alpha)
    if texture.SetColorTexture then
        texture:SetColorTexture(red, green, blue, alpha)
    else
        texture:SetTexture("Interface\\Buttons\\WHITE8X8")
        texture:SetVertexColor(red, green, blue, alpha)
    end
end

local function FadeHorizontal(texture, red, green, blue, alphaLeft, alphaRight)
    texture:SetTexture("Interface\\Buttons\\WHITE8X8")
    if CreateColor and texture.SetGradient then
        texture:SetGradient("HORIZONTAL", CreateColor(red, green, blue, alphaLeft), CreateColor(red, green, blue, alphaRight))
    elseif texture.SetGradientAlpha then
        texture:SetGradientAlpha("HORIZONTAL", red, green, blue, alphaLeft, red, green, blue, alphaRight)
    else
        texture:SetVertexColor(red, green, blue, (alphaLeft + alphaRight) * 0.5)
    end
end

local function ColorLine(parts, red, green, blue, alpha)
    if not parts then return end
    FadeHorizontal(parts.left, red, green, blue, 0, alpha)
    Solid(parts.mid, red, green, blue, alpha)
    FadeHorizontal(parts.right, red, green, blue, alpha, 0)
end

local function PlaceLine(parts, fade, mid, thickness, y)
    if not parts then return end
    local frame = Hermes.Compass.frame
    parts.left:SetSize(fade, thickness)
    parts.left:ClearAllPoints()
    parts.left:SetPoint("RIGHT", frame, "CENTER", -mid * 0.5, y)
    parts.mid:SetSize(mid, thickness)
    parts.mid:ClearAllPoints()
    parts.mid:SetPoint("CENTER", frame, "CENTER", 0, y)
    parts.right:SetSize(fade, thickness)
    parts.right:ClearAllPoints()
    parts.right:SetPoint("LEFT", frame, "CENTER", mid * 0.5, y)
end

-- Matches the compass line's side gradients: full in the mid span, linear to 0 across each fade wing.
local function LineFade(width)
    local fade = math.max(40, width * 0.22)
    local mid = math.max(1, width - fade * 2)
    return fade, mid
end

local function EdgeAlpha(x, halfWidth, fade)
    local midHalf = halfWidth - fade
    local absX = math.abs(x)
    if absX <= midHalf then
        return 1
    end
    if fade <= 0 then
        return 0
    end
    return math.max(0, 1 - (absX - midHalf) / fade)
end

local CROSSHAIR = "Interface\\AddOns\\Hermes\\Crosshair"

local function StyleCrosshair(texture, size)
    texture:SetTexture(CROSSHAIR)
    texture:SetTexCoord(0, 1, 0, 1)
    if texture.SetRotation then
        texture:SetRotation(0)
    end
    if texture.SetVertexOffset then
        texture:SetVertexOffset(1, 0, 0)
        texture:SetVertexOffset(2, 0, 0)
        texture:SetVertexOffset(3, 0, 0)
        texture:SetVertexOffset(4, 0, 0)
    end
    texture:SetSize(size, size)
end

local function MakeLineParts(parent, layer)
    return {
        left = parent:CreateTexture(nil, layer),
        mid = parent:CreateTexture(nil, layer),
        right = parent:CreateTexture(nil, layer),
    }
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

local function QuestLogIndex(questId)
    if type(questId) ~= "number" or questId <= 0 then return nil end
    local index
    if C_QuestLog and C_QuestLog.GetLogIndexForQuestID then
        index = C_QuestLog.GetLogIndexForQuestID(questId)
    elseif GetQuestLogIndexByID then
        index = GetQuestLogIndexByID(questId)
    end
    if type(index) == "number" and index > 0 then
        return index
    end
end

local function OpenQuestInLog(questId)
    if type(questId) ~= "number" or questId <= 0 then return false end
    if QuestMapFrame_OpenToQuestDetails then
        if C_QuestLog and C_QuestLog.SetSelectedQuest then
            C_QuestLog.SetSelectedQuest(questId)
        end
        QuestMapFrame_OpenToQuestDetails(questId)
        return true
    end
    local index = QuestLogIndex(questId)
    if not index then return false end
    if QuestLog_OpenToQuest then
        QuestLog_OpenToQuest(index)
        return true
    end
    if SelectQuestLogEntry then
        SelectQuestLogEntry(index)
    elseif C_QuestLog and C_QuestLog.SetSelectedQuest then
        C_QuestLog.SetSelectedQuest(questId)
    end
    if QuestLogFrame then
        ShowUIPanel(QuestLogFrame)
        return true
    end
    return false
end

local function IsQuestMarker(marker)
    if not marker or type(marker.questId) ~= "number" then return false end
    local kind = marker.kind
    return kind == "questKill" or kind == "questObject" or kind == "questItem"
        or kind == "questEvent" or kind == "complete" or kind == "available"
        or kind == "quest" or kind == "waynotes"
end

local function InsertChatText(text)
    if type(text) ~= "string" or text == "" then return false end
    local insert = (ChatFrameUtil and ChatFrameUtil.InsertLink) or ChatEdit_InsertLink
    if insert and insert(text) then
        return true
    end
    local edit = ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow()
    if edit and edit.Insert then
        edit:Insert(text)
        return true
    end
    return false
end

local function QuestChatLink(questId)
    if type(questId) ~= "number" or questId <= 0 or not GetQuestLink then return nil end
    local link = GetQuestLink(questId)
    if type(link) == "string" and link ~= "" then
        return link
    end
    local index = QuestLogIndex(questId)
    if index then
        link = GetQuestLink(index)
        if type(link) == "string" and link ~= "" then
            return link
        end
    end
end

local function ItemChatLink(itemId, name)
    if type(itemId) ~= "number" or itemId <= 0 then return nil end
    local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if getInfo then
        local _, link = getInfo(itemId)
        if type(link) == "string" and link ~= "" then
            return link
        end
    end
    if type(name) == "string" and name ~= "" then
        return string.format("|cffffffff|Hitem:%d::::::::|h[%s]|h|r", itemId, name)
    end
end

local function PlayerChatLink(unit)
    if type(unit) ~= "string" or not UnitExists or not UnitExists(unit) then return nil end
    local name, realm = UnitName(unit)
    if type(name) ~= "string" or name == "" then return nil end
    local full = name
    if type(realm) == "string" and realm ~= "" then
        full = name .. "-" .. realm
    end
    if GetPlayerLink then
        return GetPlayerLink(full, "[" .. name .. "]")
    end
    return string.format("|Hplayer:%s|h[%s]|h", full, name)
end

local function LinkMarker(marker)
    if not marker then return false end
    if marker.itemId then
        local link = ItemChatLink(marker.itemId, marker.name)
        if link and InsertChatText(link) then
            return true
        end
    end
    if marker.unit then
        local link = PlayerChatLink(marker.unit)
        if link and InsertChatText(link) then
            return true
        end
    end
    if type(marker.questId) == "number" then
        local link = QuestChatLink(marker.questId)
        if link and InsertChatText(link) then
            return true
        end
        if type(marker.questName) == "string" and marker.questName ~= "" then
            return InsertChatText(marker.questName)
        end
    end
    if type(marker.name) == "string" and marker.name ~= "" then
        return InsertChatText(marker.name)
    end
    return false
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
    local kindLabel
    if frame.marker and frame.marker.badge and frame.marker.badge.followTracked then
        kindLabel = "Tracked quest"
    else
        kindLabel = frame.marker and Hermes.FilterLabel(frame.marker.kind)
    end
    if kindLabel then
        GameTooltip:AddLine(kindLabel, 0.55, 0.55, 0.55)
    end
    GameTooltip:Show()
end

local function OpenContextMenu(owner)
    if not MenuUtil or not MenuUtil.CreateContextMenu then return end
    MenuUtil.CreateContextMenu(owner, function(_, rootDescription)
        rootDescription:CreateButton("Settings", function()
            Hermes.OpenSettings()
        end)
        rootDescription:CreateCheckbox("Lock", function()
            return Hermes.db and Hermes.db.locked
        end, function()
            Hermes.SetLocked(not Hermes.db.locked)
        end)
        rootDescription:CreateButton("Disable", function()
            Hermes.SetShown(false)
            Hermes.Print("Compass hidden.")
        end)
    end)
end

-- Unit offsets around the icon. Copies of the icon drawn here leave a
-- stroke that follows its shape instead of a square border.
local OUTLINE = {}
do
    local steps = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 }, { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } }
    for index = 1, #steps do
        local x, y = steps[index][1], steps[index][2]
        local length = (x * x + y * y) ^ 0.5
        OUTLINE[index] = { x / length, y / length }
    end
end

local function CreateIcon(parent)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetSize(22, 22)
    frame.texture = frame:CreateTexture(nil, "ARTWORK")
    frame.texture:SetAllPoints()
    frame.overlay = frame:CreateTexture(nil, "OVERLAY")
    frame.overlay:SetAllPoints()
    frame.badgeBg = frame:CreateTexture(nil, "ARTWORK")
    frame.badgeBg:SetAllPoints()
    frame.badgeBg:Hide()
    frame.badgeEdge = frame:CreateTexture(nil, "BORDER")
    frame.badgeEdge:SetPoint("TOPLEFT", -1, 1)
    frame.badgeEdge:SetPoint("BOTTOMRIGHT", 1, -1)
    frame.badgeEdge:Hide()
    frame.badgeText = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    frame.badgeText:SetPoint("CENTER", 0, 0)
    frame.badgeText:SetTextColor(1, 1, 1)
    frame.badgeText:SetShadowColor(0, 0, 0, 1)
    frame.badgeText:SetShadowOffset(1, -1)
    if not frame.badgeText:SetFont(FONT, 10, "OUTLINE") then
        frame.badgeText:SetFont(FONT, 10)
    end
    frame.outline = {}
    for index = 1, #OUTLINE do
        local stroke = frame:CreateTexture(nil, "BORDER")
        stroke:SetBlendMode("ADD")
        if stroke.SetSnapToPixelGrid then
            stroke:SetSnapToPixelGrid(false)
        end
        stroke:Hide()
        frame.outline[index] = stroke
    end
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
    frame:SetScript("OnMouseUp", function(self, button)
        if button == "RightButton" then
            GameTooltip:Hide()
            OpenContextMenu(self)
            return
        end
        if button ~= "LeftButton" then return end
        local marker = self.marker
        if not marker then return end
        if IsModifiedClick and IsModifiedClick("CHATLINK") and ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow() then
            if LinkMarker(marker) then
                GameTooltip:Hide()
            end
            return
        end
        if IsModifiedClick and IsModifiedClick() then
            return
        end
        if IsQuestMarker(marker) and OpenQuestInLog(marker.questId) then
            GameTooltip:Hide()
        end
    end)
    return frame
end

local function SetBadgeFont(fontString, size)
    if not fontString then return false end
    if fontString:SetFont(FONT, size, "OUTLINE") then
        return true
    end
    if fontString:SetFont(FONT, size) then
        return true
    end
    if GameFontHighlightSmall and GameFontHighlightSmall.GetFont then
        local path, _, flags = GameFontHighlightSmall:GetFont()
        if path and fontString:SetFont(path, size, flags or "") then
            return true
        end
    end
    return false
end

local function ApplyBadge(frame, badge, size)
    if not badge or not frame.badgeBg or not frame.badgeText then
        if frame.badgeBg then frame.badgeBg:Hide() end
        if frame.badgeEdge then frame.badgeEdge:Hide() end
        if frame.badgeText then
            frame.badgeText:Hide()
        end
        return false
    end
    frame.overlay:Hide()
    -- Waynotes "Follow tracked quest" uses a diamond instead of a step number.
    if badge.followTracked then
        if frame.badgeBg then frame.badgeBg:Hide() end
        if frame.badgeEdge then frame.badgeEdge:Hide() end
        if frame.badgeText then frame.badgeText:Hide() end
        local path = badge.texture or "Interface\\AddOns\\Waynotes\\Media\\bi--suit-diamond-fill.png"
        frame.texture:SetTexture(path)
        frame.texture:SetTexCoord(0, 1, 0, 1)
        frame.texture:SetVertexColor(badge.r or 1, badge.g or 0.82, badge.b or 0, 1)
        frame.texture:Show()
        return frame.texture:GetTexture() ~= nil
    end
    Solid(frame.badgeBg, badge.r or 0.85, badge.g or 0.65, badge.b or 0.2, 1)
    frame.badgeBg:Show()
    if frame.badgeEdge then
        Solid(frame.badgeEdge, 0.02, 0.02, 0.02, 0.55)
        frame.badgeEdge:Show()
    end
    frame.texture:Hide()
    local text = badge.text or ""
    local fontSize = size >= 20 and 12 or 10
    if #text >= 3 then
        fontSize = math.max(8, fontSize - 2)
    end
    if not SetBadgeFont(frame.badgeText, fontSize) then
        frame.badgeText:Hide()
        return true
    end
    frame.badgeText:SetText(text)
    frame.badgeText:Show()
    return true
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

local function PlaceBearings(facing, half, halfWidth, fade)
    local labels = Hermes.Compass.labels
    local ticks = Hermes.Compass.ticks
    local clip = Hermes.Compass.clip
    if not facing then
        for index = 1, #labels do
            local text = labels[index]
            if text.shown then
                text:Hide()
                text.shown = false
                text.lastX = nil
            end
        end
        for index = 1, #ticks do
            local tick = ticks[index]
            if tick.shown then
                tick:Hide()
                tick.shown = false
                tick.lastX = nil
            end
        end
        return
    end
    for index = 1, #labels do
        local text = labels[index]
        local x = ScreenX(text.angle, facing, half, halfWidth)
        if x then
            if not text.shown or not text.lastX or math.abs(text.lastX - x) >= 0.5 then
                text:ClearAllPoints()
                text:SetPoint("BOTTOM", clip, "CENTER", x, 16)
                text.lastX = x
                if not text.shown then
                    text:Show()
                    text.shown = true
                end
            end
            local edge = EdgeAlpha(x, halfWidth, fade)
            if not text.lastEdge or math.abs(text.lastEdge - edge) >= 0.03 then
                text.lastEdge = edge
                text:SetAlpha(edge)
            end
        elseif text.shown then
            text:Hide()
            text.shown = false
            text.lastX = nil
        end
    end
    for index = 1, #ticks do
        local tick = ticks[index]
        local x = ScreenX(tick.angle, facing, half, halfWidth)
        if x then
            if not tick.shown or not tick.lastX or math.abs(tick.lastX - x) >= 0.5 then
                if not tick.sized then
                    tick:SetSize(tick.major and 2 or 1, tick.major and 10 or 5)
                    tick.sized = true
                end
                tick:ClearAllPoints()
                tick:SetPoint("CENTER", clip, "CENTER", x, 0)
                tick.lastX = x
                if not tick.shown then
                    tick:Show()
                    tick.shown = true
                end
            end
        elseif tick.shown then
            tick:Hide()
            tick.shown = false
            tick.lastX = nil
        end
    end
end

local function ApplyGlow(frame, selected, size, icon, edge)
    local outline = frame.outline
    if not outline then return end
    if not selected or not icon then
        frame.glowOn = false
        for index = 1, #outline do
            outline[index]:Hide()
        end
        return
    end
    frame.glowOn = true
    local spread = math.max(1.5, size * 0.09)
    -- Frame alpha already follows the edge fade. Square it again on ADD strokes so
    -- the glow drops out faster than the icon and does not wash over it.
    local edgeFade = edge or 1
    local pulse = (0.72 + 0.28 * math.sin(GetTime() * 2.6)) * edgeFade * edgeFade
    for index = 1, #outline do
        local stroke = outline[index]
        local step = OUTLINE[index]
        if ApplySnap(stroke, icon) then
            stroke:SetBlendMode("ADD")
            stroke:SetVertexColor(1, 0.82, 0.35, pulse)
            stroke:ClearAllPoints()
            stroke:SetSize(size, size)
            stroke:SetPoint("CENTER", frame, "CENTER", step[1] * spread, step[2] * spread)
        end
    end
end

local function Present(visible, half, halfWidth, fade)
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
        local drawn = false
        if marker.badge then
            drawn = ApplyBadge(frame, marker.badge, size * (marker.scale or 1))
        else
            if frame.badgeBg then frame.badgeBg:Hide() end
            if frame.badgeEdge then frame.badgeEdge:Hide() end
            if frame.badgeText then frame.badgeText:Hide() end
            drawn = ApplySnap(frame.texture, marker.icon)
            if marker.overlay then
                ApplySnap(frame.overlay, marker.overlay)
            else
                frame.overlay:Hide()
            end
        end
        if drawn then
            local scale = marker.scale or 1
            local drawnSize = size * scale
            local selected = selectedQuest and marker.questId == selectedQuest
            local x = (entry.offset / half) * halfWidth
            frame:SetSize(drawnSize, drawnSize)
            frame:ClearAllPoints()
            frame:SetPoint("CENTER", clip, "CENTER", x, 0)
            frame.lastX = x
            local layer = (count - index)
                + (selected and 20 or 0)
                + (marker.kind == "waynotes" and 10 or 0)
                + (marker.kind == "corpse" and 100 or 0)
            frame:SetFrameLevel(base + layer)
            local edge = EdgeAlpha(x, halfWidth, fade)
            frame.lastEdge = edge
            frame:SetAlpha(edge)
            if marker.badge then
                ApplyGlow(frame, false)
            else
                ApplyGlow(frame, selected, drawnSize, marker.icon, edge)
            end
            frame.marker = marker
            frame.markerId = id
            frame.groupCount = entry.groupCount
            frame.lastYards = math.floor((entry.distance or 0) + 0.5)
            if entry.groupCount and entry.groupCount > 1 then
                frame.distText = string.format("%d locations, nearest %d yd", entry.groupCount, math.floor((entry.nearest or entry.distance) + 0.5))
            else
                frame.distText = string.format("%d yd", frame.lastYards)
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
    local theme = (Hermes.ActiveTheme and Hermes.ActiveTheme()) or Hermes.Themes[db.theme] or Hermes.Themes.dusk
    local line = theme.line or theme.tickMinor or { 0.08, 0.08, 0.08, 0.85 }
    local lineAlpha = line[4] or 0.85
    local luminance = (line[1] or 0) * 0.3 + (line[2] or 0) * 0.59 + (line[3] or 0) * 0.11
    local edgeAlpha = math.min(0.16, lineAlpha * 0.18)
    if luminance > 0.55 then
        ColorLine(Hermes.Compass.lineEdge, 0.02, 0.02, 0.02, edgeAlpha)
        ColorLine(Hermes.Compass.lineFace, line[1], line[2], line[3], lineAlpha)
    else
        ColorLine(Hermes.Compass.lineEdge, 1, 1, 1, edgeAlpha)
        ColorLine(Hermes.Compass.lineFace, line[1], line[2], line[3], lineAlpha)
    end
    local center = theme.center
    if Hermes.Compass.centerEdge then
        Hermes.Compass.centerEdge:SetVertexColor(0.02, 0.02, 0.02, 0.85)
    end
    if Hermes.Compass.center then
        Hermes.Compass.center:SetVertexColor(center[1], center[2], center[3], center[4] or 1)
    end
    local ticks = Hermes.Compass.ticks
    for index = 1, #ticks do
        local tick = ticks[index]
        local color = tick.major and theme.tickMajor or theme.tickMinor
        Solid(tick, color[1], color[2], color[3], color[4])
    end
    local labels = Hermes.Compass.labels
    local fontFlags = theme.fontFlags
    if not fontFlags or fontFlags == "" then
        fontFlags = "OUTLINE"
    end
    local fontSize = Hermes.Clamp(db.fontSize or 11, 8, 24)
    for index = 1, #labels do
        local text = labels[index]
        local north = text:GetText() == "N"
        local color = north and theme.north or theme.letter
        text:SetTextColor(color[1], color[2], color[3], color[4])
        text:SetFont(FONT, north and (fontSize + 2) or fontSize, fontFlags)
    end
end

function Hermes.Compass.Layout()
    local db = Hermes.db
    local frame = Hermes.Compass.frame
    if not frame or not db then return end
    local width = db.width or 640
    local thickness = Hermes.Clamp(db.barThickness or 3, 1, 12)
    frame:SetSize(width, BarHeight())
    frame:SetAlpha(db.opacity or 1)
    frame:ClearAllPoints()
    frame:SetPoint(db.point or "TOP", UIParent, db.relativePoint or "TOP", db.x or 0, db.y or -12)
    local fade, mid = LineFade(width)
    PlaceLine(Hermes.Compass.lineEdge, fade, mid, thickness + 2, 0)
    PlaceLine(Hermes.Compass.lineFace, fade, mid, thickness, 0)
    if Hermes.Compass.centerEdge then
        StyleCrosshair(Hermes.Compass.centerEdge, 16)
    end
    if Hermes.Compass.center then
        StyleCrosshair(Hermes.Compass.center, 14)
    end
end

-- "hard" drops the pin cache and collects on the next pump turn.
-- "soon" collects on the next turn but keeps cached pins.
-- Anything else waits for the collect interval. Event spam must not force a scan.
function Hermes.Compass.RequestRefresh(mode)
    if mode == "hard" then
        collectSoon = true
        if Hermes.Sources and Hermes.Sources.InvalidateCaches then
            Hermes.Sources.InvalidateCaches()
        end
    elseif mode == "soon" then
        collectSoon = true
    end
end

function Hermes.Compass.ApplyShown()
    local frame = Hermes.Compass.frame
    if not frame then return end
    if Hermes.db.shown then
        frame:Show()
        collectSoon = true
    else
        frame:Hide()
    end
end

local function PositionFor(cache, space, marker)
    if space == "waynotes" or (marker and marker.kind == "waynotes") then
        -- Waynotes pins share UnitPosition yards. Sample that live so walking
        -- updates bearings; stamped collect origin is fallback only. Never call
        -- Waynotes PlayerWorldPoint / Forever HBD here (that was the hitch).
        local cached = cache.waynotes
        if cached == nil then
            local posY, posX, _, instanceID = UnitPosition("player")
            if type(posX) == "number" and type(posY) == "number" then
                cached = { x = posX, y = posY, instanceID = instanceID }
            else
                local origin = marker and marker.waynotesOrigin
                if origin and type(origin.x) == "number" and type(origin.y) == "number" then
                    cached = { x = origin.x, y = origin.y, instanceID = origin.instance }
                else
                    cached = false
                end
            end
            cache.waynotes = cached
        end
        if cached then
            return cached
        end
        return
    end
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
            if (distance or iconEntry.distance) <= 5 then
                offset = 0
            end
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
                bearing = bearing,
                targetX = sumX / count,
                targetY = sumY / count,
            }
        end
    end
    splitFar = nextFar
    groupPinned = nextPinned
    return result
end

local function RefreshGroupMarkers(list)
    local moved = false
    for index = 1, #list do
        local marker = list[index]
        if marker.unit then
            local x, y, instanceID = Hermes.UnitPosition(marker.space, marker.unit)
            if x ~= nil and y ~= nil then
                local dx = (marker.x or x) - x
                local dy = (marker.y or y) - y
                if marker.x == nil or (dx * dx + dy * dy) > 1 then
                    moved = true
                end
                marker.x = x
                marker.y = y
                marker.instanceID = instanceID
            end
        end
    end
    return moved
end

-- Collect and the full candidate/cluster pass are heavy, so they are queued
-- and never stacked on the same pump turn. Live bearings run only after the
-- player actually moves. Drawing is skipped while facing and position hold still.
local COLLECT_INTERVAL = 1.25
local CANDIDATE_INTERVAL = 0.25
local LIVE_INTERVAL = 0.1
local DRAW_INTERVAL = 0.034
local GLOW_INTERVAL = 0.12
local FACE_EPS = math.rad(0.4)
local SPIN_EPS = math.rad(20)
local MOVE_YARDS = 1
local bearingEntries = {}
local playerKnown = false
local lastCandidateCount = 0

local function RebuildBearings(facing, half)
    local cache = {}
    local candidates = {}
    local range = Hermes.db.range or 0
    local selectedQuest = Hermes.SelectedQuest and Hermes.SelectedQuest()
    playerKnown = false
    RefreshGroupMarkers(markers)

    for index = 1, #markers do
        local marker = markers[index]
        local position = PositionFor(cache, marker.space, marker)
        if position then
            playerKnown = true
            local sameInstance = marker.kind == "waynotes"
                or type(marker.instanceID) ~= "number"
                or type(position.instanceID) ~= "number"
                or marker.instanceID == position.instanceID
            if sameInstance then
                local bearing, distance = Hermes.Bearing(position.x, position.y, marker.x, marker.y)
                -- Corpse, Waynotes steps, and the active turn-in stay on the
                -- bar past max distance so you can still face them.
                local inRange = range <= 0 or distance <= range
                    or marker.kind == "corpse"
                    or marker.kind == "waynotes"
                    or (marker.kind == "complete" and selectedQuest and marker.questId == selectedQuest)
                if bearing and Hermes.TrackKind(marker.kind) and inRange then
                    candidates[#candidates + 1] = {
                        marker = marker,
                        offset = distance <= 5 and 0 or Hermes.Wrap(facing - bearing),
                        distance = distance,
                        bearing = bearing,
                    }
                end
            end
        end
    end

    if not playerKnown then
        bearingEntries = {}
        lastCandidateCount = 0
        return cache, candidates
    end

    local clustered = Cluster(candidates, cache, facing, half)
    local entries = {}
    for index = 1, #clustered do
        local entry = clustered[index]
        local marker = entry.marker
        local tx = entry.targetX or marker.x
        local ty = entry.targetY or marker.y
        local bearing = entry.bearing
        local distance = entry.distance
        if type(bearing) ~= "number" or type(distance) ~= "number" then
            local position = PositionFor(cache, marker.space, marker)
            if position and type(tx) == "number" and type(ty) == "number" then
                bearing, distance = Hermes.Bearing(position.x, position.y, tx, ty)
            end
        end
        entries[#entries + 1] = {
            marker = marker,
            markerId = entry.markerId,
            bearing = bearing,
            distance = distance,
            nearest = entry.nearest,
            groupCount = entry.groupCount,
            tx = tx,
            ty = ty,
        }
    end
    bearingEntries = entries
    lastCandidateCount = #candidates
    return cache, candidates
end

-- Keep icon bearings/distances on the player's current yard position every
-- frame. Candidate filter + Cluster stay on CANDIDATE_INTERVAL; this only
-- walks the much smaller bearingEntries list.
local function RefreshLiveBearings()
    if #bearingEntries == 0 then
        return
    end
    local cache = {}
    playerKnown = false
    for index = 1, #bearingEntries do
        local entry = bearingEntries[index]
        local marker = entry.marker
        local position = PositionFor(cache, marker.space, marker)
        if position then
            playerKnown = true
            local tx = marker.unit and marker.x or (entry.tx or marker.x)
            local ty = marker.unit and marker.y or (entry.ty or marker.y)
            if type(tx) == "number" and type(ty) == "number" then
                local bearing, distance = Hermes.Bearing(position.x, position.y, tx, ty)
                if bearing then
                    entry.bearing = bearing
                    entry.distance = distance
                    entry.tx = tx
                    entry.ty = ty
                end
            end
        end
    end
end

local function Timed(key, fn)
    if not (Hermes.PerfActive and Hermes.PerfAdd and debugprofilestop) then
        return fn()
    end
    local start = debugprofilestop()
    local a, b = fn()
    Hermes.PerfAdd(key, debugprofilestop() - start)
    return a, b
end

local function RunCollect()
    collectSoon = false
    sinceCollect = 0
    if not (Hermes.Sources and Hermes.Sources.Collect) then
        return
    end
    Timed("update:collect", function()
        markers = Hermes.Sources.Collect()
    end)
    markersDirty = true
    movedSinceBearings = true
end

local function RunBearings()
    sinceCandidates = 0
    markersDirty = false
    movedSinceBearings = false
    local facing = GetPlayerFacing()
    facingAtBearings = facing
    if not facing then
        return
    end
    local half = math.rad((Hermes.db.fov or 140) * 0.5)
    Timed("update:bearings", function()
        RebuildBearings(facing, half)
    end)
    positionsDirty = true
    lastVisibleKey = nil
end

local function PlayerMoved()
    local posY, posX = UnitPosition("player")
    if type(posX) ~= "number" or type(posY) ~= "number" then
        return true
    end
    if not lastMoveX then
        lastMoveX, lastMoveY = posX, posY
        return true
    end
    local dx = posX - lastMoveX
    local dy = posY - lastMoveY
    if (dx * dx + dy * dy) >= (MOVE_YARDS * MOVE_YARDS) then
        lastMoveX, lastMoveY = posX, posY
        return true
    end
    return false
end

local function RunLive()
    sinceLive = 0
    local moved = PlayerMoved()
    local groupMoved = RefreshGroupMarkers(markers)
    if not moved and not groupMoved then
        return
    end
    Timed("update:live", RefreshLiveBearings)
    movedSinceBearings = true
    positionsDirty = true
end

local function VisibleKey(visible)
    local parts = {}
    for index = 1, #visible do
        local entry = visible[index]
        parts[index] = entry.markerId or entry.marker.id
    end
    return table.concat(parts, "\n")
end

local function BuildVisible(facing, half, limit)
    local visible = {}
    for index = 1, #bearingEntries do
        local entry = bearingEntries[index]
        local bearing = entry.bearing
        local distance = entry.distance or 0
        local offset = distance <= 5 and 0 or (bearing and Hermes.Wrap(facing - bearing) or 0)
        if bearing and StaysVisible(entry.markerId or entry.marker.id, offset, half) then
            visible[#visible + 1] = {
                marker = entry.marker,
                markerId = entry.markerId,
                offset = offset,
                distance = distance,
                nearest = entry.nearest,
                groupCount = entry.groupCount,
            }
        end
    end
    table.sort(visible, function(a, b)
        return a.distance < b.distance
    end)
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
    return visible
end

local function PulseOutline(frame)
    if not frame.glowOn or not frame.outline then
        return
    end
    local edgeFade = frame.lastEdge or 1
    local pulse = (0.72 + 0.28 * math.sin(GetTime() * 2.6)) * edgeFade * edgeFade
    local outline = frame.outline
    for index = 1, #outline do
        outline[index]:SetVertexColor(1, 0.82, 0.35, pulse)
    end
end

local function Nudge(visible, half, halfWidth, fade)
    local map = {}
    for index = 1, #active do
        local frame = active[index]
        if frame.markerId then
            map[frame.markerId] = frame
        end
    end
    local clip = Hermes.Compass.clip
    local selectedQuest = Hermes.SelectedQuest and Hermes.SelectedQuest()
    glowHold = false
    for index = 1, #visible do
        local entry = visible[index]
        local marker = entry.marker
        local id = entry.markerId or marker.id
        local frame = map[id]
        if not frame then
            return false
        end
        local x = (entry.offset / half) * halfWidth
        if not frame.lastX or math.abs(frame.lastX - x) >= 0.5 then
            frame.lastX = x
            frame:ClearAllPoints()
            frame:SetPoint("CENTER", clip, "CENTER", x, 0)
            local edge = EdgeAlpha(x, halfWidth, fade)
            frame.lastEdge = edge
            frame:SetAlpha(edge)
        end
        local yards = math.floor((entry.nearest or entry.distance or 0) + 0.5)
        if frame.lastYards ~= yards or frame.groupCount ~= entry.groupCount then
            frame.lastYards = yards
            frame.groupCount = entry.groupCount
            if entry.groupCount and entry.groupCount > 1 then
                frame.distText = string.format("%d locations, nearest %d yd", entry.groupCount, yards)
            else
                frame.distText = string.format("%d yd", math.floor((entry.distance or 0) + 0.5))
            end
            if hovered == frame and frame.lastTip ~= frame.distText then
                frame.lastTip = frame.distText
                ShowTooltip(frame)
            end
        end
        if selectedQuest and marker.questId == selectedQuest and frame.glowOn then
            glowHold = true
            PulseOutline(frame)
        end
    end
    return true
end

local function RunDraw()
    sinceDraw = 0
    local db = Hermes.db
    local facing = GetPlayerFacing()
    local half = math.rad((db.fov or 140) * 0.5)
    local width = db.width or 640
    local halfWidth = width * 0.5
    local fade = LineFade(width)
    if not facing or half <= 0 or not playerKnown then
        ReleaseActive()
        PlaceBearings(nil)
        lastVisibleKey = nil
        glowHold = false
        positionsDirty = false
        lastVisibleCount = 0
        if facing then
            lastFacing = facing
        end
        return
    end
    local faceMoved = not lastFacing or math.abs(Hermes.Wrap(facing - lastFacing)) >= FACE_EPS
    if faceMoved then
        PlaceBearings(facing, half, halfWidth, fade)
        lastFacing = facing
    end
    local visible = BuildVisible(facing, half, db.maxIcons or 40)
    lastVisibleCount = #visible
    local key = VisibleKey(visible)
    if key ~= lastVisibleKey or not Nudge(visible, half, halfWidth, fade) then
        Present(visible, half, halfWidth, fade)
        lastVisibleKey = key
        glowHold = false
        local selectedQuest = Hermes.SelectedQuest and Hermes.SelectedQuest()
        if selectedQuest then
            for index = 1, #visible do
                local marker = visible[index].marker
                if marker.questId == selectedQuest and not marker.badge then
                    glowHold = true
                    break
                end
            end
        end
    else
        lastVisibleKey = key
    end
    positionsDirty = false
end

local function WatchSettings(db)
    local range = db.range or 0
    local cluster = db.cluster and true or false
    local clusterRange = db.clusterRange or 120
    local maxIcons = db.maxIcons or 40
    if range ~= watchRange or cluster ~= watchCluster or clusterRange ~= watchClusterRange or maxIcons ~= watchMax then
        watchRange, watchCluster, watchClusterRange, watchMax = range, cluster, clusterRange, maxIcons
        markersDirty = true
        movedSinceBearings = true
    end
    local fov = db.fov or 140
    local width = db.width or 640
    local icon = db.iconSize or 22
    if fov ~= watchFov or width ~= watchWidth or icon ~= watchIcon then
        watchFov, watchWidth, watchIcon = fov, width, icon
        positionsDirty = true
        lastVisibleKey = nil
        lastFacing = nil
    end
end

local function RunGlow()
    sinceDraw = 0
    for index = 1, #active do
        local frame = active[index]
        if frame.glowOn then
            PulseOutline(frame)
        end
    end
end

local function DrawDue(facing)
    local faceMoved = facing and (not lastFacing or math.abs(Hermes.Wrap(facing - lastFacing)) >= FACE_EPS)
    if faceMoved or positionsDirty then
        return sinceDraw >= DRAW_INTERVAL
    end
    return false
end

function Hermes.Compass.Update(elapsed)
    local frame = Hermes.Compass.frame
    local db = Hermes.db
    if not frame or not db or not frame:IsShown() then return end

    local profiling = Hermes.PerfActive and Hermes.PerfAdd and debugprofilestop
    local frameStart = profiling and debugprofilestop() or nil
    local dt = elapsed or 0
    sinceCollect = sinceCollect + dt
    sinceCandidates = sinceCandidates + dt
    sinceLive = sinceLive + dt
    sinceDraw = sinceDraw + dt

    WatchSettings(db)

    if collectSoon or sinceCollect >= COLLECT_INTERVAL then
        Hermes.Enqueue("collect", RunCollect, true)
    end
    local facing = GetPlayerFacing()
    local spun = facing and facingAtBearings and math.abs(Hermes.Wrap(facing - facingAtBearings)) >= SPIN_EPS
    if markersDirty or (sinceCandidates >= CANDIDATE_INTERVAL and (movedSinceBearings or spun)) then
        Hermes.Enqueue("bearings", RunBearings, true)
    end
    if sinceLive >= LIVE_INTERVAL then
        Hermes.Enqueue("live", RunLive, false)
    end
    if DrawDue(facing) then
        Hermes.Enqueue("draw", RunDraw, false)
    elseif glowHold and sinceDraw >= GLOW_INTERVAL then
        Hermes.Enqueue("glow", RunGlow, false)
    end

    Hermes.Pump(1.5)

    if profiling then
        Hermes.PerfAdd("update:frame", debugprofilestop() - frameStart)
        Hermes.perfLastCandidates = lastCandidateCount
        Hermes.perfLastVisible = lastVisibleCount
    end
end

function Hermes.Compass.Init()
    if Hermes.Compass.frame then return end

    local frame = CreateFrame("Frame", "HermesCompass", UIParent)
    frame:SetFrameStrata("MEDIUM")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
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
    frame:SetScript("OnMouseUp", function(self, button)
        if button ~= "RightButton" then return end
        OpenContextMenu(self)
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

    local lineEdge = MakeLineParts(clip, "BACKGROUND")
    local lineFace = MakeLineParts(clip, "BORDER")
    ColorLine(lineEdge, 1, 1, 1, 0.15)
    ColorLine(lineFace, 0.08, 0.08, 0.08, 0.9)

    -- Own frame above clip so the crosshair draws over the line (clip is a child of frame).
    local marker = CreateFrame("Frame", nil, frame)
    marker:SetAllPoints()
    marker:SetFrameLevel(clip:GetFrameLevel() + 20)
    marker:EnableMouse(false)

    local centerEdge = marker:CreateTexture(nil, "OVERLAY")
    StyleCrosshair(centerEdge, 16)
    centerEdge:SetVertexColor(0.02, 0.02, 0.02, 0.85)
    centerEdge:SetPoint("CENTER")

    local center = marker:CreateTexture(nil, "OVERLAY")
    StyleCrosshair(center, 14)
    center:SetVertexColor(1, 0.92, 0.75, 0.95)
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
    Hermes.Compass.lineEdge = lineEdge
    Hermes.Compass.lineFace = lineFace
    Hermes.Compass.centerEdge = centerEdge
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
