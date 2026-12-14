-- luacheck configuration (not yet run: written alongside the milestone 1 code)
std = "lua51"
max_line_length = false

-- Globals this addon creates.
globals = { "FarmAtlasDB", "SlashCmdList", "UISpecialFrames", "SLASH_FARMATLAS1", "SLASH_FARMATLAS2" }

-- Globals WoW provides that the addon only reads.
read_globals = {
    "CreateFrame", "UIParent", "Minimap", "GameTooltip", "GetCursorPosition",
    "UnitName", "GetRealmName", "UnitFactionGroup", "time", "date",
    "GetNormalizedRealmName", "GetTime", "GetMoney", "UnitGUID", "GetNumLootItems", "GetLootSlotType", "GetLootSlotInfo",
    "GetLootSlotLink", "GetLootSourceInfo", "C_Map", "C_Spell", "C_Item", "C_Timer", "C_AuctionHouse",
}

-- The tests stand in for the game by defining its functions.
files["tests/"] = {
    globals = { "time", "date", "print", "UnitName", "GetRealmName", "GetNormalizedRealmName", "UnitFactionGroup" },
}
