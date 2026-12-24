-- The roll: the item, the time left, the rolls in order and who gets it.
local _, ns = ...

local RollWindow = {}
ns.RollWindow = RollWindow

local WIDTH, HEIGHT = 440, 430
local ROW = 40

local L = ns.L
local window, icon, name, detail, bar, seconds, rolls, empty
local give, stop, open
local ranked = {}
local plusOnes

local function c()
  return ns.Theme.colors
end

local function buildRow(row)
  row.place = ns.Widgets.label(row, 12, c().dim, "medium")
  row.place:SetPoint("LEFT", 10, 0)
  row.icon = ns.Widgets.classIcon(row, 24)
  row.icon:SetPoint("LEFT", 30, 0)
  row.name = ns.Widgets.label(row, 14, c().ink, "strong")
  row.name:SetPoint("LEFT", 64, 0)
  row.name:SetWidth(128)
  row.plus = ns.Widgets.label(row, 12, c().warn, "medium")
  row.plus:SetPoint("RIGHT", row, "LEFT", 218, 0)
  row.badge = ns.Widgets.badge(row)
  row.badge:SetPoint("LEFT", 224, 0)
  row.value = ns.Widgets.label(row, 18, c().ink, "display")
  row.value:SetPoint("LEFT", 278, 0)
  row.give = ns.Widgets.button(row, L["Give"], "ghost", function()
    local round = ns.LootMaster.round()
    ns.LootMaster.award(round.drop.id, row.roll.key, row.roll.kind, row.roll.value)
  end)
  row.give:SetPoint("RIGHT", -6, 0)
  ns.Widgets.hoverRow(row, { row.give })
end

local function paintRow(row, roll, index)
  row.roll = roll
  local member = ns.Group.roster()[roll.key]
  local class = member and member.class
  row.place:SetText(index)
  row.icon:setClass(class)
  row.name:SetText(roll.name)
  row.name:SetTextColor(ns.Widgets.classColor(class))
  -- Why a higher roll can be below a lower one.
  local plus = plusOnes and roll.kind == "MS" and plusOnes[roll.key]
  row.plus:SetText(plus and "+" .. plus or "")
  row.badge:set(roll.kind, roll.kind)
  row.badge:SetShown(roll.kind ~= "ROLL")
  row.value:SetText(roll.value)
  row.value:SetTextColor(unpack(index == 1 and c().zoneBright or c().ink))
end

local function build()
  local header
  window, header = ns.Widgets.window(
    "PugsmithRollWindow",
    WIDTH,
    HEIGHT,
    L["Roll"],
    "roll",
    { "RIGHT", "RIGHT", -120, 40 },
    { kind = "Roll", height = 150 }
  )
  header.badge:Hide()
  icon = ns.Widgets.itemIcon(window, 48)
  icon:SetPoint("TOPLEFT", 18, -56)
  name = ns.Widgets.label(window, 17, c().ink, "display")
  name:SetPoint("TOPLEFT", 80, -60)
  name:SetWidth(WIDTH - 100)
  detail = ns.Widgets.label(window, 13, c().mute)
  detail:SetPoint("TOPLEFT", 80, -84)
  detail:SetWidth(WIDTH - 100)
  bar = ns.Widgets.bar(window, WIDTH - 80, 5)
  bar:SetPoint("TOPLEFT", 18, -126)
  seconds = ns.Widgets.label(window, 13, c().ink, "strong")
  seconds:SetPoint("LEFT", bar, "RIGHT", 12, 0)
  rolls = ns.Widgets.list(window, ROW, buildRow, paintRow)
  rolls:SetPoint("TOPLEFT", 10, -146)
  rolls:SetSize(WIDTH - 20, 218)
  empty = ns.Widgets.label(window, 13, c().mute)
  empty:SetPoint("TOPLEFT", 18, -160)
  empty:SetText(L["Waiting for the first /roll…"])
  give = ns.Widgets.button(window, "", "primary", function()
    local best = ranked[1]
    ns.LootMaster.award(ns.LootMaster.round().drop.id, best.key, best.kind, best.value)
  end)
  give:SetPoint("BOTTOMRIGHT", -18, 18)
  stop = ns.Widgets.button(window, L["Stop"], "ghost", ns.LootMaster.closeRoll)
  stop:SetPoint("BOTTOMRIGHT", -18, 18)
  open = ns.Widgets.button(window, L["Open to everybody"], "quiet", function()
    ns.LootMaster.roll(ns.LootMaster.round().drop.id, true)
  end)
  open:SetPoint("BOTTOMLEFT", 18, 18)
  window.onHide = function()
    -- Closing the window after the roll is over drops it; an open one goes on.
    local round = ns.LootMaster.round()
    if round and not round.open then
      ns.LootMaster.cancelRoll()
    end
  end
  window:SetScript("OnUpdate", function()
    RollWindow.paintTime()
  end)
end

function RollWindow.paintTime()
  local round = ns.LootMaster.round()
  if not round then
    return
  end
  local left = round.open and math.max(0, round.endsAt - GetTime()) or 0
  bar:setValue(left / round.seconds, left < 5 and c().warn or c().zone, true)
  seconds:SetText(round.open and math.ceil(left) or "")
end

local function paint()
  local round = ns.LootMaster.round()
  local item = round.drop.item
  local r, g, b = ns.Items.qualityColor(item.quality)
  icon:setItem(item)
  name:SetText(item.name)
  name:SetTextColor(ns.Theme.lighten(r, g, b, 0.35))
  local tie
  ranked, tie = ns.LootMaster.ranking()
  plusOnes = ns.LootMaster.plus()
  if round.holders then
    local count = 0
    for _ in pairs(round.holders) do
      count = count + 1
    end
    detail:SetText(string.format(L["Reserved: %d players may roll"], count))
  elseif round.free then
    detail:SetText(L["Everybody rolls once and the highest wins."])
  else
    detail:SetText(L["/roll main spec · /roll 99 off spec"])
  end
  rolls:setItems(ranked)
  empty:SetShown(#ranked == 0)
  empty:SetText(round.open and L["Waiting for the first /roll…"] or L["Nobody rolled."])
  stop:SetShown(round.open)
  give:SetShown(not round.open and #ranked > 0)
  if ranked[1] then
    give:setText(
      tie and L["Tie: choose above"] or string.format(L["Give it to %s"], ranked[1].name)
    )
    give:setEnabled(not tie)
  end
  open:SetShown(round.holders ~= nil)
  RollWindow.paintTime()
end

ns.Events.subscribe("ROUND", function()
  if ns.LootMaster.round() then
    if not window then
      build()
    end
    window:Show()
    paint()
  elseif window then
    window:Hide()
  end
end)

return RollWindow
