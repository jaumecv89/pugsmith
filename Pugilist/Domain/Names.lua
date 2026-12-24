-- Player names: one normalised key per person, and matching a name typed elsewhere (softres.it,
-- a whisper) against the people in the raid.
local _, ns = ...

local Names = {}
ns.Names = Names

---Normalises a name so the same person matches everywhere: trimmed, words joined with "-",
---lowercase. The realm suffix ("-PvP-EU") is dropped when given.
---@param name any
---@param realmSuffix string|nil
---@return string|nil
function Names.key(name, realmSuffix)
  if type(name) ~= "string" then
    return nil
  end
  local key = name:gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s+", "-"):lower()
  if realmSuffix and realmSuffix ~= "" then
    local suffix = "-" .. realmSuffix:gsub("%s+", "-"):lower()
    if #key > #suffix and key:sub(-#suffix) == suffix then
      key = key:sub(1, #key - #suffix)
    end
  end
  return key ~= "" and key or nil
end

---The first name of a key: "kess-vale" gives "kess" (Forever characters have a surname).
---@param key string
---@return string
function Names.first(key)
  return key:match("^([^%-]+)") or key
end

---Edit distance between two strings, counted in bytes.
---@param a string
---@param b string
---@return number
function Names.distance(a, b)
  local previous = {}
  for column = 0, #b do
    previous[column] = column
  end
  for row = 1, #a do
    local current = { [0] = row }
    for column = 1, #b do
      local cost = a:byte(row) == b:byte(column) and 0 or 1
      current[column] =
        math.min(previous[column] + 1, current[column - 1] + 1, previous[column - 1] + cost)
    end
    previous = current
  end
  return previous[#b]
end

-- The only key accepted by `test`, or nil when none or several are.
local function only(keys, test)
  local found
  for key in pairs(keys) do
    if test(key) then
      if found then
        return nil
      end
      found = key
    end
  end
  return found
end

---Finds who a typed name means among `keys` (a set). A guess is only made when exactly one
---person fits: same first name, or a typo of one or two letters.
---@param name string
---@param keys table<string, any>
---@return string|nil key
---@return string|nil how "exact", "first" or "typo"
function Names.match(name, keys)
  local wanted = Names.key(name)
  if not wanted then
    return nil
  end
  if keys[wanted] then
    return wanted, "exact"
  end
  local glued = wanted:gsub("%-", "")
  local same = only(keys, function(key)
    return key:gsub("%-", "") == glued
  end)
  if same then
    return same, "exact"
  end
  local hasSurname = wanted:find("-", 1, true) ~= nil
  local byFirst = only(keys, function(key)
    if hasSurname then
      return key == Names.first(wanted)
    end
    return Names.first(key) == wanted
  end)
  if byFirst then
    return byFirst, "first"
  end
  if #wanted < 4 then
    return nil
  end
  local allowed = #wanted >= 8 and 2 or 1
  local typo = only(keys, function(key)
    return Names.distance(key, wanted) <= allowed
      or (not hasSurname and Names.distance(Names.first(key), wanted) <= allowed)
  end)
  if typo then
    return typo, "typo"
  end
  return nil
end

return Names
