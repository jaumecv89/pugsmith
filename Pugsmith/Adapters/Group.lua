-- The party or raid as the game reports it: who is in it, their class, role and group.
local _, ns = ...

local Group = {}
ns.Group = Group

---Whether an addon may read a value: inside instances names and texts can be secret.
---@param value any
---@return boolean
function Group.readable(value)
  if canaccessvalue then
    return canaccessvalue(value) and value ~= nil
  end
  return not (issecretvalue and issecretvalue(value)) and value ~= nil
end

local readable = Group.readable

---The name without a realm that is the player's own.
---@param name any
---@return string|nil
function Group.clean(name)
  if not readable(name) or type(name) ~= "string" then
    return nil
  end
  return Ambiguate and Ambiguate(name, "none") or name
end

---@param name any
---@return string|nil
function Group.key(name)
  return ns.Names.key(Group.clean(name), GetNormalizedRealmName and GetNormalizedRealmName())
end

local ROLES = { TANK = true, HEALER = true, DAMAGER = true }

-- The role set by hand (with the reach), the one the game has, the one they whispered, or damage.
local function roleOf(key, unit)
  local known, reach = ns.Comp.split(PugsmithDB.roles[key])
  if ROLES[known] then
    return known, reach
  end
  local assigned = UnitGroupRolesAssigned and UnitGroupRolesAssigned(unit)
  if readable(assigned) and ROLES[assigned] then
    return assigned
  end
  local applicant = ns.Recruiter.get(key)
  return applicant and applicant.role or "DAMAGER"
end

local function member(name, unit, class, group, index, online)
  local key = Group.key(name)
  if not key then
    return nil
  end
  local applicant = ns.Recruiter.get(key)
  local me = unit == "player"
  if UnitIsUnit and not me then
    local same = UnitIsUnit(unit, "player")
    me = readable(same) and same
  end
  local role, reach = roleOf(key, unit)
  return {
    key = key,
    name = Group.clean(name),
    class = readable(class) and class or nil,
    role = role,
    spec = applicant and applicant.spec,
    reach = reach or (applicant and applicant.reach),
    group = group,
    index = index,
    online = online,
    unit = unit,
    me = me,
  }
end

---Everybody in the group, the player included. Alone: only the player.
---@return table[] { key, name, class, role, spec, reach, group, index, online, unit, me }
function Group.members()
  if ns.Simulator.active then
    return ns.Simulator.members()
  end
  local list = {}
  if IsInRaid() then
    for index = 1, GetNumGroupMembers() do
      local name, _, group, _, _, class, _, online = GetRaidRosterInfo(index)
      list[#list + 1] = member(name, "raid" .. index, class, group, index, online)
    end
    return list
  end
  local units = { "player" }
  for index = 1, math.max(0, GetNumGroupMembers() - 1) do
    units[#units + 1] = "party" .. index
  end
  for _, unit in ipairs(units) do
    local _, class = UnitClass(unit)
    local online = unit == "player" or not UnitIsConnected or UnitIsConnected(unit)
    list[#list + 1] = member(UnitName(unit), unit, class, 1, nil, online)
  end
  return list
end

---Members by key.
---@return table<string, table>
function Group.roster()
  local byKey = {}
  for _, one in ipairs(Group.members()) do
    byKey[one.key] = one
  end
  return byKey
end

---Whether the player may invite: alone, leader or assistant.
---@return boolean
function Group.canInvite()
  if ns.Simulator.active or not IsInGroup() then
    return true
  end
  return UnitIsGroupLeader("player") or UnitIsGroupAssistant("player") or false
end

---Moves one player, once. Refused in combat.
---@param move table from Groups.nextMove
function Group.apply(move)
  if move.with then
    SwapRaidSubgroup(move.index, move.with)
  else
    SetRaidSubgroup(move.index, move.group)
  end
end

local EVENTS = { "GROUP_ROSTER_UPDATE", "PLAYER_ROLES_ASSIGNED", "PARTY_LEADER_CHANGED" }
for _, event in ipairs(EVENTS) do
  ns.Events.on(event, function()
    ns.Events.send("ROSTER")
  end)
end

return Group
