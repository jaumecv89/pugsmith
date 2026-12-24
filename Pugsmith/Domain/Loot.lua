-- Loot rules: who may roll for an item, the order of the rolls, and the night's ledger of drops.
local _, ns = ...

local Loot = {}
ns.Loot = Loot

-- How a raid hands out its loot: reserves first, main spec over off spec, the leader decides, or
-- one roll for everybody.
Loot.SYSTEMS = { "softres", "msos", "council", "free" }

local TYPE_ORDER = { SR = 1, MS = 2, OS = 3, ROLL = 4 }

---Which roll a range stands for: 1-100 is main spec, 1-99 off spec.
---@param min number
---@param max number
---@return string|nil
function Loot.classify(min, max)
  if min ~= 1 then
    return nil
  end
  return (max == 100 and "MS") or (max == 99 and "OS") or nil
end

---Adds a roll to a round. With reserves only their owners count, as many rolls as reserves they
---have; the best one stands. Without reserves everybody has one roll, and in a free round only
---1-100 counts.
---@param round table { holders = {key = count}|nil, free, rolls = {}, used = {} }
---@param key string
---@param name string
---@param value number
---@param min number
---@param max number
---@return boolean counted
---@return string|nil why "range", "reserve" or "again"
function Loot.addRoll(round, key, name, value, min, max)
  local kind = Loot.classify(min, max)
  if not kind then
    return false, "range"
  end
  local allowed = 1
  if round.holders then
    allowed = round.holders[key]
    if not allowed or kind ~= "MS" then
      return false, "reserve"
    end
    kind = "SR"
  elseif round.free then
    if kind ~= "MS" then
      return false, "range"
    end
    kind = "ROLL"
  end
  local used = round.used[key] or 0
  if used >= allowed then
    return false, "again"
  end
  round.used[key] = used + 1
  for _, roll in ipairs(round.rolls) do
    if roll.key == key then
      roll.value = math.max(roll.value, value)
      return true
    end
  end
  round.rolls[#round.rolls + 1] = { key = key, name = name, value = value, kind = kind }
  return true
end

---The rolls in order: reserve, main spec, off spec; then fewer +1 (when they count); then value.
---@param rolls table[]
---@param plus table<string, number>|nil
---@return table[] ranked
---@return boolean tie the first two are level
function Loot.rank(rolls, plus)
  local function plusOf(roll)
    return plus and roll.kind == "MS" and plus[roll.key] or 0
  end
  local function compare(a, b)
    if a.kind ~= b.kind then
      return TYPE_ORDER[a.kind] < TYPE_ORDER[b.kind]
    end
    if plusOf(a) ~= plusOf(b) then
      return plusOf(a) < plusOf(b)
    end
    if a.value ~= b.value then
      return a.value > b.value
    end
  end
  local ranked = {}
  for index, roll in ipairs(rolls) do
    ranked[index] = roll
  end
  table.sort(ranked, function(a, b)
    local result = compare(a, b)
    if result == nil then
      return a.key < b.key
    end
    return result
  end)
  return ranked, ranked[2] ~= nil and compare(ranked[1], ranked[2]) == nil
end

---@param raid string
---@param now number
---@return table
function Loot.newSession(raid, now)
  return { raid = raid, startedAt = now, drops = {}, sources = {}, nextId = 1 }
end

---Adds the items of one corpse. The same corpse opened again adds nothing.
---@param session table
---@param source string|nil nil for an item added by hand
---@param items table[]
---@param boss string|nil
---@param now number
---@return table[] added
function Loot.addDrops(session, source, items, boss, now)
  if source then
    if session.sources[source] then
      return {}
    end
    session.sources[source] = true
  end
  local added = {}
  for _, item in ipairs(items) do
    local drop = {
      id = session.nextId,
      item = {
        id = item.id,
        name = item.name,
        quality = item.quality,
        icon = item.icon,
        link = item.link,
      },
      boss = boss,
      at = now,
      status = "pending",
    }
    session.nextId = session.nextId + 1
    session.drops[#session.drops + 1] = drop
    added[#added + 1] = drop
  end
  return added
end

---@param session table
---@param id number
---@return table|nil
function Loot.find(session, id)
  for _, drop in ipairs(session.drops) do
    if drop.id == id then
      return drop
    end
  end
end

---Gives a drop to somebody. kind: "SR", "MS", "OS", "ROLL" (free) or "GIVEN" (by hand); "DE"
---disenchants it.
function Loot.award(drop, winner, kind, value, now)
  drop.status = "given"
  drop.winner = winner
  drop.kind = kind
  drop.roll = value
  drop.givenAt = now
end

function Loot.undo(drop)
  drop.status = "pending"
  drop.winner, drop.kind, drop.roll, drop.givenAt = nil, nil, nil, nil
end

---Main spec items won tonight, by player: their +1.
---@param session table
---@return table<string, number>
function Loot.plusOnes(session)
  local plus = {}
  for _, drop in ipairs(session.drops) do
    if drop.status == "given" and drop.kind == "MS" and drop.winner then
      plus[drop.winner.key] = (plus[drop.winner.key] or 0) + 1
    end
  end
  return plus
end

---Who got what tonight, whatever the way, most items first.
---@param session table|nil
---@return table[] { key, name, class, count }
function Loot.received(session)
  local list, byKey = {}, {}
  for _, drop in ipairs(session and session.drops or {}) do
    local winner = drop.status == "given" and drop.winner
    if winner then
      local entry = byKey[winner.key]
      if not entry then
        entry = { key = winner.key, name = winner.name, class = winner.class, count = 0 }
        byKey[winner.key] = entry
        list[#list + 1] = entry
      end
      entry.count = entry.count + 1
    end
  end
  table.sort(list, function(a, b)
    if a.count ~= b.count then
      return a.count > b.count
    end
    return a.key < b.key
  end)
  return list
end

---Drops in one state, the ones about to stay soulbound first, then the oldest.
---@param session table
---@param status string
---@return table[]
function Loot.list(session, status)
  local list = {}
  for _, drop in ipairs(session.drops) do
    if drop.status == status then
      list[#list + 1] = drop
    end
  end
  table.sort(list, function(a, b)
    if status == "given" then
      if a.givenAt ~= b.givenAt then
        return a.givenAt > b.givenAt
      end
      return a.id > b.id
    end
    local endA, endB = a.tradeUntil or math.huge, b.tradeUntil or math.huge
    if endA ~= endB then
      return endA < endB
    end
    return a.id < b.id
  end)
  return list
end

local UNIT_SECONDS = { h = 3600, m = 60, s = 1 }

---Seconds in a time as tooltips write it: "1 hr 42 min", "2 h 5 min", "58 min", "30 sec".
---@param text string
---@return number|nil
function Loot.parseTime(text)
  local total
  for number, unit in text:lower():gmatch("(%d+)%s*(%a)") do
    local seconds = UNIT_SECONDS[unit]
    if seconds then
      total = (total or 0) + tonumber(number) * seconds
    end
  end
  return total
end

---The night as text, one line per item given: for a Discord post.
---@param session table
---@return string
function Loot.export(session)
  local lines = {}
  for _, drop in ipairs(session.drops) do
    if drop.status == "given" then
      local who = drop.kind == "DE" and "disenchanted" or drop.winner.name
      local how = drop.kind ~= "DE" and drop.kind ~= "GIVEN" and " (" .. drop.kind or ""
      if how ~= "" then
        how = how .. (drop.roll and " " .. drop.roll or "") .. ")"
      end
      lines[#lines + 1] = drop.item.name .. " - " .. who .. how
    end
  end
  return table.concat(lines, "\n")
end

return Loot
