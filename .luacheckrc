-- luacheck configuration. Lua 5.1 plus the part of the WoW API Pugsmith uses.
-- Adding a WoW global here is a deliberate act: prefer C_* namespaces (see CLAUDE.md).
std = "lua51"
max_line_length = 100
codes = true
exclude_files = { ".release/", "node_modules/" }

-- Unused `self` is normal in WoW script handlers.
self = false

-- Globals Pugsmith is allowed to write.
globals = {
  "PugsmithDB",
  "PugsmithCharDB",
  "SLASH_PUGSMITH1",
  "SLASH_PUGSMITH2",
  "BINDING_HEADER_PUGSMITH",
  "BINDING_NAME_PUGSMITH_TOGGLE",
  "BINDING_NAME_PUGSMITH_POST",
  -- Called by Bindings.xml and by the addon compartment.
  "Pugsmith_Toggle",
  "Pugsmith_PostAd",
  "Pugsmith_OnAddonCompartmentClick",
  -- Windows add their names so Escape closes them.
  "UISpecialFrames",
  SlashCmdList = { fields = { "PUGSMITH" } },
}

read_globals = {
  "Ambiguate",
  "BIND_TRADE_TIME_REMAINING",
  "C_AddOns",
  "C_ChatInfo",
  "C_ClassColor",
  "C_Container",
  "C_EncodingUtil",
  "C_Item",
  "C_LFGList", "ChatFrameUtil",
  "C_PartyInfo",
  "C_RestrictedActions",
  "C_Timer",
  "C_TooltipInfo",
  "CreateFrame",
  "Enum",
  "GameTooltip",
  "GetChannelList",
  "GetCursorPosition",
  "GetItemIcon",
  "GetItemInfo",
  "GetItemQualityColor",
  "GetLocale",
  "GetLootSlotInfo",
  "GetLootSlotLink",
  "GetLootSlotType",
  "GetLootSourceInfo",
  "GetNormalizedRealmName",
  "GetNumGroupMembers",
  "GetNumLootItems",
  "GetPlayerInfoByGUID",
  "GetRaidRosterInfo",
  "GetTime",
  "HandleModifiedItemClick",
  "HideUIPanel",
  "GetCurrentKeyBoardFocus", "InCombatLockdown",
  "IsAltKeyDown",
  "IsInGroup",
  "IsInRaid",
  "IsShiftKeyDown",
  "LFGParentFrame",
  "LOCALIZED_CLASS_NAMES_MALE",
  "MenuUtil",
  "Minimap",
  "NUM_BAG_SLOTS",
  "PixelUtil",
  "PlaySound",
  "RAID_CLASS_COLORS",
  "RANDOM_ROLL_RESULT",
  "ReloadUI",
  "SOUNDKIT",
  "STANDARD_TEXT_FONT",
  "SendChatMessage",
  "SetRaidSubgroup",
  "SwapRaidSubgroup",
  "TooltipDataProcessor",
  "UIParent",
  "UnitClass",
  "UnitGroupRolesAssigned",
  "UnitIsConnected",
  "UnitIsGroupAssistant",
  "UnitIsGroupLeader",
  "UnitIsUnit",
  "UnitName",
  "canaccessvalue",
  "date",
  "hooksecurefunc",
  "issecretvalue",
  "strtrim",
  "time",
  "wipe",
}

files["tests/"] = { std = "+busted", globals = { "_G" } }

-- One string per line, however long.
files["Pugsmith/Locales/"] = { max_line_length = false }
files["Pugsmith/Domain/Templates.lua"] = { max_line_length = false }
files["Pugsmith/UI/RecruitTab.lua"] = { max_line_length = 140 }
