-- Gives a drop by hand: the raiders, the ones who reserved it first. A loot council works with it.
local _, ns = ...

local GiveWindow = {}
ns.GiveWindow = GiveWindow

local WIDTH, HEIGHT = 360, 520
local ROW = 32

local L = ns.L
local window, icon, name, detail, search, list, give
local dropId, chosen

local function c()
  return ns.Theme.colors
end

local function drop()
  local session = ns.LootMaster.session()
  local found = session and dropId and ns.Loot.find(session, dropId)
  return found and found.status == "pending" and found or nil
end

local function raiders(item)
  local received = {}
  for _, entry in ipairs(ns.Loot.received(ns.LootMaster.session())) do
    received[entry.key] = entry.count
  end
  local reserved = {}
  for _, holder in ipairs(ns.LootMaster.holders(item.id)) do
    reserved[holder.key] = true
  end
  local wanted = strtrim(search:text()):lower()
  local found = {}
  for key, member in pairs(ns.Group.roster()) do
    if member.name:lower():find(wanted, 1, true) then
      found[#found + 1] = {
        key = key,
        name = member.name,
        class = member.class or "",
        kind = ns.Comp.kind(member),
        reserved = reserved[key],
        received = received[key],
      }
    end
  end
  table.sort(found, function(a, b)
    if a.reserved ~= b.reserved then
      return a.reserved == true
    elseif a.class ~= b.class then
      return a.class < b.class
    end
    return a.key < b.key
  end)
  return found
end

local function paint()
  local current = drop()
  if not current then
    window:Hide()
    return
  end
  local r, g, b = ns.Items.qualityColor(current.item.quality)
  icon:setItem(current.item)
  name:SetText(current.item.name)
  name:SetTextColor(ns.Theme.lighten(r, g, b, 0.35))
  detail:SetText(current.boss or L["Added by hand"])
  if chosen and not ns.Group.roster()[chosen.key] then
    chosen = nil
  end
  list:setItems(raiders(current.item))
  give:setText(chosen and string.format(L["Give it to %s"], chosen.name) or L["Choose a raider"])
  give:setEnabled(chosen ~= nil)
end

local function buildRow(row)
  ns.Widgets.hoverRow(row)
  row.on = ns.Widgets.round(row, 6, c().zoneDim, "fill", "BACKGROUND", -3)
  row.icon = ns.Widgets.classIcon(row, 20)
  row.icon:SetPoint("LEFT", 10, 0)
  row.name = ns.Widgets.label(row, 13, c().ink, "medium")
  row.name:SetPoint("LEFT", 40, 0)
  row.role = ns.Widgets.roleIcon(row, 14)
  row.role:SetPoint("LEFT", row.name, "RIGHT", 8, 0)
  row.received = ns.Widgets.label(row, 12, c().mute)
  row.received:SetPoint("RIGHT", -52, 0)
  row.badge = ns.Widgets.badge(row)
  row.badge:SetPoint("RIGHT", -8, 0)
  row.badge:set("SR", "SR")
  row:SetScript("OnClick", function()
    chosen = row.raider
    paint()
  end)
end

local function paintRow(row, raider)
  row.raider = raider
  row.on:setColor(c().zoneDim)
  row.on:setShown(chosen ~= nil and chosen.key == raider.key)
  row.icon:setClass(raider.class)
  row.name:SetText(raider.name)
  row.name:SetTextColor(ns.Widgets.classColor(raider.class))
  row.role:setRole(raider.kind, raider.kind == "DAMAGER" and c().mute or nil)
  row.received:SetText(raider.received and ns.Words.items(raider.received) or "")
  row.badge:SetShown(raider.reserved == true)
end

local function build()
  local header
  window, header = ns.Widgets.window(
    "PugsmithGiveWindow",
    WIDTH,
    HEIGHT,
    L["Give"],
    "give",
    { "CENTER", "CENTER", 0, 0 },
    { kind = "Roll", height = 150 }
  )
  window:SetFrameStrata("DIALOG")
  header.badge:Hide()
  icon = ns.Widgets.itemIcon(window, 40)
  icon:SetPoint("TOPLEFT", 18, -52)
  name = ns.Widgets.label(window, 15, c().ink, "display")
  name:SetPoint("TOPLEFT", 70, -55)
  name:SetWidth(WIDTH - 88)
  detail = ns.Widgets.label(window, 12, c().mute)
  detail:SetPoint("TOPLEFT", 70, -76)
  detail:SetWidth(WIDTH - 170)
  local remove = ns.Widgets.button(window, L["Take off"], "quiet", function()
    ns.LootMaster.remove(dropId)
  end)
  remove:SetPoint("TOPRIGHT", -18, -73)
  ns.Widgets.tip(remove, L["Added by mistake: takes it off the list."])
  search =
    ns.Widgets.input(window, WIDTH - 36, { placeholder = L["Find a raider"], onType = paint })
  search:SetPoint("TOPLEFT", 18, -106)
  list = ns.Widgets.list(window, ROW, buildRow, paintRow)
  list:SetPoint("TOPLEFT", 10, -146)
  list:SetSize(WIDTH - 20, ROW * 9 + 10)
  give = ns.Widgets.button(window, "", "primary", function()
    local current = drop()
    if current and chosen then
      ns.LootMaster.award(current.id, chosen.key, chosen.reserved and "SR" or "GIVEN")
    end
  end)
  give:SetPoint("BOTTOMRIGHT", -18, 18)
  local disenchant = ns.Widgets.button(window, L["Disenchant"], "quiet", function()
    ns.LootMaster.disenchant(dropId)
  end)
  disenchant:SetPoint("BOTTOMLEFT", 18, 18)
end

---@param id number the drop to give
function GiveWindow.open(id)
  if not window then
    build()
  end
  dropId, chosen = id, nil
  search.box:ClearFocus()
  search:setText("")
  window:Show()
  paint()
end

for _, message in ipairs({ "LOOT", "PLAN" }) do
  ns.Events.subscribe(message, function()
    if window and window:IsShown() then
      paint()
    end
  end)
end

return GiveWindow
