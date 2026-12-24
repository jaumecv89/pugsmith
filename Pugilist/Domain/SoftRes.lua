-- Soft reserves: reading a softres.it export (the "Gargul" export once unpacked, or the CSV one)
-- and matching its names with the raid.
local _, ns = ...

local SoftRes = {}
ns.SoftRes = SoftRes

-- Limits on what an import may hold: a paste is outside data.
local MAX_PLAYERS, MAX_ITEMS, MAX_TEXT = 200, 40, 80

local function clip(value)
  if type(value) ~= "string" then
    return ""
  end
  return (value:gsub("|", ""):sub(1, MAX_TEXT))
end

local function itemId(value)
  local id = tonumber(value)
  if id and id > 0 and id == math.floor(id) then
    return id
  end
end

local function classFile(value)
  local class = clip(value):upper():gsub("%s+", "")
  return class ~= "" and class or nil
end

---Turns the decoded export into { id, url, players = { {name, class, note, plus, items} }, hard }.
---@param data any
---@return table|nil
function SoftRes.fromExport(data)
  if type(data) ~= "table" or type(data.softreserves) ~= "table" then
    return nil
  end
  local meta = type(data.metadata) == "table" and data.metadata or {}
  local id = clip(tostring(meta.id or ""))
  local result = {
    id = id,
    url = type(meta.url) == "string" and clip(meta.url)
      or (id ~= "" and "https://softres.it/raid/" .. id or ""),
    players = {},
    hard = {},
  }
  for _, entry in ipairs(data.softreserves) do
    if type(entry) == "table" and clip(entry.name) ~= "" and #result.players < MAX_PLAYERS then
      local player = {
        name = clip(entry.name),
        class = classFile(entry.class),
        note = clip(entry.note),
        plus = math.max(0, tonumber(entry.plusOnes) or 0),
        items = {},
      }
      for _, item in ipairs(type(entry.items) == "table" and entry.items or {}) do
        local reserved = itemId(type(item) == "table" and item.id or item)
        if reserved and #player.items < MAX_ITEMS then
          player.items[#player.items + 1] = reserved
        end
      end
      if #player.items > 0 then
        result.players[#result.players + 1] = player
      end
    end
  end
  for _, entry in ipairs(type(data.hardreserves) == "table" and data.hardreserves or {}) do
    local reserved = type(entry) == "table" and itemId(entry.id)
    if reserved then
      result.hard[reserved] = clip(entry["for"]) ~= "" and clip(entry["for"]) or clip(entry.note)
    end
  end
  return result
end

-- One CSV line into its fields; quotes may hold commas.
local function csvFields(line)
  local fields = {}
  local position = 1
  while position <= #line + 1 do
    if line:sub(position, position) == '"' then
      local value, stop = "", position + 1
      while true do
        local quote = line:find('"', stop, true)
        if not quote then
          value = value .. line:sub(stop)
          stop = #line + 1
          break
        end
        value = value .. line:sub(stop, quote - 1)
        if line:sub(quote + 1, quote + 1) ~= '"' then
          stop = quote + 1
          break
        end
        value = value .. '"'
        stop = quote + 2
      end
      fields[#fields + 1] = value
      position = (line:find(",", stop, true) or #line + 1) + 1
    else
      local comma = line:find(",", position, true) or #line + 1
      fields[#fields + 1] = line:sub(position, comma - 1)
      position = comma + 1
    end
  end
  return fields
end

---Reads the CSV export: a header with at least ItemId and Name, then one line per reserve.
---@param text string
---@return table|nil same shape as fromExport
function SoftRes.fromCsv(text)
  local columns
  local byName, result = {}, { id = "", url = "", players = {}, hard = {} }
  for line in text:gmatch("[^\r\n]+") do
    local fields = csvFields(line)
    if not columns then
      columns = {}
      for index, field in ipairs(fields) do
        columns[field:lower():gsub("[^%a]", "")] = index
      end
      if not columns.itemid or not columns.name then
        return nil
      end
    else
      local item = itemId(fields[columns.itemid])
      local name = clip(fields[columns.name])
      if item and name ~= "" then
        local player = byName[name:lower()]
        if not player and #result.players < MAX_PLAYERS then
          player = {
            name = name,
            class = columns.class and classFile(fields[columns.class]),
            note = columns.note and clip(fields[columns.note]) or "",
            plus = math.max(0, columns.plus and tonumber(fields[columns.plus]) or 0),
            items = {},
          }
          byName[name:lower()] = player
          result.players[#result.players + 1] = player
        end
        if player and #player.items < MAX_ITEMS then
          player.items[#player.items + 1] = item
        end
      end
    end
  end
  return #result.players > 0 and result or nil
end

---Matches every reserve with the raid.
---@param softres table
---@param roster table<string, table> members by key
---@param links table<string, string> names matched by hand: export name (lowercase) -> key
---@return table { byItem = { [id] = { {key, name, count} } }, byKey, missing = {key…},
---  unmatched = {player…}, guesses }
function SoftRes.match(softres, roster, links)
  local view = { byItem = {}, byKey = {}, missing = {}, unmatched = {}, guesses = {} }
  -- Exact names first, so a guess never takes somebody who has their own entry.
  local free, later = {}, {}
  for key in pairs(roster) do
    free[key] = true
  end
  local function take(player, key)
    free[key] = nil
    view.byKey[key] = player
    for _, item in ipairs(player.items) do
      local holders = view.byItem[item] or {}
      view.byItem[item] = holders
      local holder
      for _, known in ipairs(holders) do
        if known.key == key then
          holder = known
        end
      end
      if holder then
        holder.count = holder.count + 1
      else
        local member = roster[key]
        holders[#holders + 1] =
          { key = key, name = member.name, class = member.class or player.class, count = 1 }
      end
    end
  end
  for _, player in ipairs(softres.players) do
    local linked = links[player.name:lower()]
    local key, how
    if linked and free[linked] then
      key, how = linked, "exact"
    else
      key, how = ns.Names.match(player.name, free)
    end
    if how == "exact" then
      take(player, key)
    else
      later[#later + 1] = player
    end
  end
  for _, player in ipairs(later) do
    local key = ns.Names.match(player.name, free)
    if key then
      view.guesses[key] = player.name
      take(player, key)
    else
      view.unmatched[#view.unmatched + 1] = player
    end
  end
  for key in pairs(free) do
    view.missing[#view.missing + 1] = key
  end
  table.sort(view.missing)
  for _, holders in pairs(view.byItem) do
    table.sort(holders, function(a, b)
      return a.key < b.key
    end)
  end
  return view
end

---Everything reserved, most wanted first: { id, holders, hard }.
---@param softres table
---@param view table from match
---@return table[]
function SoftRes.items(softres, view)
  local list = {}
  for id, holders in pairs(view.byItem) do
    list[#list + 1] = { id = id, holders = holders, hard = softres.hard[id] }
  end
  for id, who in pairs(softres.hard) do
    if not view.byItem[id] then
      list[#list + 1] = { id = id, holders = {}, hard = who }
    end
  end
  table.sort(list, function(a, b)
    if (a.hard ~= nil) ~= (b.hard ~= nil) then
      return a.hard ~= nil
    end
    if #a.holders ~= #b.holders then
      return #a.holders > #b.holders
    end
    return a.id < b.id
  end)
  return list
end

return SoftRes
