-- The Raid tab: on the left the plan (raid, size, roles, rules), on the right the eight groups.
local _, ns = ...

local RaidTab = {}
ns.RaidTab = RaidTab

local L = ns.L
local SETUP = 344
local GRID_X = SETUP + 40
local CELL_W, CELL_H, GAP = 168, 31, 3
local CLASSES =
  { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }

local cards, sizes, steppers, toggles, inputs = {}, {}, {}, {}, {}
local groups, classChips, reachCounts = {}, {}, {}
local reachTabs
local hint, rules
local arrange, lootTabs, softres, lootHelp, rest
local picked

local function c()
  return ns.Theme.colors
end

local function plan()
  return PugsmithDB.plan
end

local function buildCards(parent)
  for index, raid in ipairs(ns.Raids.LIST) do
    local card = CreateFrame("Button", nil, parent)
    card:SetSize(100, 64)
    card:SetPoint("TOPLEFT", 16 + (index - 1) * 104, -38)
    local art = card:CreateTexture(nil, "BACKGROUND", nil, -6)
    art:SetAllPoints()
    art:SetTexture(ns.Theme.media .. "Art\\" .. ns.Theme.art("Card", raid.id))
    card.art = art
    card.edge = ns.Widgets.round(card, 6, c().line, "edge", "ARTWORK")
    card.label = ns.Widgets.label(card, 11, c().ink, "strong")
    card.label:SetPoint("BOTTOMLEFT", 8, 7)
    card.label:SetText(raid.short)
    -- Under the mouse the others light up halfway.
    card:SetScript("OnEnter", function()
      if raid.id ~= plan().raid then
        art:SetAlpha(0.8)
        card.edge:setColor(c().controlHover)
      end
    end)
    card:SetScript("OnLeave", function()
      RaidTab.paintCard(raid.id)
    end)
    card:SetScript("OnClick", function()
      ns.Recruiter.setPlan("raid", raid.id)
    end)
    cards[raid.id] = card
  end
end

---@param id string
function RaidTab.paintCard(id)
  local on = id == plan().raid
  cards[id].edge:setColor(on and c().zone or c().control)
  cards[id].art:SetAlpha(on and 1 or 0.45)
end

local function heading(parent, text, y)
  local label = ns.Widgets.heading(parent, text)
  label:SetPoint("TOPLEFT", 16, y)
  return label
end

local function buildSizes(parent)
  local x = 16
  for _, size in ipairs(ns.Comp.SIZES) do
    local chip = ns.Widgets.chip(parent, tostring(size), function()
      ns.Recruiter.setPlan("size", size)
    end)
    chip:SetWidth(46)
    chip:SetPoint("TOPLEFT", x, -136)
    x = x + 52.4
    sizes[size] = chip
  end
end

local function addStepper(parent, field, label, x, options)
  local text = heading(parent, label, -176)
  text:ClearAllPoints()
  text:SetPoint("TOPLEFT", x, -176)
  options.get = function()
    return plan()[field]
  end
  options.set = function(value)
    ns.Recruiter.setPlan(field, value)
  end
  options.width = 98
  local stepper = ns.Widgets.stepper(parent, options)
  stepper:SetPoint("TOPLEFT", x, -194)
  steppers[#steppers + 1] = stepper
end

local function addToggle(parent, field, label, x, y)
  local toggle = ns.Widgets.toggle(parent, L[label], function()
    ns.Recruiter.setPlan(field, not plan()[field])
  end)
  toggle:SetPoint("TOPLEFT", x, y)
  toggles[field] = toggle
end

local function addInput(parent, field, label, placeholder, x, y, width)
  local text = ns.Widgets.heading(parent, label)
  text:SetPoint("TOPLEFT", x, y)
  local input = ns.Widgets.input(parent, width, {
    placeholder = placeholder,
    max = 160,
    onChange = function(value)
      ns.Recruiter.setPlan(field, value)
    end,
  })
  input:SetPoint("TOPLEFT", x, y - 18)
  inputs[field] = input
end

local function scoreText(value)
  return value == 0 and L["Any"] or value .. "+"
end

local SYSTEMS = {
  { value = "softres", label = "Softres" },
  { value = "msos", label = "MS > OS" },
  { value = "council", label = "Council" },
  { value = "free", label = "Free roll" },
}

local SYSTEM_HELP = {
  msos = "/roll for main spec, /roll 99 for off spec.",
  council = "You decide who gets each drop, with Give in the Loot tab.",
  free = "Everybody rolls once and the highest wins.",
}

-- Room the options of each system take before the rest of the plan.
local SYSTEM_HEIGHT = { softres = 122, msos = 60, council = 44, free = 44 }

local function buildSoftres(card)
  local frame = CreateFrame("Frame", nil, card)
  frame:SetPoint("TOPLEFT", 0, -300)
  frame:SetSize(SETUP - 4, SYSTEM_HEIGHT.softres)
  addInput(frame, "srLink", L["Soft reserve link"], "https://softres.it/raid/…", 16, 0, 214)
  local text = ns.Widgets.heading(frame, L["Reserves"])
  text:SetPoint("TOPLEFT", 238, 0)
  local reserves = ns.Widgets.stepper(frame, {
    min = 1,
    max = 6,
    step = 1,
    width = 86,
    get = function()
      return plan().reserves
    end,
    set = function(value)
      ns.Recruiter.setPlan("reserves", value)
    end,
  })
  reserves:SetPoint("TOPLEFT", 238, -19)
  steppers[#steppers + 1] = reserves
  addToggle(frame, "srRepeat", "Post the link in raid chat", 16, -58)
  ns.Widgets.tip(toggles.srRepeat, function()
    return string.format(
      L["Every %d minutes, until you start the loot session. Change it in Settings."],
      PugsmithDB.settings.linkMinutes
    )
  end)
  return frame
end

local function buildSetup(parent)
  local card = ns.Widgets.card(parent)
  card:SetPoint("TOPLEFT", 24, 0)
  card:SetSize(SETUP - 4, 572)
  heading(card, L["Raid"], -16)
  buildCards(card)
  heading(card, L["Size"], -116)
  buildSizes(card)
  addStepper(card, "tanks", L["Tanks"], 16, { min = 0, max = 10, step = 1 })
  addStepper(card, "healers", L["Healers"], 121, { min = 0, max = 15, step = 1 })
  addStepper(
    card,
    "minScore",
    L["Minimum GS"],
    226,
    { min = 0, max = 2000, step = 25, format = scoreText }
  )

  heading(card, L["Loot"], -236)
  local options = {}
  for index, system in ipairs(SYSTEMS) do
    options[index] = { value = system.value, label = L[system.label] }
  end
  lootTabs = ns.Widgets.tabs(card, options, function(value)
    ns.Recruiter.setPlan("loot", value)
  end, { size = 12, width = 308 })
  lootTabs:SetPoint("TOPLEFT", 16, -254)
  softres = buildSoftres(card)
  lootHelp = ns.Widgets.label(card, 12, c().mute)
  lootHelp:SetPoint("TOPLEFT", 16, -300)
  lootHelp:SetWidth(308)
  lootHelp:SetWordWrap(true)
  addToggle(card, "plusOne", "+1 per MS item", 16, 0)

  -- What follows moves up when the chosen system has fewer options.
  rest = CreateFrame("Frame", nil, card)
  rest:SetSize(SETUP - 4, 140)
  addInput(
    rest,
    "hardReserve",
    L["Hard reserved"],
    L["Nothing. Names of the items, if any"],
    16,
    0,
    308
  )
  addInput(rest, "startTime", L["Start"], L["When we are full"], 16, -58, 150)
  addToggle(rest, "askAchievement", "Ask for the achievement", 16, -118)
end

local function paintLoot()
  local system = plan().loot
  local top = -300
  lootTabs:setValue(system)
  softres:SetShown(system == "softres")
  lootHelp:SetShown(system ~= "softres")
  lootHelp:SetText(L[SYSTEM_HELP[system] or ""])
  local counts = system == "softres" or system == "msos"
  toggles.plusOne:SetShown(counts)
  toggles.plusOne:ClearAllPoints()
  toggles.plusOne:SetPoint("TOPLEFT", 16, top - (system == "softres" and 84 or 25))
  rest:ClearAllPoints()
  rest:SetPoint("TOPLEFT", 0, top - SYSTEM_HEIGHT[system])
end

-- Swaps two raiders, or moves one to a free place: click one, then the other.
local function pick(cell)
  if not cell.member then
    if picked and cell.group ~= picked.group and ns.Recruiter.canArrange() then
      if ns.Simulator.active then
        ns.Simulator.move(picked.key, cell.group)
      else
        ns.Group.apply({ index = picked.index, group = cell.group })
      end
    end
    picked = nil
  elseif not picked then
    picked = cell.member
  else
    if picked.group ~= cell.member.group and ns.Recruiter.canArrange() then
      if ns.Simulator.active then
        ns.Simulator.swap(picked.key, cell.member.key)
      else
        ns.Group.apply({ index = picked.index, with = cell.member.index })
      end
    end
    picked = nil
  end
  RaidTab.refresh()
end

local NEXT_KIND =
  { TANK = "HEALER", HEALER = "MELEE", MELEE = "RANGED", RANGED = "TANK", DAMAGER = "MELEE" }

local function buildCell(parent, group, slot)
  local cell = CreateFrame("Button", nil, parent)
  cell:SetSize(CELL_W, CELL_H)
  cell:SetPoint("TOPLEFT", 0, -22 - (slot - 1) * (CELL_H + GAP))
  cell.group = group
  cell.fill = ns.Widgets.round(cell, 6, c().surface, "fill", "BACKGROUND", -5)
  cell.edge = ns.Widgets.round(cell, 6, c().line, "edge", "BACKGROUND", -4)
  cell.icon = ns.Widgets.classIcon(cell, 21)
  cell.icon:SetPoint("LEFT", 5, 0)
  cell.name = ns.Widgets.label(cell, 13, c().ink, "medium")
  cell.name:SetPoint("LEFT", 32, 0)
  cell.name:SetPoint("RIGHT", -28, 0)
  local role = CreateFrame("Button", nil, cell)
  role:SetSize(24, CELL_H)
  role:SetPoint("RIGHT", -2, 0)
  role.icon = ns.Widgets.roleIcon(role, 15)
  role.icon:SetPoint("CENTER")
  role:SetScript("OnClick", function()
    if cell.member then
      PugsmithDB.roles[cell.member.key] = NEXT_KIND[ns.Comp.kind(cell.member)]
      ns.Events.send("ROSTER")
    end
  end)
  ns.Widgets.tip(role, function()
    local kind = cell.member and ns.Words.role(ns.Comp.kind(cell.member))
    return kind and kind .. "\n" .. L["Click: change the role"]
  end)
  cell.role = role
  cell:SetScript("OnClick", function()
    pick(cell)
  end)
  cell:SetScript("OnEnter", function()
    -- The accent is for the one picked, and for where they can go.
    if picked then
      cell.edge:setColor(c().zone)
    elseif cell.member then
      cell.edge:setColor({ 1, 1, 1, 0.45 })
    end
  end)
  cell:SetScript("OnLeave", function()
    cell.edge:setColor(cell.edgeColor)
  end)
  -- The name in full, and what is known of them.
  ns.Widgets.tip(cell, function()
    local member = cell.member
    if not member then
      return nil
    end
    local applicant = ns.Recruiter.get(member.key)
    local parts = { ns.Words.class(member.class) }
    parts[#parts + 1] = member.spec
    parts[#parts + 1] = applicant and applicant.score and "GS " .. applicant.score or nil
    parts[#parts + 1] = member.online == false and L["Offline"] or nil
    local text = member.name .. "\n" .. table.concat(parts, "  ·  ")
    local record = ns.Players.get(member.key)
    if record then
      local mark = ns.Words.mark(record)
      text = text .. "\n" .. ns.Words.memory(record) .. (mark and "  ·  " .. mark or "")
    end
    return text
  end)
  return cell
end

local function buildGroups(parent)
  local title = ns.Widgets.label(parent, 15, c().ink, "display")
  title:SetPoint("TOPLEFT", GRID_X, -4)
  title:SetText(L["Groups"])
  hint = ns.Widgets.label(parent, 12, c().mute)
  hint:SetPoint("LEFT", title, "RIGHT", 10, -1)
  arrange = ns.Widgets.button(parent, L["Arrange groups"], "ghost", function()
    ns.Recruiter.arrange()
  end)
  arrange:SetPoint("TOPRIGHT", -24, 4)
  rules = ns.Widgets.button(parent, L["Tell the raid the rules"], "quiet", function()
    ns.Chat.group(ns.Recruiter.message("rules"))
  end)
  rules:SetPoint("RIGHT", arrange, "LEFT", -4, 0)
  ns.Widgets.tip(rules, function()
    return ns.Recruiter.message("rules")
  end)
  ns.Widgets.tip(arrange, L["A healer in every group, tanks and melee first, ranged last."])
  for group = 1, 8 do
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetSize(CELL_W, 22 + 5 * (CELL_H + GAP))
    local column, row = (group - 1) % 4, math.floor((group - 1) / 4)
    frame:SetPoint("TOPLEFT", GRID_X + column * (CELL_W + 13), -40 - row * 212)
    frame.title = ns.Widgets.heading(frame, string.format(L["Group %d"], group))
    frame.title:SetPoint("TOPLEFT", 2, 0)
    frame.cells = {}
    for slot = 1, 5 do
      frame.cells[slot] = buildCell(frame, group, slot)
    end
    groups[group] = frame
  end
end

local function buildClasses(parent)
  local card = ns.Widgets.card(parent)
  card:SetPoint("BOTTOMLEFT", GRID_X, 24)
  card:SetSize(711, 100)
  local label = ns.Widgets.heading(card, L["Classes"])
  label:SetPoint("TOPLEFT", 16, -18)
  local x = 110
  for _, kind in ipairs({ "MELEE", "RANGED" }) do
    local icon = ns.Widgets.roleIcon(card, 14)
    icon:setRole(kind)
    icon:SetPoint("TOPLEFT", x, -17)
    local count = ns.Widgets.label(card, 12, c().ink, "medium")
    count:SetPoint("LEFT", icon, "RIGHT", 6, 0)
    reachCounts[kind] = count
    x = x + 100
  end
  reachTabs = ns.Widgets.tabs(card, {
    { value = "ANY", label = L["Both"] },
    { value = "MELEE", label = L["Melee"] },
    { value = "RANGED", label = L["Ranged"] },
  }, function(value)
    ns.Recruiter.setPlan("reach", value)
  end, { size = 12, height = 26, pad = 18 })
  reachTabs:SetPoint("TOPRIGHT", -10, -10)
  ns.Widgets.tip(reachTabs, L["The ad asks for them, and the autopilot takes nobody else as DPS."])
  local wanted = ns.Widgets.heading(card, L["DPS wanted"])
  wanted:SetPoint("RIGHT", reachTabs, "LEFT", -10, 0)
  for index, class in ipairs(CLASSES) do
    local chip = CreateFrame("Frame", nil, card)
    chip:SetSize(70, 40)
    chip:SetPoint("TOPLEFT", 16 + (index - 1) * 76, -49)
    chip.icon = ns.Widgets.classIcon(chip, 34)
    chip.icon:SetPoint("LEFT")
    chip.icon:setClass(class)
    chip.count = ns.Widgets.label(chip, 18, c().ink, "display")
    chip.count:SetPoint("LEFT", chip.icon, "RIGHT", 8, 0)
    ns.Widgets.tip(chip, ns.Words.class(class))
    classChips[class] = chip
  end
end

function RaidTab.build(parent)
  buildSetup(parent)
  buildGroups(parent)
  buildClasses(parent)
end

local function paintCell(cell, member, wanted)
  cell.member = member
  cell.icon:SetShown(member ~= nil)
  cell.role:SetShown(member ~= nil or wanted ~= nil)
  local isPicked = member and picked and picked.key == member.key
  if member then
    local r, g, b = ns.Widgets.classColor(member.class)
    cell.fill:setColor({ r, g, b, isPicked and 0.34 or 0.13 })
    cell.edgeColor = isPicked and c().zone or { r, g, b, 0.22 }
    cell.icon:setClass(member.class)
    cell.name:SetText(member.name)
    cell.name:SetTextColor(r, g, b)
    local kind = ns.Comp.kind(member)
    -- Grey: damage, but nobody has said whether melee or ranged.
    cell.role.icon:setRole(kind, kind == "DAMAGER" and c().mute or nil)
    cell:SetAlpha(member.online == false and 0.62 or 1)
  else
    cell.fill:setColor({ 1, 1, 1, 0.018 })
    cell.edgeColor = { 1, 1, 1, 0.05 }
    cell.name:SetText("")
    cell:SetAlpha(1)
    if wanted then
      cell.role.icon:setRole(wanted, { 1, 1, 1, 0.2 })
    end
  end
  cell.edge:setColor(cell.edgeColor)
end

local function paintGroups()
  local members = ns.Group.members()
  local byGroup = {}
  for _, member in ipairs(members) do
    byGroup[member.group] = byGroup[member.group] or {}
    table.insert(byGroup[member.group], member)
  end
  -- The free places show what is still missing.
  local needs = ns.Recruiter.needs()
  local wanted = {}
  for _, role in ipairs(ns.Comp.ROLES) do
    for _ = 1, needs[role] do
      wanted[#wanted + 1] = role == "DAMAGER" and needs.reach or role
    end
  end
  local shown = math.ceil(plan().size / 5)
  local free = 0
  for group, frame in ipairs(groups) do
    local list = byGroup[group] or {}
    frame:SetShown(group <= shown or #list > 0)
    for slot, cell in ipairs(frame.cells) do
      local member = list[slot]
      if not member and group <= shown then
        free = free + 1
      end
      paintCell(cell, member, not member and group <= shown and wanted[free] or nil)
    end
  end
end

function RaidTab.refresh()
  local current = plan()
  for id in pairs(cards) do
    RaidTab.paintCard(id)
  end
  for size, chip in pairs(sizes) do
    chip:setOn(size == current.size)
  end
  for _, stepper in ipairs(steppers) do
    stepper:refresh()
  end
  for field, toggle in pairs(toggles) do
    toggle:setOn(current[field])
  end
  for field, input in pairs(inputs) do
    input:setText(current[field])
  end
  paintLoot()
  paintGroups()
  arrange:setEnabled(ns.Recruiter.canArrange())
  local counts = ns.Recruiter.counts()
  local alone = counts.total < 2
  hint:SetText(
    picked and string.format(L["Now click where %s goes"], picked.name)
      or alone and L["Whoever joins appears here"]
      or L["Click two raiders to swap them"]
  )
  hint:SetTextColor(unpack(picked and c().zoneBright or c().mute))
  rules:SetShown(not alone)
  reachTabs:setValue(current.reach)
  for kind, label in pairs(reachCounts) do
    label:SetText(counts[kind] .. " " .. ns.Words.roles(kind))
  end
  for class, chip in pairs(classChips) do
    local count = counts.classes[class] or 0
    chip.count:SetText(count)
    chip.icon:SetAlpha(count == 0 and 0.35 or 1)
    chip.count:SetTextColor(unpack(count == 0 and c().dim or c().ink))
  end
end

ns.MainWindow.registerTab("raid", RaidTab)

return RaidTab
