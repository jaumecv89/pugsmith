-- Starts the addon once its saved variables are loaded.
local addonName, ns = ...

local Init = {}
ns.Init = Init

ns.BRAND = "|cffff8a7dPugsmith|r"

---The version from the TOC; "dev" when running from the repository.
---@return string
function Init.version()
  local value = C_AddOns.GetAddOnMetadata(addonName, "Version")
  if type(value) ~= "string" or value:find("@", 1, true) then
    return "dev"
  end
  return value
end

local function start()
  PugsmithDB = ns.DB.cleanAccount(PugsmithDB)
  PugsmithCharDB = ns.DB.cleanCharacter(PugsmithCharDB)
  ns.Locale.apply(PugsmithDB.settings.language)
  ns.Recruiter.start()
  ns.MinimapButton.init()
  ns.LootWatch.start()
  ns.Tooltip.start()
  ns.Commands.register()
  C_Timer.NewTicker(1, function()
    ns.Recruiter.tick()
    ns.LootMaster.tick()
  end)
  ns.Events.send("START")
end

-- The game only says "an AddOn"; name Pugsmith, once per function.
local reported = {}
local function onBlocked(_, blockedAddon, functionName)
  if blockedAddon == addonName and not reported[functionName] then
    reported[functionName] = true
    print(string.format(ns.L["%s: the game blocked %s."], ns.BRAND, tostring(functionName)))
  end
end

ns.Events.on("ADDON_ACTION_BLOCKED", onBlocked)
ns.Events.on("ADDON_ACTION_FORBIDDEN", onBlocked)
ns.Events.on("PLAYER_LOGOUT", ns.Simulator.onLogout)
ns.Events.on("ADDON_LOADED", function(_, name)
  if name == addonName then
    start()
  end
end)

return Init
