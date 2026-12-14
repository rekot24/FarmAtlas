-- ui/MinimapButton.lua
-- The minimap button: the standard round ring, sits on the edge of the minimap, and can be dragged
-- around it. Its angle is saved in the settings store; showing/hiding it is a setting too.
-- Left click toggles the main window, right click opens the Options tab.
local _, NS = ...
local C, S = NS.C, NS.Settings

local M = C.MINIMAP

NS.MinimapButton = {}
local MB = NS.MinimapButton

local button = nil

-- Put the button on the minimap edge at the given angle (degrees; 0 = right, 90 = top).
local function placeAt(angle)
    local radians = math.rad(angle)
    local radius = Minimap:GetWidth() / 2 + M.EDGE_OFFSET
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", math.cos(radians) * radius, math.sin(radians) * radius)
end

-- Angle from the minimap centre to the mouse cursor.
local function cursorAngle()
    local centerX, centerY = Minimap:GetCenter()
    local cursorX, cursorY = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    cursorX, cursorY = cursorX / scale, cursorY / scale
    local atan2 = math.atan2 or function(y, x) return math.atan(y, x) end
    return math.deg(atan2(cursorY - centerY, cursorX - centerX)) % 360
end

local function showTooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("FarmAtlas")
    GameTooltip:AddLine("Left click: open or close the window", 1, 1, 1)
    GameTooltip:AddLine("Right click: options", 1, 1, 1)
    GameTooltip:AddLine("Drag: move around the minimap", 1, 1, 1)
    GameTooltip:Show()
end

local function applyVisibility(shown)
    if not button then return end
    if shown then button:Show() else button:Hide() end
end

--- Build the button. Call once after the player has logged in (the minimap exists by then).
function MB.Create()
    if button then return end
    button = CreateFrame("Button", "FarmAtlasMinimapButton", Minimap)
    button:SetSize(M.BUTTON_SIZE, M.BUTTON_SIZE)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(M.FRAME_LEVEL)
    button:RegisterForClicks("AnyUp")
    button:RegisterForDrag("LeftButton")
    button:SetHighlightTexture(M.HIGHLIGHT_TEXTURE)

    local background = button:CreateTexture(nil, "BACKGROUND")
    background:SetSize(M.BACKGROUND_SIZE, M.BACKGROUND_SIZE)
    background:SetTexture(M.BACKGROUND_TEXTURE)
    background:SetPoint("CENTER", button, "CENTER", 0, M.ICON_OFFSET_Y)

    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(M.ICON_SIZE, M.ICON_SIZE)
    icon:SetTexture(M.ICON_TEXTURE)
    icon:SetTexCoord(0.05, 0.95, 0.05, 0.95)
    icon:SetPoint("CENTER", button, "CENTER", 0, M.ICON_OFFSET_Y)

    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetSize(M.BORDER_SIZE, M.BORDER_SIZE)
    border:SetTexture(M.BORDER_TEXTURE)
    border:SetPoint("TOPLEFT")

    button:SetScript("OnClick", function(_, mouseButton)
        if mouseButton == "RightButton" then
            NS.UI.ShowWindow("Options")
        else
            NS.UI.ToggleWindow()
        end
    end)
    button:SetScript("OnEnter", showTooltip)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)

    button:SetScript("OnDragStart", function(self)
        GameTooltip:Hide()
        self:SetScript("OnUpdate", function() placeAt(cursorAngle()) end)
    end)
    button:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
        S.Set("general.minimapAngle", cursorAngle())
    end)

    placeAt(S.Get("general.minimapAngle"))
    applyVisibility(S.Get("general.minimapShown"))
    S.Subscribe("general.minimapAngle", function(angle) placeAt(angle) end)
    S.Subscribe("general.minimapShown", applyVisibility)
end
