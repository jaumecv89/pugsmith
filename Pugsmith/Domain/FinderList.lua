-- The players of the Group Finder in the order a leader needs them: by role, the missing ones
-- first. Their notes cannot be read here: the game gives addons a code that only the screen turns
-- into words.
local _, ns = ...

local FinderList = {}
ns.FinderList = FinderList

local MAX_LEVEL = 60

---A note as a window may show it: the game's own code whole, and any other text without its
---colours and links.
---@param note string|nil
---@return string
function FinderList.note(note)
  note = note or ""
  if note:find("^|K[^|]+|k$") then
    return note
  end
  return (note:gsub("|", "||"))
end

---@param player table { level }
---@return boolean
function FinderList.tooLow(player)
  return player.level ~= nil and player.level < MAX_LEVEL
end

-- "DAMAGER" holds whose reach is unknown.
local SECTIONS = { "TANK", "HEALER", "MELEE", "RANGED", "DAMAGER" }

-- How many of a section the raid is missing.
local function missingOf(section, needs)
  local role, reach = ns.Comp.split(section)
  if reach and needs.reach and reach ~= needs.reach then
    return 0
  end
  return needs[role]
end
FinderList.missing = missingOf

---The kinds a player offers, in the order of SECTIONS.
---@param player table
---@return string[]
function FinderList.kinds(player)
  local kinds = {}
  for _, role in ipairs(ns.Comp.ROLES) do
    if player.roles[role] then
      kinds[#kinds + 1] = role == "DAMAGER" and ns.Comp.reach(player) or role
    end
  end
  return kinds
end

-- The section a player is listed under: one that is missing if they offer it. Somebody whose
-- reach is unknown could be the melee or the ranged being looked for.
local function sectionOf(player, needs, wanted)
  local first
  for _, kind in ipairs(FinderList.kinds(player)) do
    if wanted then
      local _, reach = ns.Comp.split(wanted)
      if kind == wanted or (reach and kind == "DAMAGER") then
        return kind
      end
    elseif missingOf(kind, needs) > 0 then
      return kind
    else
      first = first or kind
    end
  end
  return first
end

local function byNote(a, b)
  local lowA, lowB = FinderList.tooLow(a), FinderList.tooLow(b)
  if lowA ~= lowB then
    return lowB
  end
  local noteA, noteB = a.comment ~= "", b.comment ~= ""
  if noteA ~= noteB then
    return noteA
  end
  return a.key < b.key
end

---The rows of the list: a header { header = kind, count } and then its players { player = … },
---those with a note first and those without the level last.
---@param players table[]
---@param needs table from Comp.needs
---@param wanted string|nil only this kind
---@return table[]
function FinderList.rows(players, needs, wanted)
  local sections = {}
  for _, section in ipairs(SECTIONS) do
    sections[section] = {}
  end
  for _, player in ipairs(players) do
    local section = sectionOf(player, needs, wanted)
    if section then
      table.insert(sections[section], player)
    end
  end
  local order = {}
  for _, missing in ipairs({ true, false }) do
    for _, each in ipairs(SECTIONS) do
      if (missingOf(each, needs) > 0) == missing then
        order[#order + 1] = each
      end
    end
  end
  local rows = {}
  for _, section in ipairs(order) do
    local list = sections[section]
    if #list > 0 then
      table.sort(list, byNote)
      rows[#rows + 1] = { header = section, count = #list }
      for _, player in ipairs(list) do
        rows[#rows + 1] = { player = player }
      end
    end
  end
  return rows
end

return FinderList
