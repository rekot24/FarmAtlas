-- ui/MainWindow.lua
-- The main window: a movable frame with one tab per screen. This file only builds the frame and
-- switches tabs; each tab's contents come from a builder registered with UI.RegisterTab(name, fn),
-- so adding a screen never means editing this file. Tabs with no builder yet show a short
-- "not built yet" message. The window reads and writes nothing except its own position and scale.
local _, NS = ...
local C, S = NS.C, NS.Settings

NS.UI = NS.UI or {}
local UI = NS.UI

local WIN = C.WINDOW
local tabBuilders = {}   -- tab name -> function(contentFrame)
local frame = nil
local tabButtons = {}
local tabFrames = {}

--- Register the function that fills a tab. Call at file load; the tab is built the first time it is opened.
function UI.RegisterTab(name, builder)
    tabBuilders[name] = builder
end

local function selectTab(name)
    for _, tabName in ipairs(C.TABS) do
        local button, content = tabButtons[tabName], tabFrames[tabName]
        if tabName == name then
            if not content then
                content = CreateFrame("Frame", nil, frame)
                content:SetPoint("TOPLEFT", frame, "TOPLEFT", WIN.CONTENT_MARGIN, WIN.CONTENT_TOP)
                content:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -WIN.CONTENT_MARGIN, WIN.CONTENT_MARGIN)
                tabFrames[tabName] = content
                local builder = tabBuilders[tabName]
                if builder then
                    builder(content)
                else
                    local msg = content:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
                    msg:SetPoint("TOPLEFT", 10, -10)
                    msg:SetText("The " .. tabName .. " screen is not built yet.")
                end
            end
            content:Show()
            button:Disable()
        else
            if content then content:Hide() end
            button:Enable()
        end
    end
    UI.currentTab = name
end

local function savePosition()
    local point, _, relPoint, x, y = frame:GetPoint()
    NS.db.ui.window = { point = point, relPoint = relPoint, x = x, y = y }
end

local function restorePosition()
    frame:ClearAllPoints()
    local pos = NS.db.ui.window
    if pos and pos.point then
        frame:SetPoint(pos.point, UIParent, pos.relPoint or pos.point, pos.x or 0, pos.y or 0)
    else
        frame:SetPoint("CENTER")
    end
end

local function create()
    frame = CreateFrame("Frame", "FarmAtlasMainFrame", UIParent, "BackdropTemplate")
    frame:SetSize(WIN.WIDTH, WIN.HEIGHT)
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 32,
        insets = { left = 8, right = 8, top = 8, bottom = 8 },
    })
    frame:SetScale(S.Get("ui.scale"))
    S.Subscribe("ui.scale", function(value) frame:SetScale(value) end)
    restorePosition()
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        savePosition()
    end)
    table.insert(UISpecialFrames, "FarmAtlasMainFrame")   -- Esc closes the window

    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOP", 0, WIN.TITLE_OFFSET_Y)
    title:SetText("FarmAtlas " .. C.VERSION)

    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -4, -4)

    for i, tabName in ipairs(C.TABS) do
        local button = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
        button:SetSize(WIN.TAB_WIDTH, WIN.TAB_HEIGHT)
        button:SetPoint("TOPLEFT", frame, "TOPLEFT",
            WIN.TAB_START_X + (i - 1) * (WIN.TAB_WIDTH + WIN.TAB_GAP), WIN.TAB_Y)
        button:SetText(tabName)
        button:SetScript("OnClick", function() selectTab(tabName) end)
        tabButtons[tabName] = button
    end
    selectTab(C.TABS[1])
end

--- Open the window (creating it on first use), optionally on a given tab.
function UI.ShowWindow(tabName)
    if not frame then create() end
    if tabName and tabButtons[tabName] then selectTab(tabName) end
    frame:Show()
end

function UI.ToggleWindow()
    if frame and frame:IsShown() then frame:Hide() else UI.ShowWindow() end
end
