-- Item data from the client. Items the client has not cached yet come back with a stand-in name
-- and are requested; "ITEM_INFO" is sent when one arrives so windows can redraw.
local _, ns = ...

local Items = {}
ns.Items = Items

local requested = {}

-- C_Item on current clients; the old globals as a fallback in case Forever lacks one.
local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local getIcon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
local requestLoad = C_Item and C_Item.RequestLoadItemDataByID
local qualityColor = (C_Item and C_Item.GetItemQualityColor) or GetItemQualityColor

local function readable(value)
  return value ~= nil and not (issecretvalue and issecretvalue(value))
end

---The item id inside an item link, or nil.
---@param link string|nil
---@return number|nil
function Items.idFromLink(link)
  if type(link) ~= "string" or (issecretvalue and issecretvalue(link)) then
    return nil
  end
  return tonumber(link:match("item:(%d+)"))
end

---Item data: { id, name, link, icon, quality, equipLoc, subType, loaded }.
---@param id number
---@param fallback table|nil { name, quality } used until the client knows the item
---@return table
function Items.info(id, fallback)
  local invented = ns.Simulator.active and ns.Simulator.item(id)
  if invented then
    return invented
  end
  local name, link, quality, _, _, _, subType, _, equipLoc, icon = getInfo(id)
  if readable(name) then
    return {
      id = id,
      name = name,
      link = link,
      quality = quality,
      icon = icon,
      equipLoc = equipLoc,
      subType = subType,
      loaded = true,
    }
  end
  if not requested[id] then
    requested[id] = true
    if requestLoad then
      requestLoad(id)
    end
  end
  return {
    id = id,
    name = fallback and fallback.name or ("item:" .. id),
    quality = fallback and fallback.quality or 4,
    icon = getIcon and getIcon(id) or nil,
    loaded = false,
  }
end

---Fills in an item table once the client has the data. Returns true when it changed.
---@param item table
---@return boolean
function Items.refresh(item)
  if item.loaded then
    return false
  end
  local fresh = Items.info(item.id, item)
  if not fresh.loaded then
    return false
  end
  for key, value in pairs(fresh) do
    item[key] = value
  end
  return true
end

---Text that shows the item: its link when known, else its name in the quality colour.
---@param item table
---@return string
function Items.text(item)
  if item.link then
    return item.link
  end
  return Items.qualityEscape(item.quality) .. "[" .. item.name .. "]|r"
end

---@param quality number|nil
---@return number r
---@return number g
---@return number b
function Items.qualityColor(quality)
  local r, g, b
  if qualityColor then
    r, g, b = qualityColor(quality or 4)
  end
  if type(r) == "number" then
    return r, g, b
  end
  return 0.64, 0.21, 0.93
end

---@param quality number|nil
---@return string
function Items.qualityEscape(quality)
  local r, g, b = Items.qualityColor(quality)
  local function byte(value)
    return math.floor(value * 255 + 0.5)
  end
  return string.format("|cff%02x%02x%02x", byte(r), byte(g), byte(b))
end

ns.Events.on("GET_ITEM_INFO_RECEIVED", function(_, id)
  if requested[id] then
    ns.Events.send("ITEM_INFO", id)
  end
end)

return Items
