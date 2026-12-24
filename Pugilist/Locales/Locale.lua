-- Which language the addon speaks: the setting "language" ("es", "en" or "auto" = the client's).
-- Applied once on load; changing it needs /reload (the windows keep the text they were built with).
local _, ns = ...

local Locale = {}
ns.Locale = Locale

Locale.CHOICES = { "es", "en", "auto" }

---@param setting string|nil
---@return string "esES" or "enUS"
function Locale.resolve(setting)
  if setting == "es" then
    return "esES"
  elseif setting == "en" then
    return "enUS"
  end
  local client = GetLocale()
  if client == "esES" or client == "esMX" then
    return "esES"
  end
  return "enUS"
end

---Fills ns.L for the language. Keys missing from it stay English.
---@param setting string|nil
---@return string the resolved code
function Locale.apply(setting)
  local code = Locale.resolve(setting)
  for key in pairs(ns.LocaleStrings.esES) do
    rawset(ns.L, key, nil)
  end
  if code == "esES" then
    for key, value in pairs(ns.LocaleStrings.esES) do
      rawset(ns.L, key, value)
    end
  end
  Locale.current = code
  return code
end

-- Until the saved setting is read, follow the client.
Locale.apply("auto")

return Locale
