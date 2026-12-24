-- The composition: how many of each role the raid wants, has and still needs.
local _, ns = ...

local Comp = {}
ns.Comp = Comp

Comp.ROLES = { "TANK", "HEALER", "DAMAGER" }
Comp.SIZES = { 10, 15, 20, 25, 30, 40 }

local TARGETS = {
  [10] = { 2, 2 },
  [15] = { 2, 3 },
  [20] = { 2, 5 },
  [25] = { 3, 6 },
  [30] = { 3, 7 },
  [40] = { 4, 9 },
}

---Usual tanks and healers for a raid size.
---@param size number
---@return number tanks
---@return number healers
function Comp.defaults(size)
  local target = TARGETS[size] or TARGETS[40]
  return target[1], target[2]
end

---Members per role and per class. A member without a role counts as damage.
---@param members table[] { role, class }
---@return table { TANK, HEALER, DAMAGER, total, classes }
function Comp.count(members)
  local counts = { TANK = 0, HEALER = 0, DAMAGER = 0, total = 0, classes = {} }
  for _, member in ipairs(members) do
    local role = counts[member.role] and member.role or "DAMAGER"
    counts[role] = counts[role] + 1
    counts.total = counts.total + 1
    if member.class then
      counts.classes[member.class] = (counts.classes[member.class] or 0) + 1
    end
  end
  return counts
end

---How many of each role the plan wants.
---@param plan table { size, tanks, healers }
---@return table<string, number>
function Comp.targets(plan)
  return {
    TANK = plan.tanks,
    HEALER = plan.healers,
    DAMAGER = math.max(0, plan.size - plan.tanks - plan.healers),
  }
end

---What is still missing, never more than the free places: when somebody extra came as damage,
---tanks and healers are kept first.
---@param plan table
---@param counts table from Comp.count
---@return table { TANK, HEALER, DAMAGER, total }
function Comp.needs(plan, counts)
  local targets = Comp.targets(plan)
  local free = math.max(0, plan.size - counts.total)
  local needs = { total = free }
  for _, role in ipairs(Comp.ROLES) do
    local missing = math.min(free, math.max(0, targets[role] - counts[role]))
    needs[role] = missing
    free = free - missing
  end
  return needs
end

---"2 tanks, 1 healer, 5 dps", or `words.none` when the raid is full.
---@param needs table
---@param words table { TANK = {one, many}, HEALER = …, DAMAGER = …, none }
---@return string
function Comp.needText(needs, words)
  local parts = {}
  for _, role in ipairs(Comp.ROLES) do
    local count = needs[role]
    if count > 0 then
      parts[#parts + 1] = count .. " " .. words[role][count == 1 and 1 or 2]
    end
  end
  if #parts == 0 then
    return words.none
  end
  return table.concat(parts, ", ")
end

return Comp
