-- Raid groups: who goes in which group, and the moves that get there one at a time.
local _, ns = ...

local Groups = {}
ns.Groups = Groups

local GROUP_SIZE = 5

-- Damage dealers who hit from close; the rest shoot or cast.
local MELEE_CLASS = { WARRIOR = true, ROGUE = true, PALADIN = true }
local MELEE_SPEC = { Enhancement = true, Feral = true }

---Where a member belongs: "TANK", "MELEE", "RANGED" or "HEALER".
---@param member table { role, class, spec }
---@return string
function Groups.kind(member)
  if member.role == "TANK" or member.role == "HEALER" then
    return member.role
  end
  if MELEE_SPEC[member.spec] or (MELEE_CLASS[member.class] and member.spec ~= "Holy") then
    return "MELEE"
  end
  return "RANGED"
end

---Spreads the raid: healers one per group, tanks together at the front, melee next to them and
---ranged from the back.
---@param members table[] { key, role, class, spec }
---@return table<string, number> group by key
function Groups.arrange(members)
  local count = math.max(1, math.ceil(#members / GROUP_SIZE))
  local sorted = { TANK = {}, HEALER = {}, MELEE = {}, RANGED = {} }
  for _, member in ipairs(members) do
    local kind = Groups.kind(member)
    sorted[kind][#sorted[kind] + 1] = member
  end
  for _, list in pairs(sorted) do
    table.sort(list, function(a, b)
      if a.class ~= b.class then
        return (a.class or "") < (b.class or "")
      end
      return a.key < b.key
    end)
  end
  local load, plan = {}, {}
  for group = 1, count do
    load[group] = 0
  end
  local function place(member, first, last, step)
    for group = first, last, step do
      if load[group] < GROUP_SIZE then
        load[group] = load[group] + 1
        plan[member.key] = group
        return
      end
    end
  end
  for index, member in ipairs(sorted.HEALER) do
    local wanted = (index - 1) % count + 1
    if load[wanted] < GROUP_SIZE then
      load[wanted] = load[wanted] + 1
      plan[member.key] = wanted
    else
      place(member, 1, count, 1)
    end
  end
  for _, member in ipairs(sorted.TANK) do
    place(member, 1, count, 1)
  end
  for _, member in ipairs(sorted.MELEE) do
    place(member, 1, count, 1)
  end
  for _, member in ipairs(sorted.RANGED) do
    place(member, count, 1, -1)
  end
  return plan
end

---The next move towards the plan, or nil when everybody is in place.
---@param members table[] { key, index, group } as the raid is now
---@param plan table<string, number>
---@return table|nil { index, group } to move or { index, with } to swap, plus `key`
function Groups.nextMove(members, plan)
  local load = {}
  for _, member in ipairs(members) do
    load[member.group] = (load[member.group] or 0) + 1
  end
  for _, member in ipairs(members) do
    local target = plan[member.key]
    if target and target ~= member.group then
      if (load[target] or 0) < GROUP_SIZE then
        return { key = member.key, index = member.index, group = target }
      end
      local partner
      for _, other in ipairs(members) do
        if other.group == target and plan[other.key] ~= target then
          -- Best partner: somebody who wants the place this one leaves.
          if plan[other.key] == member.group then
            partner = other
            break
          end
          partner = partner or other
        end
      end
      if partner then
        return { key = member.key, index = member.index, with = partner.index }
      end
    end
  end
  return nil
end

return Groups
