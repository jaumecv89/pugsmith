-- The main window: header with the tabs, the shared strip (UI/Hero) and the chosen tab. A tab
-- registers itself with MainWindow.registerTab.
local addonName, ns = ...

local MainWindow = {}
ns.MainWindow = MainWindow

local WIDTH, HEIGHT = 1120, 740
local HEADER, HERO = 56, 88

local L = ns.L
local window, tabs, body
local modules, built = {}, {}

local TABS = {
  { id = "raid", label = "Raid" },
  { id = "recruit", label = "Recruit" },
  { id = "loot", label = "Loot" },
  { id = "messages", label = "Messages" },
  { id = "settings", label = "Settings" },
}

---@param id string
---@param module table { build(parent), refresh() }
function MainWindow.registerTab(id, module)
  modules[id] = module
end

local function selected()
  local id = PugsmithCharDB.windows.tab
  return modules[id] and id or "raid"
end

local function paint()
  local id = selected()
  tabs:setValue(id)
  window.header.badge:SetShown(ns.Simulator.active)
  window.header.leave:SetShown(ns.Simulator.active)
  ns.Hero.refresh(id)
  if not built[id] then
    local frame = CreateFrame("Frame", nil, body)
    frame:SetAllPoints()
    built[id] = frame
    modules[id].build(frame)
    ns.Theme.settle()
  end
  for tabId, frame in pairs(built) do
    frame:SetShown(tabId == id)
  end
  modules[id].refresh()
  tabs:setDot("recruit", id ~= "recruit" and ns.Recruiter.unread())
  tabs:setDot("loot", id ~= "loot" and #ns.LootMaster.pending() > 0)
end

local function applyRaid()
  ns.Theme.setZone(ns.Raids.get(PugsmithDB.plan.raid).accent)
  if window then
    ns.Widgets.paintBanner(window)
  end
end

local function build()
  local header
  window, header = ns.Widgets.window(
    "PugsmithMainWindow",
    WIDTH,
    HEIGHT,
    addonName,
    "main",
    nil,
    { kind = "Main", height = 260 }
  )
  window.header = header
  header:SetHeight(HEADER)
  local logo = header:CreateTexture(nil, "ARTWORK")
  logo:SetSize(28, 28)
  logo:SetTexture(ns.Theme.media .. "Logo")
  logo:SetPoint("LEFT", 20, 0)
  header.title:ClearAllPoints()
  header.title:SetPoint("LEFT", logo, "RIGHT", 10, 0)

  local options = {}
  for index, tab in ipairs(TABS) do
    options[index] = { value = tab.id, label = L[tab.label] }
  end
  tabs = ns.Widgets.tabs(header, options, function(id)
    MainWindow.open(id)
    -- This is the player's click, the only moment the game accepts a search.
    if id == "recruit" then
      ns.RecruitTab.searchIfOld()
    end
  end)
  tabs:SetPoint("LEFT", header.title, "RIGHT", 24, 0)
  header.badge:ClearAllPoints()
  header.leave = ns.Widgets.button(header, L["Leave test mode"], "ghost", ns.Simulator.stop)
  header.leave:SetPoint("RIGHT", header.close, "LEFT", -10, 0)
  header.badge:SetPoint("RIGHT", header.leave, "LEFT", -10, 0)

  local hero = CreateFrame("Frame", nil, window)
  hero:SetPoint("TOPLEFT", 0, -HEADER)
  hero:SetPoint("TOPRIGHT", 0, -HEADER)
  hero:SetHeight(HERO)
  ns.Hero.build(hero)

  body = CreateFrame("Frame", nil, window)
  body:SetSize(WIDTH, HEIGHT - HEADER - HERO)
  body:SetPoint("TOPLEFT", 0, -HEADER - HERO)
  window.onShow = paint
end

function MainWindow.toggle()
  if not window then
    build()
  end
  window:SetShown(not window:IsShown())
end

---@param tab string|nil
function MainWindow.open(tab)
  if not window then
    build()
  end
  if tab then
    PugsmithCharDB.windows.tab = tab
  end
  if window:IsShown() then
    paint()
  else
    window:Show()
  end
end

---@return boolean
function MainWindow.isShown()
  return window ~= nil and window:IsShown()
end

---@return string|nil the tab on screen
function MainWindow.current()
  return MainWindow.isShown() and selected() or nil
end

---@param scale number
function MainWindow.setScale(scale)
  if window then
    window:SetScale(scale)
  end
end

-- Many events can arrive in one frame (a raid moving zones): draw once.
local waiting = false
local function redraw()
  if waiting or not MainWindow.isShown() then
    return
  end
  waiting = true
  C_Timer.After(0, function()
    waiting = false
    if MainWindow.isShown() then
      paint()
    end
  end)
end

for _, message in ipairs({ "ROSTER", "RECRUIT", "FINDER", "LOOT", "ITEM_INFO", "SETTINGS" }) do
  ns.Events.subscribe(message, redraw)
end
ns.Events.subscribe("PLAN", function()
  applyRaid()
  redraw()
end)
ns.Events.subscribe("START", applyRaid)

return MainWindow
