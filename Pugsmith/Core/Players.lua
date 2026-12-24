-- The players met: counts who is in the raid during a loot session, and keeps the leader's marks.
local _, ns = ...

local Players = {}
ns.Players = Players

---@param key string|nil
---@return table|nil record from Domain/Memory
function Players.get(key)
  return key and PugsmithDB.players[key]
end

---@param wanted string|nil only this kind
---@return table[] { key, record }, without those never to invite
function Players.all(wanted)
  local list = {}
  for _, entry in ipairs(ns.Memory.sorted(PugsmithDB.players, wanted)) do
    if not PugsmithDB.avoid[entry.key] then
      list[#list + 1] = entry
    end
  end
  return list
end

---A remembered player in the shape of Finder.results, to whisper or invite them.
---@param key string
---@return table|nil
function Players.asSignedUp(key)
  local record = Players.get(key)
  if not record then
    return nil
  end
  local role, reach = ns.Comp.split(record.kind)
  return {
    key = key,
    name = record.name,
    class = record.class,
    reach = reach,
    roles = { [role or "DAMAGER"] = true },
  }
end

---Marks somebody, or takes the mark off when they already had it.
---@param key string
---@param mark string "good" or "missed"
---@param who table { name, class, kind } for somebody not remembered yet
function Players.mark(key, mark, who)
  local players = PugsmithDB.players
  local record = players[key] or ns.Memory.new(who)
  players[key] = record
  record.mark = record.mark ~= mark and mark or nil
  if not record.mark and record.raids == 0 then
    players[key] = nil
  end
  ns.Events.send("RECRUIT")
end

local function meet()
  local session = PugsmithDB and ns.LootMaster.session()
  if not session then
    return
  end
  local players, changed = PugsmithDB.players, false
  for _, member in ipairs(ns.Group.members()) do
    if not member.me and member.online ~= false then
      local who = { name = member.name, class = member.class, kind = ns.Comp.kind(member) }
      local record = players[member.key] or ns.Memory.new(who)
      players[member.key] = record
      changed = ns.Memory.met(record, who, session.startedAt, time()) or changed
    end
  end
  if changed then
    ns.Memory.prune(players)
    ns.Events.send("RECRUIT")
  end
end

ns.Events.subscribe("ROSTER", meet)
ns.Events.subscribe("LOOT", meet)

return Players
