-- Test mode: a made-up raid that whispers, joins, reserves and rolls through the real windows. The
-- player's own plan and session are put aside and come back at the end. Nothing leaves the client.
local _, ns = ...

local Simulator = { active = false }
ns.Simulator = Simulator

-- Invented names. group, name, class, role, spec
local RAID = {
  { 1, "Murallon", "WARRIOR", "TANK", "Protection" },
  { 1, "Yunque Roto", "PALADIN", "TANK", "Protection" },
  { 1, "Brutalio", "WARRIOR", "DAMAGER", "Fury" },
  { 1, "Navajita", "ROGUE", "DAMAGER", "Combat" },
  { 1, "Lucerna Alba", "PALADIN", "HEALER", "Holy" },
  { 2, "Zarpa", "DRUID", "TANK", "Feral" },
  { 2, "Garrote", "WARRIOR", "DAMAGER", "Arms" },
  { 2, "Pirueta", "ROGUE", "DAMAGER", "Combat" },
  { 2, "Trueno Sordo", "SHAMAN", "DAMAGER", "Enhancement" },
  { 2, "Marea", "SHAMAN", "HEALER", "Restoration" },
  { 3, "Saeta", "HUNTER", "DAMAGER", "Marksmanship" },
  { 3, "Rastrera", "HUNTER", "DAMAGER", "Beast Mastery" },
  { 3, "Ventisca", "MAGE", "DAMAGER", "Frost" },
  { 3, "Escarcha", "MAGE", "DAMAGER", "Frost" },
  { 3, "Plegaria", "PRIEST", "HEALER", "Holy" },
  { 4, "Brasa", "MAGE", "DAMAGER", "Fire" },
  { 4, "Maldito", "WARLOCK", "DAMAGER", "Affliction" },
  { 4, "Sombraluz", "WARLOCK", "DAMAGER", "Destruction" },
  { 4, "Candela Fria", "PRIEST", "HEALER", "Discipline" },
  { 4, "Hojarasca", "DRUID", "HEALER", "Restoration" },
  { 5, "Penumbra", "PRIEST", "DAMAGER", "Shadow" },
  { 5, "Colmillo", "HUNTER", "DAMAGER", "Survival" },
  { 5, "Rescoldo", "WARLOCK", "DAMAGER", "Destruction" },
  { 5, "Rocio", "DRUID", "HEALER", "Restoration" },
}

-- name, class, whispers in order
local WHISPERS = {
  { "Tormenta Gris", "SHAMAN", { "resto sham 812 gs inv pls" } },
  { "Kess", "MAGE", { "mage dps for ony?", "805" } },
  { "Baluarte", "WARRIOR", { "hi need tank? prot warr gs 840" } },
  { "Umbra Vex", "ROGUE", { "rogue 640gs" } },
  { "Alborada", "PRIEST", { "hola, hay hueco? soy holy priest 790 gs" } },
  { "Dobladillo", "PALADIN", { "sr?" } },
  { "Farol", "DRUID", { "inv" } },
}

-- name, class, zone, comment, tank, healer, damage, playstyle, level
local FINDER = {
  { "Vigía Norte", "WARRIOR", "Stormwind City", "", true, false, true },
  {
    "Destello",
    "PALADIN",
    "Stormwind City",
    "825gs + consumes + full prebis + know strat + have achievement",
    false,
    true,
    false,
    "FunSerious",
  },
  { "Freija Mor", "MAGE", "Mount Hyjal", "Please no HR", false, false, true, "FunRelaxed" },
  { "Corteza", "DRUID", "Ashenvale", "", true, true, false },
  { "Yeshol", "ROGUE", "Dustwallow Marsh", "Cleared last week, GS 830", false, false, true },
  { "Melodia", "SHAMAN", "Stormwind City", "resto / ele", false, true, true },
  { "Kerkos", "WARRIOR", "Mount Hyjal", "", false, false, true },
  { "Mirlo", "HUNTER", "Stormwind City", "tranq shot ready", false, false, true },
  { "Ondina", "PRIEST", "Ironforge", "", false, true, false, "FunSerious", 19 },
  { "Bravo Mar", "HUNTER", "Onyxia's Lair", "got consumes", false, false, true },
  { "Zumaque", "DRUID", "Onyxia's Lair", "", false, false, true },
  { "Grillete", "WARLOCK", "Stormwind City", "", false, false, true },
}

-- Players of other evenings: name, class, kind, raids together, days ago, mark
local MET = {
  { "Destello", "PALADIN", "HEALER", 4, 7, "good" },
  { "Yeshol", "ROGUE", "MELEE", 1, 21, "missed" },
  { "Mirlo", "HUNTER", "RANGED", 2, 14 },
  { "Baluarte", "WARRIOR", "TANK", 3, 7, "good" },
  { "Umbra Vex", "ROGUE", "MELEE", 0, 28, "missed" },
  { "Murallon", "WARRIOR", "TANK", 5, 7, "good" },
  { "Vela Clara", "PRIEST", "HEALER", 2, 35 },
}

-- id, name, icon, who reserved it
local ITEMS = {
  { 18813, "Ring of Binding", "inv_jewelry_ring_13", { "Murallon", "Zarpa" } },
  { 17075, "Vis'kag the Bloodletter", "inv_sword_18", { "Brutalio", "Navajita", "Pirueta" } },
  { 17078, "Sapphiron Drape", "inv_misc_cape_16", { "Ventisca", "Brasa", "Maldito", "Penumbra" } },
  { 17068, "Deathbringer", "inv_axe_09", { "Garrote", "Trueno" } },
  { 18205, "Eskhandar's Collar", "inv_belt_12", { "Saeta", "Rastrera", "Colmilo" } },
  { 278548, "Sash of the Broodmother", "inv_belt_30", { "Lucerna", "Plegaria", "Hojarasca" } },
  { 228165, "Dragonslayer's Javelin", "inv_spear_07", { "Escarcha", "Marisma" } },
  { 228166, "Key to the Kingdom", "inv_misc_key_15", {} },
}
local HARD_ITEM = 228166
local BOSS = "Onyxia"

local members = {}
local said = {}
local saved
local generation = 0

local function find(key)
  for index, member in ipairs(members) do
    if member.key == key then
      return member, index
    end
  end
end

local function add(group, name, class, role, spec)
  members[#members + 1] = {
    key = ns.Names.key(name),
    name = name,
    class = class,
    role = role,
    spec = spec,
    group = group,
    online = true,
  }
end

---@return table[]
function Simulator.members()
  for index, member in ipairs(members) do
    member.index = index
    local role, reach = ns.Comp.split(PugsmithDB.roles[member.key])
    if role then
      member.role, member.reach = role, reach
    end
  end
  return members
end

function Simulator.channels()
  return {
    { id = 1, name = "General" },
    { id = 2, name = "Trade" },
    { id = 4, name = "LookingForGroup" },
  }
end

---Players signed up alone in the finder.
function Simulator.finder()
  local list = {}
  for _, one in ipairs(FINDER) do
    list[#list + 1] = {
      key = ns.Names.key(one[1]),
      name = one[1],
      class = one[2],
      zone = one[3],
      comment = one[4],
      level = one[9] or 60,
      style = one[8],
      roles = { TANK = one[5], HEALER = one[6], DAMAGER = one[7] },
    }
  end
  return list
end

---A line Pugsmith would have sent.
function Simulator.heard(text, channel, target)
  said[#said + 1] = { text = text, channel = channel, target = target }
  if channel == "WHISPER" then
    ns.Recruiter.sent(target, text)
  end
  print(string.format("|cff9aa1ab[%s%s]|r %s", channel, target and " " .. target or "", text))
end

---@return table[] everything said since test mode began
function Simulator.said()
  return said
end

-- Runs later unless test mode ended meanwhile.
local function later(seconds, action)
  local mine = generation
  C_Timer.After(seconds, function()
    if Simulator.active and mine == generation then
      action()
    end
  end)
end

local function freeGroup()
  local load = {}
  for _, member in ipairs(members) do
    load[member.group] = (load[member.group] or 0) + 1
  end
  for group = 1, 8 do
    if (load[group] or 0) < 5 then
      return group
    end
  end
  return 8
end

---Somebody invited joins a moment later.
function Simulator.invited(name)
  later(2, function()
    local applicant = ns.Recruiter.get(ns.Names.key(name))
    if applicant and not find(applicant.key) then
      add(freeGroup(), name, applicant.class, applicant.role or "DAMAGER", applicant.spec)
      ns.Events.send("ROSTER")
    end
  end)
end

function Simulator.arrange(groups)
  for _, member in ipairs(members) do
    member.group = groups[member.key] or member.group
  end
  ns.Events.send("ROSTER")
end

function Simulator.move(key, group)
  find(key).group = group
  ns.Events.send("ROSTER")
end

function Simulator.swap(a, b)
  local first, second = find(a), find(b)
  first.group, second.group = second.group, first.group
  ns.Events.send("ROSTER")
end

local function softres()
  local byName, players = {}, {}
  for _, item in ipairs(ITEMS) do
    for _, name in ipairs(item[4]) do
      if not byName[name] then
        byName[name] = { name = name, note = "", plus = 0, items = {} }
        players[#players + 1] = byName[name]
      end
      table.insert(byName[name].items, item[1])
    end
  end
  return {
    id = "test",
    url = "https://softres.it/raid/test",
    players = players,
    hard = { [HARD_ITEM] = "Raid leader" },
  }
end

---Made-up item data, for ids the client has not loaded.
---@param id number
---@return table|nil
function Simulator.item(id)
  for _, item in ipairs(ITEMS) do
    if item[1] == id then
      return { id = id, name = item[2], quality = 4, icon = "Interface\\Icons\\" .. item[3] }
    end
  end
end

local function whispers()
  local delay = 1
  for _, one in ipairs(WHISPERS) do
    for index, text in ipairs(one[3]) do
      later(delay + (index - 1) * 5, function()
        ns.Recruiter.heard(one[1], text, one[2])
      end)
    end
    delay = delay + 1.5
  end
end

-- In test mode rolls come by themselves.
ns.Events.subscribe("ROUND", function()
  local round = ns.LootMaster.round()
  if not Simulator.active or not round or not round.open or round.simulated then
    return
  end
  round.simulated = true
  local delay = 1
  for index, member in ipairs(members) do
    local reserved = round.holders and round.holders[member.key]
    if reserved or (not round.holders and index % 4 == 0) then
      later(delay, function()
        ns.LootMaster.rolled(member.name, math.random(1, 100), 1, 100)
      end)
      delay = delay + 0.8
    end
  end
end)

local KEPT = {
  "plan",
  "raidTexts",
  "session",
  "softres",
  "links",
  "roles",
  "channels",
  "templates",
  "avoid",
  "players",
}

function Simulator.start()
  if Simulator.active then
    return
  end
  -- Lines waiting in the queue belong to the mode they were written in.
  ns.Chat.clear()
  generation = generation + 1
  local db = PugsmithDB
  saved = { mode = ns.Recruiter.mode() }
  for _, field in ipairs(KEPT) do
    saved[field] = db[field]
  end
  Simulator.active = true
  said, members = {}, {}
  for _, one in ipairs(RAID) do
    add(unpack(one))
  end
  db.plan = ns.DB.cleanAccount({}).plan
  db.raidTexts = {}
  db.plan.srLink = "https://softres.it/raid/test"
  db.plan.hardReserve = "Key to the Kingdom"
  db.plan.minScore = 700
  db.plan.startTime = "20:00"
  db.links, db.roles, db.templates, db.avoid = {}, {}, {}, {}
  db.channels = { LookingForGroup = true }
  db.players = {}
  for _, one in ipairs(MET) do
    db.players[ns.Names.key(one[1])] = {
      name = one[1],
      class = one[2],
      kind = one[3],
      raids = one[4],
      last = time() - one[5] * 86400,
      mark = one[6],
    }
  end
  db.softres = softres()
  db.session = ns.Loot.newSession("onyxia", time())
  local items = {}
  for index = 1, 6 do
    items[index] = Simulator.item(ITEMS[index][1])
  end
  items[7] = Simulator.item(HARD_ITEM)
  local drops = ns.Loot.addDrops(db.session, "test", items, BOSS, time())
  for index, drop in ipairs(drops) do
    drop.tradeUntil = time() + 1500 * index
  end
  ns.Loot.award(drops[4], find("garrote"), "SR", 87, time())
  ns.Loot.award(drops[6], find("plegaria"), "SR", 64, time())
  ns.Recruiter.reset()
  ns.Finder.clear()
  ns.Recruiter.setMode("reply")
  ns.Events.send("PLAN")
  ns.Events.send("ROSTER")
  whispers()
end

function Simulator.stop()
  if not Simulator.active then
    return
  end
  ns.LootMaster.cancelRoll()
  ns.Chat.clear()
  Simulator.active, Simulator.listed = false, nil
  for _, field in ipairs(KEPT) do
    PugsmithDB[field] = saved[field]
  end
  ns.Recruiter.reset()
  ns.Finder.clear()
  ns.Recruiter.setMode(saved.mode)
  saved = nil
  ns.Events.send("PLAN")
  ns.Events.send("ROSTER")
end

function Simulator.toggle()
  if Simulator.active then
    Simulator.stop()
  else
    Simulator.start()
  end
end

---Before the game saves: the player's own data goes back in place.
function Simulator.onLogout()
  Simulator.stop()
end

return Simulator
