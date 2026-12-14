-- core/SettingsSchema.lua
-- WHAT settings exist: their type, default, limits and label. The options screen is generated
-- from this list, so adding a setting here is all it takes for it to show up and persist.
-- Entries of the same `category` must stay next to each other (the options tab groups in order).
--
-- type = "boolean" | "number" (min/max/step) | "enum" (values)
-- hidden = true  -> stored like any setting but not shown on the options tab
-- note           -> shown in grey next to the label (used for features not built yet)
local _, NS = ...
local C = NS.C

NS.SettingsSchema = {
    -- General ---------------------------------------------------------------------------------
    { key = "general.minimapShown", type = "boolean", default = true,
      label = "Show minimap button", category = "General" },
    { key = "general.minimapAngle", type = "number", default = C.MINIMAP.DEFAULT_ANGLE,
      min = 0, max = 360, hidden = true, category = "General" },
    { key = "ui.scale", type = "number", default = 1, min = 0.7, max = 1.4, step = 0.05,
      format = "%.2f", label = "Window scale", category = "General" },

    -- Features: every feature has its own on/off switch (dev-standards Layer 2) ---------------
    { key = "features.recordDrops", type = "boolean", default = true,
      label = "Record loot drops", note = "not built yet", category = "Features" },
    { key = "features.recordPrices", type = "boolean", default = true,
      label = "Record auction house prices", note = "not built yet", category = "Features" },
    { key = "features.sessionTracker", type = "boolean", default = true,
      label = "Session tracker", note = "not built yet", category = "Features" },
    { key = "features.mapPanel", type = "boolean", default = true,
      label = "Herb table on the world map", note = "not built yet", category = "Features" },

    -- Debug -----------------------------------------------------------------------------------
    { key = "debug.level", type = "enum", values = C.LOG_LEVEL_ORDER, default = C.LOG_DEFAULT_LEVEL,
      label = "Log level", category = "Debug" },
    { key = "debug.printToChat", type = "boolean", default = false,
      label = "Print log lines to chat", category = "Debug" },
    { key = "debug.keepLines", type = "number", default = C.LOG_DEFAULT_KEEP,
      min = 50, max = 1000, step = 50, format = "%d", label = "Log lines kept", category = "Debug" },
}
