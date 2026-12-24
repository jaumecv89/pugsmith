-- SavedVariables: defaults, checks on what was loaded, and the raid plan.
local _, ns = ...

local DB = {}
ns.DB = DB

DB.SCHEMA = 1

DB.DEFAULT_SETTINGS = {
  language = "auto", -- the windows: "es", "en" or "auto" (the client's)
  chatLanguage = "en", -- what other players read: "en" or "es"
  adCooldown = 120, -- seconds between two posts in a channel
  adSound = true,
  sounds = true,
  toasts = true,
  tellFull = true, -- whisper people there is no room for them
  fillFromWaitlist = true, -- a spot opens: the waiting list is next
  scale = 1,
  minQuality = 4, -- Epic
  rollSeconds = 20,
  linkMinutes = 5, -- between two posts of the soft reserve link in raid chat
  tooltips = true,
  finderAuto = false, -- search the finder again by itself while the list is open
  finderCard = true, -- the card beside the game's Group Finder window
}

DB.DEFAULT_MINIMAP = { angle = 215, hide = false }

DB.DEFAULT_PLAN = {
  raid = "onyxia",
  size = 40,
  tanks = 4,
  healers = 9,
  reach = "ANY", -- the damage wanted: "ANY", "MELEE" or "RANGED"
  minScore = 0,
  askAchievement = false,
  loot = "softres", -- one of Loot.SYSTEMS
  reserves = 1,
  plusOne = false,
  srRepeat = false, -- post the soft reserve link in raid chat by itself
  srLink = "",
  hardReserve = "",
  startTime = "",
  playstyle = "FunSerious", -- of the listing: a name in Enum.LFGEntryGeneralPlaystyle
}

local function copyDefaults(target, defaults)
  for key, value in pairs(defaults) do
    if type(target[key]) ~= type(value) then
      target[key] = value
    end
  end
  return target
end

local function tableOr(value)
  return type(value) == "table" and value or {}
end

-- Version 0.1.0 kept the loot rules as separate switches.
local function lootSystem(plan)
  for _, system in ipairs(ns.Loot.SYSTEMS) do
    if plan.loot == system then
      return system
    end
  end
  if plan.softReserve == nil then
    return DB.DEFAULT_PLAN.loot
  end
  return plan.softReserve and "softres"
    or plan.council and "council"
    or plan.msos and "msos"
    or "free"
end

---Account data. Anything missing or of the wrong type goes back to its default.
---@param saved any
---@return table
function DB.cleanAccount(saved)
  local db = tableOr(saved)
  db.schema = DB.SCHEMA
  db.settings = copyDefaults(tableOr(db.settings), DB.DEFAULT_SETTINGS)
  db.minimap = copyDefaults(tableOr(db.minimap), DB.DEFAULT_MINIMAP)
  db.plan = tableOr(db.plan)
  db.plan.loot = lootSystem(db.plan)
  db.plan.softReserve, db.plan.msos, db.plan.council = nil, nil, nil
  copyDefaults(db.plan, DB.DEFAULT_PLAN)
  -- The link and hard reserves of the other raids: { [raid] = { srLink, hardReserve } }.
  db.raidTexts = tableOr(db.raidTexts)
  -- Only the texts the player changed: { [kind] = text }.
  db.templates = tableOr(db.templates)
  -- Chat channels the ad goes to, by name.
  db.channels = tableOr(db.channels)
  -- People not to invite: { [key] = { name, reason } }.
  db.avoid = tableOr(db.avoid)
  -- Players met: { [key] = record }, see Domain/Memory.
  db.players = tableOr(db.players)
  -- Roles set by hand in the Raid tab: { [key] = kind }, see Comp.kind.
  db.roles = tableOr(db.roles)
  db.links = tableOr(db.links)
  if type(db.softres) ~= "table" or type(db.softres.players) ~= "table" then
    db.softres = nil
  end
  if type(db.session) ~= "table" or type(db.session.drops) ~= "table" then
    db.session = nil
  end
  return db
end

---Character data: windows and the state of the autopilot.
---@param saved any
---@return table
function DB.cleanCharacter(saved)
  local db = tableOr(saved)
  db.schema = DB.SCHEMA
  db.windows = tableOr(db.windows)
  return db
end

return DB
