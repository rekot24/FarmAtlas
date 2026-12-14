-- core/Constants.lua
-- Every named value lives here (dev-standards Layer 13: no magic numbers or strings).
-- NS is the private namespace table that WoW passes to every file of this addon.
local ADDON_NAME, NS = ...

NS.ADDON_NAME = ADDON_NAME

local function toSet(list)
    local set = {}
    for _, value in ipairs(list) do set[value] = true end
    return set
end

local C = {
    VERSION = "0.1.0",

    -- true  = programming mistakes (unknown setting key, etc.) throw a Lua error so we see them while building.
    -- false = the same mistakes are logged and the addon carries on (release behaviour).
    DEV_MODE = true,

    -- Bump when the shape of saved records changes; migrations key off this.
    SCHEMA_VERSION = 1,

    SLASH_COMMANDS = { "/fa", "/farmatlas" },

    -- Logging. Order matters: a level shows everything at or below its number.
    LOG_LEVEL_ORDER = { "off", "error", "warn", "info", "debug" },
    LOG_LEVELS = { off = 0, error = 1, warn = 2, info = 3, debug = 4 },
    LOG_DEFAULT_KEEP = 300,       -- how many log lines are kept in SavedVariables
    LOG_DEFAULT_LEVEL = "warn",
    LOG_SHOW_DEFAULT = 15,        -- lines printed by "/fa log" with no number

    -- Record vocabulary (see docs/DATA_MODEL.md).
    CATEGORIES = { "herb", "ore", "skin", "fish", "mob", "chest", "other" },
    SOURCE_TYPES = { "Creature", "GameObject", "Item", "Unknown" },
    FACTIONS = { "Alliance", "Horde", "Neutral" },
    MACHINE_ID_PREFIX = "m",
    UNKNOWN_NAME = "unknown",     -- stand-in when the game gives no character or realm name
    COPPER_PER_SILVER = 100,
    COPPER_PER_GOLD = 10000,

    -- Loot recording (milestone 2).
    GUID_ID_FIELD = 6,            -- field of a Creature/GameObject GUID (split on "-") that holds the object id
    GATHER = {
        WINDOW_SECONDS = 30,      -- a successful gather cast counts for a loot window opened this soon after
        -- Matched by id first (confirmed on Forever), then by lower-case spell name (English client).
        SPELL_IDS = { [11993] = "herb" },
        SPELL_NAMES = {
            ["herbalism"] = "herb", ["herb gathering"] = "herb",
            ["mining"] = "ore", ["skinning"] = "skin", ["fishing"] = "fish",
        },
    },
    LOOT = {
        SLOT_ITEM = 1,            -- GetLootSlotType results
        SLOT_MONEY = 2,
        SLOT_CURRENCY = 3,
        MONEY_SETTLE_SECONDS = 0.5, -- wait after the window closes for the coin to reach the character
        REPEAT_WINDOW_SECONDS = 60, -- reopening the same node this soon is not a new drop
        CORPSE_MEMORY_SECONDS = 600, -- a corpse can be revisited this long (it despawns); coin taken later joins its record
        RECENT_MAX = 20,          -- how many recent sources are remembered for revisit checks
        LAST_SHOW_DEFAULT = 5,    -- drops printed by "/fa last" with no number
    },

    -- Price capture (milestone 3).
    PRICE = {
        MIN_INTERVAL_SECONDS = 1800, -- one price record per item per kind of look this often
        KIND_BROWSE = "b",           -- a row of the browse list: lowest price and quantity only
        KIND_SEARCH = "s",           -- an item or commodity search: full listings, so a median too
        MAX_LISTINGS_READ = 500,     -- most listings read from one search result
        MATCH_SHOW_MAX = 5,          -- items printed by "/fa price" when a name matches several
    },

    -- Main window.
    WINDOW = {
        WIDTH = 620,
        HEIGHT = 470,
        TITLE_OFFSET_Y = -14,
        TAB_START_X = 14,
        TAB_Y = -40,
        TAB_WIDTH = 100,
        TAB_HEIGHT = 24,
        TAB_GAP = 4,
        CONTENT_TOP = -72,
        CONTENT_MARGIN = 14,
    },
    TABS = { "Session", "Map", "Prices", "Options" },

    -- Options tab layout.
    OPTIONS = {
        ROW_HEIGHT = 28,
        HEADING_HEIGHT = 26,
        CATEGORY_GAP = 10,
        LEFT_MARGIN = 10,
        ROW_INDENT = 20,
        ROW_WIDTH = 540,
        CONTROL_X = 260,          -- where sliders and buttons start inside a row
        SLIDER_WIDTH = 160,
        SLIDER_HEIGHT = 16,
        CYCLE_BUTTON_WIDTH = 120,
        CYCLE_BUTTON_HEIGHT = 22,
        NOTE_COLOR = "ff888888",
    },

    -- Minimap button. The numeric texture IDs are Blizzard's own minimap button art
    -- (border ring, background disc, hover glow) -- the same ones other addons use.
    MINIMAP = {
        BUTTON_SIZE = 31,
        BORDER_TEXTURE = 136430,
        BACKGROUND_TEXTURE = 136467,
        HIGHLIGHT_TEXTURE = 136477,
        ICON_TEXTURE = "Interface\\Icons\\Trade_Herbalism",
        BORDER_SIZE = 50,
        BACKGROUND_SIZE = 24,
        ICON_SIZE = 18,
        ICON_OFFSET_Y = 1,
        EDGE_OFFSET = 5,          -- pixels outside the minimap's edge the button centre sits
        DEFAULT_ANGLE = 200,      -- degrees, 0 = right, 90 = top
        FRAME_LEVEL = 8,
    },
}

C.CATEGORY_SET = toSet(C.CATEGORIES)
C.SOURCE_TYPE_SET = toSet(C.SOURCE_TYPES)
C.FACTION_SET = toSet(C.FACTIONS)

NS.C = C
