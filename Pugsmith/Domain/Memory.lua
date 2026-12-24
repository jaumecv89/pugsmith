-- What is remembered of the players met: raids together, and what the leader thought of them.
local _, ns = ...

local Memory = {}
ns.Memory = Memory

-- Two sessions closer than this are the same evening.
local EVENING = 3 * 3600
Memory.MAX = 500

---@param who table { name, class, kind = from Comp.kind }
---@return table
function Memory.new(who)
  return { name = who.name, class = who.class, kind = who.kind, raids = 0 }
end

---Notes that somebody is in the raid. A session counts once, however often this is called.
---@param record table
---@param who table { name, class, kind }
---@param session number when the loot session began
---@param now number
---@return boolean counted
function Memory.met(record, who, session, now)
  local counted = record.session ~= session and (not record.last or now - record.last > EVENING)
  if counted then
    record.raids = record.raids + 1
  end
  record.name, record.class, record.kind = who.name, who.class or record.class, who.kind
  record.session, record.last = session, now
  return counted
end

---1 for a good player, -1 for a no-show, 0 for anybody else.
---@param record table|nil
---@return number
function Memory.standing(record)
  local mark = record and record.mark
  return mark == "good" and 1 or mark == "missed" and -1 or 0
end

---Drops the oldest players without a mark when there are too many.
---@param records table<string, table>
function Memory.prune(records)
  local count, plain = 0, {}
  for key, record in pairs(records) do
    count = count + 1
    if not record.mark then
      plain[#plain + 1] = key
    end
  end
  table.sort(plain, function(a, b)
    local lastA, lastB = records[a].last or 0, records[b].last or 0
    if lastA ~= lastB then
      return lastA < lastB
    end
    return a < b
  end)
  for index = 1, math.min(count - Memory.MAX, #plain) do
    records[plain[index]] = nil
  end
end

---Everybody remembered, the last ones met first.
---@param records table<string, table>
---@param wanted string|nil only this kind
---@return table[] { key, record }
function Memory.sorted(records, wanted)
  local _, reach = ns.Comp.split(wanted)
  local list = {}
  for key, record in pairs(records) do
    if not wanted or record.kind == wanted or (reach and record.kind == "DAMAGER") then
      list[#list + 1] = { key = key, record = record }
    end
  end
  table.sort(list, function(a, b)
    local lastA, lastB = a.record.last or 0, b.record.last or 0
    if lastA ~= lastB then
      return lastA > lastB
    end
    return a.key < b.key
  end)
  return list
end

return Memory
