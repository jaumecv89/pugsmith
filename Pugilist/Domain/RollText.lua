-- Reads "/roll" results from system chat lines. The line's wording comes from the client's own
-- format string (RANDOM_ROLL_RESULT, e.g. "%s rolls %d (%d-%d)"), so every language works.
local _, ns = ...

local RollText = {}
ns.RollText = RollText

---Turns a format string with %s and %d into a Lua pattern with captures.
---@param format string
---@return string
function RollText.pattern(format)
  local parts = {}
  local index = 1
  while index <= #format do
    -- A conversion: "%s", "%d", or a numbered one such as "%1$s".
    local spec, kind = format:match("^(%%%d*%$?([sd]))", index)
    if spec then
      parts[#parts + 1] = kind == "s" and "(.+)" or "(%d+)"
      index = index + #spec
    else
      local char = format:sub(index, index)
      if char:find("[%^%$%(%)%%%.%[%]%*%+%-%?]") then
        char = "%" .. char
      end
      parts[#parts + 1] = char
      index = index + 1
    end
  end
  return "^" .. table.concat(parts) .. "$"
end

---Parses one system line. Returns name, value, min, max, or nil when it is not a roll.
---@param text string
---@param pattern string from RollText.pattern
---@return string|nil name
---@return number|nil value
---@return number|nil min
---@return number|nil max
function RollText.parse(text, pattern)
  if type(text) ~= "string" then
    return nil
  end
  local name, value, min, max = text:match(pattern)
  if not name then
    return nil
  end
  return name, tonumber(value), tonumber(min), tonumber(max)
end

return RollText
