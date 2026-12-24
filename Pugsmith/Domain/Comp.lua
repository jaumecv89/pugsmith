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

local MELEE_CLASS = { WARRIOR = true, ROGUE = true, PALADIN = true }
local RANGED_CLASS = { HUNTER = true, MAGE = true, WARLOCK = true, PRIEST = true }
local REACH_OF_SPEC =
  { Enhancement = "MELEE", Feral = "MELEE", Elemental = "RANGED", Balance = "RANGED" }

---How far a damage dealer fights from, or nil when it cannot be told: a shaman or a druid whose
---spec is unknown.
---@param who table { class, spec, reach = said or set by hand }
---@return string|nil "MELEE" or "RANGED"
function Comp.reach(who)
  return who.reach
    or REACH_OF_SPEC[who.spec]
    or MELEE_CLASS[who.class] and "MELEE"
    or RANGED_CLASS[who.class] and "RANGED"
    or nil
end

---What a member does: "TANK", "HEALER", "MELEE", "RANGED", or "DAMAGER" when the reach is unknown.
---@param member table { role, class, spec, reach }
---@return string
function Comp.kind(member)
  if member.role == "TANK" or member.role == "HEALER" then
    return member.role
  end
  return Comp.reach(member) or "DAMAGER"
end

---A kind as a role and a reach.
---@param kind string|nil
---@return string|nil role
---@return string|nil reach
function Comp.split(kind)
  if kind == "MELEE" or kind == "RANGED" then
    return "DAMAGER", kind
  end
  return kind, nil
end

---Members per role, per class, and melee and ranged among the damage. A member without a role
---counts as damage.
---@param members table[] { role, class, spec, reach }
---@return table { TANK, HEALER, DAMAGER, MELEE, RANGED, total, classes }
function Comp.count(members)
  local counts =
    { TANK = 0, HEALER = 0, DAMAGER = 0, MELEE = 0, RANGED = 0, total = 0, classes = {} }
  for _, member in ipairs(members) do
    local role = counts[member.role] and member.role or "DAMAGER"
    counts[role] = counts[role] + 1
    local kind = Comp.kind(member)
    if kind ~= role then
      counts[kind] = counts[kind] + 1
    end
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
---@return table { TANK, HEALER, DAMAGER, total, reach = the only damage wanted, or nil }
function Comp.needs(plan, counts)
  local targets = Comp.targets(plan)
  local free = math.max(0, plan.size - counts.total)
  local needs = { total = free }
  for _, role in ipairs(Comp.ROLES) do
    local missing = math.min(free, math.max(0, targets[role] - counts[role]))
    needs[role] = missing
    free = free - missing
  end
  needs.reach = plan.reach ~= "ANY" and plan.reach or nil
  return needs
end

---"2 tanks, 1 healer, 5 dps", or `words.none` when the raid is full.
---@param needs table
---@param words table { TANK = {one, many}, HEALER = …, DAMAGER = …, MELEE = …, RANGED = …, none }
---@return string
function Comp.needText(needs, words)
  local parts = {}
  for _, role in ipairs(Comp.ROLES) do
    local count = needs[role]
    if count > 0 then
      local word = words[role == "DAMAGER" and needs.reach or role]
      parts[#parts + 1] = count .. " " .. word[count == 1 and 1 or 2]
    end
  end
  if #parts == 0 then
    return words.none
  end
  return table.concat(parts, ", ")
end

return Comp
