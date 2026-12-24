-- A small JSON reader, for the softres.it export. Reading only.
local _, ns = ...

local Json = {}
ns.Json = Json

local MAX_DEPTH = 64
local ESCAPES = {
  ['"'] = '"',
  ["\\"] = "\\",
  ["/"] = "/",
  b = "\b",
  f = "\f",
  n = "\n",
  r = "\r",
  t = "\t",
}

local function utf8(code)
  if code < 0x80 then
    return string.char(code)
  elseif code < 0x800 then
    return string.char(0xC0 + math.floor(code / 0x40), 0x80 + code % 0x40)
  elseif code < 0x10000 then
    return string.char(
      0xE0 + math.floor(code / 0x1000),
      0x80 + math.floor(code / 0x40) % 0x40,
      0x80 + code % 0x40
    )
  end
  return string.char(
    0xF0 + math.floor(code / 0x40000),
    0x80 + math.floor(code / 0x1000) % 0x40,
    0x80 + math.floor(code / 0x40) % 0x40,
    0x80 + code % 0x40
  )
end

local readValue

local function skip(text, position)
  return text:find("[^ \t\r\n]", position) or #text + 1
end

local function fail(position)
  error("json:" .. position, 0)
end

local function readUnicode(text, position)
  local code = tonumber(text:sub(position, position + 3), 16) or fail(position)
  position = position + 4
  if code >= 0xD800 and code < 0xDC00 and text:sub(position, position + 1) == "\\u" then
    local low = tonumber(text:sub(position + 2, position + 5), 16) or fail(position)
    code = 0x10000 + (code - 0xD800) * 0x400 + (low - 0xDC00)
    position = position + 6
  end
  return utf8(code), position
end

local function readString(text, position)
  local parts = {}
  position = position + 1
  while true do
    local stop = text:find('["\\]', position) or fail(position)
    parts[#parts + 1] = text:sub(position, stop - 1)
    if text:sub(stop, stop) == '"' then
      return table.concat(parts), stop + 1
    end
    local letter = text:sub(stop + 1, stop + 1)
    if letter == "u" then
      parts[#parts + 1], position = readUnicode(text, stop + 2)
    else
      parts[#parts + 1] = ESCAPES[letter] or fail(stop)
      position = stop + 2
    end
  end
end

local function readList(text, position, depth)
  local list = {}
  position = skip(text, position + 1)
  if text:sub(position, position) == "]" then
    return list, position + 1
  end
  local index = 0
  while true do
    index = index + 1
    list[index], position = readValue(text, position, depth)
    position = skip(text, position)
    local char = text:sub(position, position)
    if char == "]" then
      return list, position + 1
    elseif char ~= "," then
      fail(position)
    end
    position = position + 1
  end
end

local function readObject(text, position, depth)
  local object = {}
  position = skip(text, position + 1)
  if text:sub(position, position) == "}" then
    return object, position + 1
  end
  while true do
    position = skip(text, position)
    if text:sub(position, position) ~= '"' then
      fail(position)
    end
    local key
    key, position = readString(text, position)
    position = skip(text, position)
    if text:sub(position, position) ~= ":" then
      fail(position)
    end
    object[key], position = readValue(text, position + 1, depth)
    position = skip(text, position)
    local char = text:sub(position, position)
    if char == "}" then
      return object, position + 1
    elseif char ~= "," then
      fail(position)
    end
    position = position + 1
  end
end

function readValue(text, position, depth)
  if depth > MAX_DEPTH then
    fail(position)
  end
  position = skip(text, position)
  local char = text:sub(position, position)
  if char == "{" then
    return readObject(text, position, depth + 1)
  elseif char == "[" then
    return readList(text, position, depth + 1)
  elseif char == '"' then
    return readString(text, position)
  elseif text:sub(position, position + 3) == "true" then
    return true, position + 4
  elseif text:sub(position, position + 4) == "false" then
    return false, position + 5
  elseif text:sub(position, position + 3) == "null" then
    return nil, position + 4
  end
  local number = text:match("^-?%d+%.?%d*[eE]?[+-]?%d*", position)
  if not number or not tonumber(number) then
    fail(position)
  end
  return tonumber(number), position + #number
end

---Reads a JSON text. null becomes nil.
---@param text string
---@return any value nil when the text is not JSON
---@return string|nil problem
function Json.decode(text)
  local ok, value, position = pcall(readValue, text, 1, 0)
  if not ok then
    return nil, tostring(value)
  end
  if skip(text, position) <= #text then
    return nil, "json:" .. position
  end
  return value
end

return Json
