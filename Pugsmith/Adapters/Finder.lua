-- The Group Finder: searching for players who signed up alone, and the raid's own listing. The
-- game only accepts a search or a listing from the player's click.
local _, ns = ...

local Finder = {}
ns.Finder = Finder

local readable = ns.Group.readable
local TIMEOUT = 12
local AUTO = 30 -- seconds between searches the player did not ask for
local HOLD, GATHER = 0.3, 0.5

local state = { searching = false, at = nil, failed = false }
Finder.state = state

local results = {}
-- New results that wait while `Finder.still` says that the list must not move.
local waiting

---Set by the window: true while the player is about to click on the list.
---@type function|nil
Finder.still = nil

local function settle()
  if not waiting then
    return
  end
  if Finder.still and Finder.still() then
    C_Timer.After(HOLD, settle)
    return
  end
  results, waiting = waiting, nil
  ns.Events.send("FINDER")
end

local function offer(list)
  local held = waiting ~= nil
  waiting = list
  if not held then
    settle()
  end
end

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
  state.tried = GetTime()
  if ns.Simulator.active then
    state.at = GetTime()
    offer(ns.Simulator.finder())
    return true
  end
  local category, activities = Finder.activities(ns.Raids.get(PugsmithDB.plan.raid))
  if not category then
    state.failed = true
    ns.Events.send("FINDER")
    return false
  end
  state.searching, state.failed, state.foreign = true, false, false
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

---Searches again when the last try is old. From the player's click or key press only, whatever they
---press it for.
function Finder.refreshIfOld()
  local old = not state.tried or GetTime() - state.tried >= AUTO
  -- With the game's own window open, a search would change what the player is reading there.
  local busy = LFGParentFrame and LFGParentFrame:IsShown() or Finder.still and Finder.still()
  if old and not busy then
    Finder.search()
  end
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
    id = id,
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
  local list = {}
  local _, ids = C_LFGList.GetFilteredSearchResults()
  for _, id in ipairs(ids or {}) do
    local player = readPlayer(id)
    if player then
      list[#list + 1] = player
    end
  end
  return list
end

-- Reads the same players again: whoever left the finder or joined a group goes.
local function reread()
  local list = {}
  for _, old in ipairs(waiting or results) do
    local player = readPlayer(old.id)
    if player and player.key == old.key then
      list[#list + 1] = player
    end
  end
  return list
end

---Players from the last search.
---@return table[]
function Finder.results()
  return results
end

function Finder.clear()
  results, waiting = {}, nil
  state.at, state.tried, state.failed = nil, nil, false
end

---Seconds since the last results, or nil before the first search.
---@return number|nil
function Finder.age()
  return state.at and GetTime() - state.at
end

ns.Events.on("LFG_LIST_SEARCH_RESULTS_RECEIVED", function()
  if not state.searching then
    -- Searched from the game's own window: its results have taken the place of these.
    state.foreign = true
    return
  end
  state.searching, state.failed, state.at = false, false, GetTime()
  offer(readResults())
end)

-- The game tells by itself when somebody it already found changes; it comes many times at once.
local gathering = false
ns.Events.on("LFG_LIST_SEARCH_RESULT_UPDATED", function()
  if gathering then
    return
  end
  gathering = true
  C_Timer.After(GATHER, function()
    gathering = false
    if state.at and not (state.searching or state.foreign or ns.Simulator.active) then
      offer(reread())
    end
  end)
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
