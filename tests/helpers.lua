-- Loads addon files the way the WoW client does: each file receives (addonName, namespace).
local helpers = {}

local ADDON_DIR = "Pugilist/"

---Runs one addon file with the given namespace and returns what the file returns.
---@param path string Relative to Pugilist/, e.g. "Domain/ShotCycle.lua".
---@param ns table|nil Shared namespace; a new one is created if nil.
function helpers.load(path, ns)
  local chunk = assert(loadfile(ADDON_DIR .. path))
  return chunk("Pugilist", ns or {})
end

---Reads the file list from Pugilist/Pugilist.toc, with forward slashes.
---@return string[]
function helpers.tocFiles()
  local files = {}
  for line in io.lines(ADDON_DIR .. "Pugilist.toc") do
    line = line:gsub("\r$", "")
    if line ~= "" and not line:find("^#") then
      files[#files + 1] = (line:gsub("\\", "/"))
    end
  end
  return files
end

---Loads every TOC file in order into one fresh namespace and returns it.
---@return table ns
function helpers.loadAddon()
  local ns = {}
  for _, path in ipairs(helpers.tocFiles()) do
    helpers.load(path, ns)
  end
  return ns
end

return helpers
