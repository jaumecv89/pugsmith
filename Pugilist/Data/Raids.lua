-- The raids of WoW Forever: size, artwork, accent colour and how the Group Finder names them.
local _, ns = ...

local Raids = {}
ns.Raids = Raids

-- `match`: pieces of the raid's name, lowercase, as the Group Finder and the zone write it in
-- English and Spanish.
Raids.LIST = {
  {
    id = "onyxia",
    name = "Onyxia's Lair",
    short = "Onyxia",
    size = 40,
    art = "Onyxia",
    accent = "ff8a7d",
    match = { "onyxia" },
  },
  {
    id = "hyjal",
    name = "Hyjal Summit",
    short = "Hyjal",
    size = 20,
    art = "Hyjal",
    accent = "f6a58f",
    match = { "hyjal" },
  },
  {
    id = "barrow",
    name = "The Barrow Deeps",
    short = "Barrow Deeps",
    size = 10,
    art = "Barrow",
    accent = "7cc8ff",
    match = { "barrow deeps", "túmulo", "tumulo" },
  },
}

---@param id string
---@return table the first raid when unknown
function Raids.get(id)
  for _, raid in ipairs(Raids.LIST) do
    if raid.id == id then
      return raid
    end
  end
  return Raids.LIST[1]
end

---The raid a zone or Group Finder activity name stands for.
---@param name any
---@return table|nil
function Raids.find(name)
  if type(name) ~= "string" then
    return nil
  end
  local lower = name:lower()
  for _, raid in ipairs(Raids.LIST) do
    for _, piece in ipairs(raid.match) do
      if lower:find(piece, 1, true) then
        return raid
      end
    end
  end
  return nil
end

return Raids
