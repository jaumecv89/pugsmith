-- The /pug command and the key bindings.
local _, ns = ...

local Commands = {}
ns.Commands = Commands

local function help()
  local L = ns.L
  print(ns.BRAND)
  print(L["  /pug: open the window"])
  print(L["  /pug ad: post the ad"])
  print(L["  /pug off, /pug replies, /pug auto: autopilot"])
  print(L["  /pug sr: import the soft reserves"])
  print(L["  /pug test: test mode, on or off"])
  print(L["  /pug minimap: show or hide the minimap button"])
  print(L["  /pug debug: diagnostic information"])
end

local function setMode(mode)
  return function()
    ns.Recruiter.setMode(mode)
    ns.MainWindow.open("recruit")
  end
end

local handlers = {
  ad = function()
    ns.Hero.post()
  end,
  off = function()
    ns.Recruiter.setMode("off")
  end,
  replies = setMode("reply"),
  auto = setMode("invite"),
  sr = function()
    ns.LootTab.openImport()
  end,
  test = function()
    ns.Simulator.toggle()
    ns.MainWindow.open("raid")
  end,
  minimap = function()
    ns.MinimapButton.setShown(PugilistDB.minimap.hide)
  end,
  debug = function()
    local missing = ns.Events.missing()
    print(ns.BRAND .. " " .. ns.Init.version())
    print(
      string.format(
        ns.L["Events missing on this client: %s"],
        #missing > 0 and table.concat(missing, ", ") or "0"
      )
    )
    print(string.format(ns.L["Whispers the game hid: %d"], ns.Whispers.hiddenCount()))
  end,
}

---Runs one /pug line.
---@param input string|nil
function Commands.run(input)
  local word = strtrim(input or ""):match("^(%S*)"):lower()
  if word == "" then
    ns.MainWindow.toggle()
  elseif handlers[word] then
    handlers[word]()
  else
    help()
  end
end

function Commands.register()
  SLASH_PUGILIST1 = "/pug"
  SLASH_PUGILIST2 = "/pugilist"
  SlashCmdList.PUGILIST = Commands.run
  BINDING_HEADER_PUGILIST = "Pugilist"
  BINDING_NAME_PUGILIST_TOGGLE = ns.L["Open the window"]
  BINDING_NAME_PUGILIST_POST = ns.L["Post the ad"]
end

-- Called by Bindings.xml. A key press counts as the player's own action, so the ad may go out.
function Pugilist_Toggle()
  ns.MainWindow.toggle()
end

function Pugilist_PostAd()
  ns.Hero.post()
end

return Commands
