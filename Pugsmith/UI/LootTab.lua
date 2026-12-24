-- The Loot tab: the soft reserve list on the left; on the right the night's drops, or everything
-- reserved.
local _, ns = ...

local LootTab = {}
ns.LootTab = LootTab

local L = ns.L
local LEFT, RIGHT = 344, 712
local ROW, ROW_RESERVE, ROW_NAME = 58, 52, 32
local TRADE_WARNING = 900

local cardTitle, importButton, clearButton, remindButton, softTitle, softDetail
local missingTitle, missingList
local steps
local viewTabs, list, empty, sessionButton, exportButton
local reserveList
local view = "drops"
local confirmEnd, confirmClear = false, false

local function c()
  return ns.Theme.colors
end

---Opens the window where the softres.it export is pasted.
function LootTab.openImport()
  ns.Dialog.open({
    title = L["Import soft reserves"],
    help = L["On softres.it, lock the raid, press the Gargul export (or CSV) and paste it here."],
    accept = L["Import"],
    onAccept = function(text)
      if not ns.LootMaster.import(text) then
        return L["That is not a softres.it export."]
      end
      print(
        string.format(
          L["%s: soft reserves of %d players imported."],
          ns.BRAND,
          #PugsmithDB.softres.players
        )
      )
    end,
  })
end

-- Next raider without a reserve, for a name on the list that matches nobody: click to try each.
local function linkUnmatched(player)
  local current = ns.LootMaster.view()
  if not current or #current.missing == 0 then
    return
  end
  if MenuUtil and MenuUtil.CreateContextMenu then
    MenuUtil.CreateContextMenu(UIParent, function(_, menu)
      menu:CreateTitle(string.format(L["Who is %s?"], player.name))
      local roster = ns.Group.roster()
      for _, key in ipairs(current.missing) do
        menu:CreateButton(roster[key] and roster[key].name or key, function()
          ns.LootMaster.link(player.name, key)
        end)
      end
    end)
  end
end

local function buildMissingRow(row)
  ns.Widgets.hoverRow(row)
  row.icon = ns.Widgets.classIcon(row, 20)
  row.icon:SetPoint("LEFT", 8, 0)
  row.name = ns.Widgets.label(row, 13, c().ink, "medium")
  row.name:SetPoint("LEFT", 36, 0)
  row.name:SetWidth(140)
  row.note = ns.Widgets.label(row, 12, c().dim)
  row.note:SetPoint("RIGHT", -8, 0)
  row:SetScript("OnClick", function()
    if row.entry.player then
      linkUnmatched(row.entry.player)
    end
  end)
end

local function paintMissingRow(row, entry)
  row.entry = entry
  row.icon:setClass(entry.class)
  row.name:SetText(entry.name)
  row.name:SetTextColor(ns.Widgets.classColor(entry.class))
  row.note:SetText(entry.note)
  row.note:SetTextColor(unpack(entry.player and c().warn or c().dim))
end

-- How the list gets here, while there is none.
local function buildSteps(card)
  steps = CreateFrame("Frame", nil, card)
  steps:SetPoint("TOPLEFT", 16, -194)
  steps:SetSize(LEFT - 32, 230)
  local previous
  local index = 0
  for _, text in ipairs({
    L["Create the raid on softres.it and share its link."],
    L["Write the link in the Raid tab: Pugsmith sends it to whoever joins or asks."],
    L["Before the first boss, lock the list, export it and import it here."],
  }) do
    local label = ns.Widgets.label(steps, 13, c().mute)
    if previous then
      label:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", 0, -20)
    else
      label:SetPoint("TOPLEFT", 42, -2)
    end
    previous = label
    local circle = CreateFrame("Frame", nil, steps)
    circle:SetSize(28, 28)
    circle:SetPoint("TOPLEFT", label, "TOPLEFT", -42, 2)
    ns.Widgets.round(circle, 9, c().zoneDim)
    local number = ns.Widgets.label(circle, 14, c().zoneBright, "display")
    number:SetPoint("CENTER")
    index = index + 1
    number:SetText(index)
    label:SetWidth(LEFT - 76)
    label:SetWordWrap(true)
    label:SetSpacing(3)
    label:SetText(text)
  end
end

local function buildSoftres(parent)
  local card = ns.Widgets.card(parent)
  card:SetPoint("TOPLEFT", 24, 0)
  card:SetSize(LEFT, 572)
  cardTitle = ns.Widgets.label(card, 15, c().ink, "display")
  cardTitle:SetPoint("TOPLEFT", 16, -16)
  softTitle = ns.Widgets.label(card, 28, c().ink, "display")
  softTitle:SetPoint("TOPLEFT", 16, -48)
  softDetail = ns.Widgets.label(card, 13, c().mute)
  softDetail:SetPoint("TOPLEFT", 16, -86)
  softDetail:SetWidth(LEFT - 32)
  softDetail:SetWordWrap(true)
  softDetail:SetSpacing(3)
  importButton = ns.Widgets.button(card, L["Import from softres.it"], "primary", LootTab.openImport)
  importButton:SetPoint("TOPLEFT", 16, -132)
  clearButton = ns.Widgets.button(card, L["Clear"], "quiet", function()
    if confirmClear then
      confirmClear = false
      ns.LootMaster.clearSoftres()
    else
      confirmClear = true
      LootTab.refresh()
    end
  end)
  clearButton:HookScript("OnLeave", function()
    if confirmClear then
      confirmClear = false
      LootTab.refresh()
    end
  end)
  clearButton:SetPoint("LEFT", importButton, "RIGHT", 6, 0)
  buildSteps(card)
  missingTitle = ns.Widgets.heading(card, "")
  missingTitle:SetPoint("TOPLEFT", 16, -186)
  remindButton = ns.Widgets.button(card, L["Remind them"], "ghost", function()
    print(string.format(L["%s: %d reminders sent."], ns.BRAND, ns.LootMaster.remind()))
  end)
  remindButton:SetPoint("TOPRIGHT", -16, -178)
  missingList = ns.Widgets.list(card, ROW_NAME, buildMissingRow, paintMissingRow)
  missingList:SetPoint("TOPLEFT", 8, -216)
  missingList:SetSize(LEFT - 16, 346)
end

-- "Kess Vale, Brasa +2", each name in its class colour.
local function holdersText(holders, limit)
  local names = {}
  for index, holder in ipairs(holders) do
    if index > limit then
      names[#names + 1] = "+" .. (#holders - limit)
      break
    end
    local color = ns.Theme.escape({ ns.Widgets.classColor(holder.class) })
    names[#names + 1] = color
      .. holder.name
      .. "|r"
      .. (holder.count > 1 and " x" .. holder.count or "")
  end
  return table.concat(names, ", ")
end

local KIND_TONE = { SR = "SR", MS = "MS", OS = "OS" }

local function buildDropRow(row)
  row.icon = ns.Widgets.itemIcon(row, 38)
  row.icon:SetPoint("LEFT", 10, 0)
  row.name = ns.Widgets.label(row, 14, c().ink, "strong")
  row.name:SetPoint("TOPLEFT", 60, -10)
  row.name:SetWidth(270)
  row.detail = ns.Widgets.label(row, 12, c().dim)
  row.detail:SetPoint("TOPLEFT", 60, -32)
  row.detail:SetWidth(330)
  row.badge = ns.Widgets.badge(row)
  row.time = ns.Widgets.label(row, 12, c().mute, "medium")
  row.time:SetPoint("RIGHT", -170, 0)
  row.roll = ns.Widgets.button(row, L["Roll"], "ghost", function()
    ns.LootMaster.roll(row.drop.id)
  end)
  row.roll:SetPoint("RIGHT", -10, 0)
  row.give = ns.Widgets.button(row, L["Give"], "quiet", function()
    ns.GiveWindow.open(row.drop.id)
  end)
  ns.Widgets.tip(row.give, L["Choose who gets it, or disenchant it."])
  row.undo = ns.Widgets.button(row, L["Undo"], "quiet", function()
    ns.LootMaster.undo(row.drop.id)
  end)
  row.undo:SetPoint("RIGHT", -10, 0)
  row.winner = ns.Widgets.label(row, 14, c().ink, "strong")
  row.winner:SetPoint("LEFT", 400, 0)
  row.winner:SetWidth(120)
  ns.Widgets.hoverRow(row, { row.icon, row.roll, row.give, row.undo })
end

local function paintDrop(row, drop)
  row.drop = drop
  ns.Items.refresh(drop.item)
  local r, g, b = ns.Items.qualityColor(drop.item.quality)
  row.icon:setItem(drop.item)
  row.name:SetText(drop.item.name)
  row.name:SetTextColor(ns.Theme.lighten(r, g, b, 0.35))
  local given = drop.status == "given"
  local council = PugsmithDB.plan.loot == "council"
  row.time:SetShown(not given)
  row.roll:SetShown(not given and not council)
  row.give:SetShown(not given)
  row.give:setKind(council and "ghost" or "quiet")
  row.give:ClearAllPoints()
  if council then
    row.give:SetPoint("RIGHT", -10, 0)
  else
    row.give:SetPoint("RIGHT", row.roll, "LEFT", -4, 0)
  end
  row.undo:SetShown(given)
  row.winner:SetShown(given)
  row.badge:ClearAllPoints()
  if given then
    row.detail:SetText(drop.boss or L["Added by hand"])
    if drop.kind == "DE" then
      row.winner:SetText(L["Disenchanted"])
      row.winner:SetTextColor(unpack(c().dim))
      row.badge:Hide()
    else
      row.winner:SetText(drop.winner.name)
      row.winner:SetTextColor(ns.Widgets.classColor(drop.winner.class))
      row.badge:SetPoint("LEFT", 530, 0)
      local label = drop.kind == "GIVEN" and L["Given"] or drop.kind
      row.badge:set(label .. (drop.roll and " " .. drop.roll or ""), KIND_TONE[drop.kind])
      row.badge:Show()
    end
    return
  end
  local holders = ns.LootMaster.holders(drop.item.id)
  local hard = PugsmithDB.softres and PugsmithDB.softres.hard[drop.item.id]
  row.badge:SetPoint("LEFT", row.name, "LEFT", row.name:GetStringWidth() + 10, 0)
  row.badge:SetShown(hard ~= nil or #holders > 0)
  if hard then
    row.badge:set("HR", "warn")
    row.detail:SetText(hard ~= "" and hard or L["Hard reserved"])
  elseif #holders > 0 then
    row.badge:set("SR " .. #holders, "SR")
    row.detail:SetText(holdersText(holders, 3))
  else
    local boss = drop.boss or L["Added by hand"]
    row.detail:SetText(
      PugsmithDB.plan.loot == "softres" and boss .. "  ·  " .. L["Nobody reserved it"] or boss
    )
  end
  local left = drop.tradeUntil and drop.tradeUntil - time()
  row.time:SetText(
    left and left > 0 and string.format(L["%s to trade it"], ns.Words.duration(left)) or ""
  )
  row.time:SetTextColor(unpack(left and left < TRADE_WARNING and c().bad or c().mute))
end

local function buildReserveRow(row)
  row.icon = ns.Widgets.itemIcon(row, 34)
  row.icon:SetPoint("LEFT", 10, 0)
  row.name = ns.Widgets.label(row, 14, c().ink, "strong")
  row.name:SetPoint("LEFT", 56, 0)
  row.name:SetWidth(250)
  row.holders = ns.Widgets.label(row, 13, c().mute)
  row.holders:SetPoint("LEFT", 372, 0)
  row.holders:SetWidth(310)
  row.badge = ns.Widgets.badge(row)
  row.badge:SetPoint("LEFT", 318, 0)
  ns.Widgets.hoverRow(row, { row.icon })
end

local function paintReserve(row, entry)
  local item = ns.Items.info(entry.id)
  local r, g, b = ns.Items.qualityColor(item.quality)
  row.icon:setItem(item)
  row.name:SetText(item.name)
  row.name:SetTextColor(ns.Theme.lighten(r, g, b, 0.35))
  if entry.hard then
    row.badge:set("HR", "warn")
  else
    row.badge:set(tostring(#entry.holders), "zone")
  end
  local text = holdersText(entry.holders, 4)
  row.holders:SetText(entry.hard and entry.hard ~= "" and entry.hard or text)
end

local function buildDrops(parent)
  local card = ns.Widgets.card(parent)
  card:SetPoint("TOPLEFT", 24 + LEFT + 16, 0)
  card:SetSize(RIGHT, 572)
  viewTabs = ns.Widgets.tabs(card, {
    { value = "drops", label = L["To hand out"] },
    { value = "given", label = L["Given"] },
    { value = "reserves", label = L["Reserves"] },
  }, function(value)
    view, confirmEnd = value, false
    list.toTop()
    reserveList.toTop()
    LootTab.refresh()
  end)
  viewTabs:SetPoint("TOPLEFT", 12, -12)
  sessionButton = ns.Widgets.button(card, "", "ghost", function()
    if not ns.LootMaster.running() then
      ns.LootMaster.startSession()
    elseif not confirmEnd then
      confirmEnd = true
      LootTab.refresh()
      return
    else
      ns.LootMaster.endSession()
    end
    confirmEnd = false
    LootTab.refresh()
  end)
  sessionButton:HookScript("OnLeave", function()
    if confirmEnd then
      confirmEnd = false
      LootTab.refresh()
    end
  end)
  sessionButton:SetPoint("TOPRIGHT", -12, -13)
  exportButton = ns.Widgets.button(card, L["Export"], "quiet", function()
    ns.Dialog.open({
      title = L["Export"],
      help = L["Every item given tonight. Ctrl+C to copy."],
      text = ns.Loot.export(ns.LootMaster.session()),
    })
  end)
  exportButton:SetPoint("RIGHT", sessionButton, "LEFT", -4, 0)
  list = ns.Widgets.list(card, ROW, buildDropRow, paintDrop)
  list:SetPoint("TOPLEFT", 6, -58)
  list:SetSize(RIGHT - 12, 506)
  reserveList = ns.Widgets.list(card, ROW_RESERVE, buildReserveRow, paintReserve)
  reserveList:SetPoint("TOPLEFT", 6, -58)
  reserveList:SetSize(RIGHT - 12, 506)
  empty = ns.Widgets.empty(card, "Loot", 420)
  empty:SetPoint("CENTER", 0, -20)
end

function LootTab.build(parent)
  buildSoftres(parent)
  buildDrops(parent)
end

local OTHER_SYSTEM = {
  msos = { "MS > OS", "/roll for main spec, /roll 99 for off spec." },
  council = { "Loot council", "You decide who gets each drop: press Give." },
  free = { "Free roll", "Everybody rolls once and the highest wins." },
}

local function refreshSoftres()
  local other = OTHER_SYSTEM[PugsmithDB.plan.loot]
  cardTitle:SetText(other and L["Loot rules"] or L["Soft reserves"])
  if other then
    softTitle:SetText(L[other[1]])
    softDetail:SetText(L[other[2]] .. "\n" .. L["Change it in the Raid tab."])
    for _, piece in ipairs({ importButton, clearButton, remindButton }) do
      piece:Hide()
    end
    steps:Hide()
    local rows = ns.Loot.received(ns.LootMaster.session())
    for _, entry in ipairs(rows) do
      entry.note = ns.Words.items(entry.count)
    end
    missingTitle:SetText(L["Received tonight"])
    missingTitle:SetShown(#rows > 0)
    missingList:SetShown(#rows > 0)
    missingList:setItems(rows)
    return
  end
  importButton:Show()
  local softres = PugsmithDB.softres
  local current = ns.LootMaster.view()
  importButton:setText(softres and L["Import again"] or L["Import from softres.it"])
  importButton:setKind(softres and "ghost" or "primary")
  clearButton:SetShown(softres ~= nil)
  clearButton:setText(confirmClear and L["Clear the list?"] or L["Clear"])
  remindButton:SetShown(current ~= nil and #current.missing > 0)
  missingTitle:SetShown(softres ~= nil)
  missingList:SetShown(softres ~= nil)
  steps:SetShown(softres == nil)
  if not softres then
    softTitle:SetText(L["No list yet"])
    softDetail:SetText(
      L["Import the list and every drop shows who reserved it, and only they can roll."]
    )
    return
  end
  local roster, matched = ns.Group.roster(), 0
  for _ in pairs(current.byKey) do
    matched = matched + 1
  end
  local total = ns.Recruiter.counts().total
  softTitle:SetText(string.format(L["%d of %d"], matched, total))
  softDetail:SetText(L["raiders have reserved. Names on the list are matched with the raid."])
  local rows = {}
  for _, player in ipairs(current.unmatched) do
    rows[#rows + 1] =
      { name = player.name, class = player.class, player = player, note = L["not in the raid"] }
  end
  for _, key in ipairs(current.missing) do
    local member = roster[key]
    if member then
      rows[#rows + 1] = { name = member.name, class = member.class, note = L["no reserve"] }
    end
  end
  missingTitle:SetText(#rows > 0 and L["To sort out"] or L["Everybody has reserved"])
  missingList:setItems(rows)
end

-- title, help
local EMPTY = {
  drops = {
    "Nothing to hand out",
    "Open a boss's loot, or Alt+click an item in your bags to add it.",
  },
  given = { "Nothing given yet", "Every item you give appears here, and can be undone." },
  reserves = { "No list yet", "Import the soft reserve list to see who wants what." },
  closed = {
    "Ready for the first boss",
    "Start the session when the raid begins: epic drops are added as you open each boss.",
  },
}

local function refreshDrops()
  local running = ns.LootMaster.running()
  local softres = PugsmithDB.plan.loot == "softres"
  if view == "reserves" and not softres then
    view = "drops"
  end
  viewTabs:setAvailable("reserves", softres)
  viewTabs:setValue(view)
  sessionButton:setText(
    not running and L["Start session"] or confirmEnd and L["End and forget?"] or L["End session"]
  )
  -- First the list, then the session: one white button at a time.
  local ready = not softres or PugsmithDB.softres ~= nil
  sessionButton:setKind(not running and ready and "primary" or "ghost")
  exportButton:SetShown(running)
  local items
  if view == "reserves" then
    items = PugsmithDB.softres and ns.SoftRes.items(PugsmithDB.softres, ns.LootMaster.view()) or {}
    reserveList:setItems(items)
  else
    local status = view == "drops" and "pending" or "given"
    items = running and ns.Loot.list(ns.LootMaster.session(), status) or {}
    list:setItems(items)
  end
  list:SetShown(view ~= "reserves")
  reserveList:SetShown(view == "reserves")
  empty:SetShown(#items == 0)
  local text = EMPTY[not running and view ~= "reserves" and "closed" or view]
  empty:set(L[text[1]], L[text[2]])
  for _, each in ipairs({ { "drops", "To hand out", "pending" }, { "given", "Given", "given" } }) do
    local count = running and #ns.Loot.list(ns.LootMaster.session(), each[3]) or 0
    viewTabs:setLabel(each[1], count > 0 and L[each[2]] .. "  " .. count or L[each[2]])
  end
end

function LootTab.refresh()
  refreshSoftres()
  refreshDrops()
end

---@param value string "drops", "given" or "reserves"
function LootTab.setView(value)
  view = value
end

ns.MainWindow.registerTab("loot", LootTab)

return LootTab
