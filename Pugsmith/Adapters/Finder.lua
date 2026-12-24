-- The Group Finder: searching for players who signed up alone, and the raid's own listing. The
-- game only accepts a search or a listing from the player's click.
local _, ns = ...

local Finder = {}
ns.Finder = Finder

local readable = ns.Group.readable
local TIMEOUT = 12

local state = { searching = false, at = nil, failed = false }
Finder.state = state

local results = {}

local function field(value, fallback)
  if readable(value) then
    return value
  end
  return fallback
end

---The Group Finder's activities for a raid.
---@param raid table
---@return number|nil category
---@return number[]|nil activities
function Finder.activities(raid)
  if not (C_LFGList and C_LFGList.GetAvailableCategories) then
    return nil
  end
  for _, category in ipairs(C_LFGList.GetAvailableCategories()) do
    local found = {}
    for _, id in ipairs(C_LFGList.GetAvailableActivities(category) or {}) do
      local info = C_LFGList.GetActivityInfoTable(id)
      if info and ns.Raids.find(info.fullName) == raid then
        found[#found + 1] = id
      end
    end
    if #found > 0 then
      return category, found
    end
  end
  return nil
end

-- Every language the finder offers: without a filter it only answers with the client's own.
local function languages()
  local offered = C_LFGList.GetAvailableLanguageSearchFilter
    and C_LFGList.GetAvailableLanguageSearchFilter()
  if type(offered) ~= "table" then
    return nil
  end
  local filter = {}
  for _, code in ipairs(offered) do
    filter[code] = true
  end
  return next(filter) and filter or nil
end

---Searches the plan's raid. From a click only.
---@return boolean started
function Finder.search()
  if state.searching then
    return false
  end
  if ns.Simulator.active then
    state.at = GetTime()
    results = ns.Simulator.finder()
    ns.Events.send("FINDER")
    return true
  end
  local category, activities = Finder.activities(ns.Raids.get(PugsmithDB.plan.raid))
  if not category then
    state.failed = true
    ns.Events.send("FINDER")
    return false
  end
  state.searching, state.failed = true, false
  C_LFGList.Search(category, 0, 0, languages(), false, nil, activities)
  C_Timer.After(TIMEOUT, function()
    if state.searching then
      state.searching, state.failed = false, true
      ns.Events.send("FINDER")
    end
  end)
  ns.Events.send("FINDER")
  return true
end

-- The enum's name of a playstyle, or nil.
local function styleName(value)
  value = field(value, nil)
  for name, number in pairs(Enum and Enum.LFGEntryGeneralPlaystyle or {}) do
    if number == value and name ~= "None" then
      return name
    end
  end
end

-- One player who signed up alone, or nil for groups and for the player's own listing.
local function readPlayer(id)
  local info = C_LFGList.GetSearchResultInfo(id)
  if not info or field(info.isDelisted, false) or field(info.hasSelf, false) then
    return nil
  end
  local name = field(info.leaderName)
  if not name or field(info.numMembers, 0) > 1 then
    return nil
  end
  local player = C_LFGList.GetSearchResultPlayerInfo(id, 1)
  if not player then
    return nil
  end
  local offered = field(player.lfgRoles, {})
  return {
    key = ns.Group.key(name),
    name = ns.Group.clean(name),
    class = field(player.classFilename),
    level = field(player.level),
    zone = field(player.areaName),
    comment = field(info.comment, ""),
    style = styleName(info.generalPlaystyle),
    roles = {
      TANK = field(offered.tank, false),
      HEALER = field(offered.healer, false),
      DAMAGER = field(offered.dps, false),
    },
  }
end

local function readResults()
  results = {}
  local _, ids = C_LFGList.GetFilteredSearchResults()
  for _, id in ipairs(ids or {}) do
    local player = readPlayer(id)
    if player then
      results[#results + 1] = player
    end
  end
end

---Players from the last search.
---@return table[]
function Finder.results()
  return results
end

function Finder.clear()
  results = {}
  state.at, state.failed = nil, false
end

---Seconds since the last results, or nil before the first search.
---@return number|nil
function Finder.age()
  return state.at and GetTime() - state.at
end

ns.Events.on("LFG_LIST_SEARCH_RESULTS_RECEIVED", function()
  if not state.searching then
    return
  end
  state.searching, state.failed, state.at = false, false, GetTime()
  readResults()
  ns.Events.send("FINDER")
end)

ns.Events.on("LFG_LIST_SEARCH_FAILED", function()
  if state.searching then
    state.searching, state.failed = false, true
    ns.Events.send("FINDER")
  end
end)

---@return boolean
function Finder.listed()
  if ns.Simulator.active then
    return ns.Simulator.listed == true
  end
  return C_LFGList and C_LFGList.HasActiveEntryInfo and C_LFGList.HasActiveEntryInfo() or false
end

---What the listing says now, as the game has it.
---@return table|nil { style = a name in Enum.LFGEntryGeneralPlaystyle or nil, note = text, "" for
---none, or nil when it cannot be read }
function Finder.listing()
  if not Finder.listed() then
    return nil
  end
  if ns.Simulator.active then
    return { style = PugsmithDB.plan.playstyle, note = "" }
  end
  local entry = C_LFGList.GetActiveEntryInfo() or {}
  return { style = styleName(entry.generalPlaystyle), note = field(entry.comment, nil) }
end

-- What the raid is listed with, or nil when the game has no activity for it.
local function listingData()
  local _, activities = Finder.activities(ns.Raids.get(PugsmithDB.plan.raid))
  if not activities then
    return nil
  end
  -- The game asks every listing for a playstyle.
  local styles = Enum and Enum.LFGEntryGeneralPlaystyle
  return {
    activityIDs = activities,
    newPlayerFriendly = false,
    generalPlaystyle = styles and (styles[PugsmithDB.plan.playstyle] or styles.FunSerious),
  }
end

---Sends the listing again with the plan's raid and playstyle, and the note typed in the game's
---window. From a click only.
---@return string|nil problem "activity" or "refused"
function Finder.updateListing()
  if ns.Simulator.active then
    ns.Events.send("FINDER")
    return nil
  end
  local data = listingData()
  if not data then
    return "activity"
  end
  -- What the player chose in the game's window stays.
  local entry = C_LFGList.GetActiveEntryInfo() or {}
  data.voiceMode = field(entry.voiceMode, nil)
  data.newPlayerFriendly = field(entry.newPlayerFriendly, false)
  return not pcall(C_LFGList.UpdateListing, data) and "refused" or nil
end

---Lists the raid in the Group Finder, or takes the listing down. From a click only. The game does
---not let an addon write the listing's note.
---@return string|nil problem "activity" or "refused"
function Finder.toggleListing()
  if ns.Simulator.active then
    ns.Simulator.listed = not ns.Simulator.listed
    ns.Events.send("FINDER")
    return nil
  end
  if Finder.listed() then
    C_LFGList.RemoveListing()
    return nil
  end
  local data = listingData()
  if not data then
    return "activity"
  end
  return not pcall(C_LFGList.CreateListing, data) and "refused" or nil
end

ns.Events.on("LFG_LIST_ACTIVE_ENTRY_UPDATE", function()
  ns.Events.send("FINDER")
end)

return Finder
