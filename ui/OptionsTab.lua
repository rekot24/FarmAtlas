-- ui/OptionsTab.lua
-- The Options screen. It is generated from the settings schema (core/SettingsSchema.lua), so a new
-- setting appears here automatically. Controls only call Settings.Set; they follow every change
-- through Settings.Subscribe, so a value changed by a slash command or a reset shows up too.
local _, NS = ...
local C, S, W = NS.C, NS.Settings, NS.Widgets

local O = C.OPTIONS

local function build(content)
    local controls = {}
    local y = -O.LEFT_MARGIN
    local lastCategory = nil

    for _, entry in ipairs(S.Schema()) do
        if not entry.hidden then
            if entry.category ~= lastCategory then
                if lastCategory then y = y - O.CATEGORY_GAP end
                local heading = W.Heading(content, entry.category)
                heading:SetPoint("TOPLEFT", content, "TOPLEFT", O.LEFT_MARGIN, y)
                y = y - O.HEADING_HEIGHT
                lastCategory = entry.category
            end

            local ctrl
            if entry.type == "boolean" then
                ctrl = W.Checkbox(content, entry.label, entry.note)
            elseif entry.type == "number" then
                ctrl = W.Slider(content, entry.label, entry.min, entry.max, entry.step, entry.format)
            elseif entry.type == "enum" then
                ctrl = W.CycleButton(content, entry.label, entry.values)
            end

            if ctrl then
                ctrl.frame:SetPoint("TOPLEFT", content, "TOPLEFT", O.ROW_INDENT, y)
                y = y - O.ROW_HEIGHT
                local key = entry.key
                ctrl.onChange = function(value) S.Set(key, value) end
                ctrl.SetValue(S.Get(key))
                controls[key] = ctrl
            end
        end
    end

    S.Subscribe("*", function(value, _, key)
        local ctrl = controls[key]
        if ctrl then ctrl.SetValue(value) end
    end)

    local reset = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    reset:SetSize(O.CYCLE_BUTTON_WIDTH + 40, O.CYCLE_BUTTON_HEIGHT + 2)
    reset:SetPoint("BOTTOMLEFT", content, "BOTTOMLEFT", O.LEFT_MARGIN, O.LEFT_MARGIN)
    reset:SetText("Reset all to defaults")
    reset:SetScript("OnClick", function() S.ResetAll() end)
end

NS.UI.RegisterTab("Options", build)
