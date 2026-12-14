-- ui/Widgets.lua
-- Small hand-built controls (checkbox, slider, cycle button, heading). They use only basic frame
-- types and Blizzard's stock textures, so they do not depend on UI templates that can change
-- between game versions.
-- Each control is a table: { frame = <Frame>, SetValue = fn(value), onChange = fn(value) }.
-- The caller sets `onChange`; calling SetValue never triggers onChange (no feedback loops).
local _, NS = ...
local C = NS.C

local W = {}
NS.Widgets = W

local O = C.OPTIONS

function W.Heading(parent, text)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    fs:SetText(text)
    return fs
end

local function newRow(parent)
    local row = CreateFrame("Frame", nil, parent)
    row:SetSize(O.ROW_WIDTH, O.ROW_HEIGHT - 4)
    return row
end

local function labelWithNote(label, note)
    if not note then return label end
    return string.format("%s |c%s(%s)|r", label, O.NOTE_COLOR, note)
end

function W.Checkbox(parent, label, note)
    local ctrl = {}
    local row = newRow(parent)
    local cb = CreateFrame("CheckButton", nil, row)
    cb:SetSize(24, 24)
    cb:SetPoint("LEFT", row, "LEFT", 0, 0)
    cb:SetNormalTexture("Interface\\Buttons\\UI-CheckBox-Up")
    cb:SetPushedTexture("Interface\\Buttons\\UI-CheckBox-Down")
    cb:SetHighlightTexture("Interface\\Buttons\\UI-CheckBox-Highlight", "ADD")
    cb:SetCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check")
    local text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    text:SetPoint("LEFT", cb, "RIGHT", 4, 0)
    text:SetText(labelWithNote(label, note))
    cb:SetScript("OnClick", function(self)
        if ctrl.onChange then ctrl.onChange(self:GetChecked() and true or false) end
    end)
    ctrl.frame = row
    ctrl.SetValue = function(value) cb:SetChecked(value and true or false) end
    return ctrl
end

-- Drag to choose; the value is committed when the mouse button is released. (Applying it on every
-- step would resize the window under the cursor while dragging the window-scale slider.)
function W.Slider(parent, label, minValue, maxValue, step, valueFormat)
    local ctrl = {}
    local row = newRow(parent)
    local text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    text:SetPoint("LEFT", row, "LEFT", 0, 0)
    text:SetText(label)

    local slider = CreateFrame("Slider", nil, row, "BackdropTemplate")
    slider:SetOrientation("HORIZONTAL")
    slider:SetSize(O.SLIDER_WIDTH, O.SLIDER_HEIGHT)
    slider:SetPoint("LEFT", row, "LEFT", O.CONTROL_X, 0)
    slider:SetMinMaxValues(minValue, maxValue)
    slider:SetValueStep(step)
    slider:SetObeyStepOnDrag(true)
    slider:SetBackdrop({
        bgFile = "Interface\\Buttons\\UI-SliderBar-Background",
        edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
        tile = true, tileSize = 8, edgeSize = 8,
        insets = { left = 3, right = 3, top = 6, bottom = 6 },
    })
    slider:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")

    local valueText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    valueText:SetPoint("LEFT", slider, "RIGHT", 10, 0)

    slider:SetScript("OnValueChanged", function(_, value)
        valueText:SetText(string.format(valueFormat or "%s", value))
    end)
    slider:SetScript("OnMouseUp", function(self)
        if ctrl.onChange then ctrl.onChange(self:GetValue()) end
    end)

    ctrl.frame = row
    ctrl.SetValue = function(value) slider:SetValue(value) end
    return ctrl
end

-- A button that shows the current choice and moves to the next one on each click.
function W.CycleButton(parent, label, values)
    local ctrl = {}
    local row = newRow(parent)
    local text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    text:SetPoint("LEFT", row, "LEFT", 0, 0)
    text:SetText(label)

    local button = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    button:SetSize(O.CYCLE_BUTTON_WIDTH, O.CYCLE_BUTTON_HEIGHT)
    button:SetPoint("LEFT", row, "LEFT", O.CONTROL_X, 0)

    local current = values[1]
    button:SetScript("OnClick", function()
        local index = 1
        for i, v in ipairs(values) do
            if v == current then index = i end
        end
        local nextValue = values[(index % #values) + 1]
        if ctrl.onChange then ctrl.onChange(nextValue) end
    end)

    ctrl.frame = row
    ctrl.SetValue = function(value)
        current = value
        button:SetText(tostring(value))
    end
    return ctrl
end
