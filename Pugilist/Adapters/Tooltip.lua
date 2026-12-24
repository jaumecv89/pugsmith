-- "Reserved by …" on item tooltips while a soft reserve list is loaded.
local _, ns = ...

local Tooltip = {}
ns.Tooltip = Tooltip

local MAX_NAMES = 8

local function addLines(tooltip, data)
  if not PugilistDB or not PugilistDB.settings.tooltips or not PugilistDB.softres then
    return
  end
  local id = data and data.id
  if not ns.Group.readable(id) then
    return
  end
  local hard = PugilistDB.softres.hard[id]
  local holders = ns.LootMaster.holders(id)
  if hard then
    tooltip:AddLine(ns.L["Hard reserved"] .. (hard ~= "" and ": " .. hard or ""), 0.95, 0.77, 0.43)
  end
  if #holders == 0 then
    return
  end
  local names = {}
  for index, holder in ipairs(holders) do
    if index > MAX_NAMES then
      names[#names + 1] = "+" .. (#holders - MAX_NAMES)
      break
    end
    local color = ns.Theme.escape({ ns.Widgets.classColor(holder.class) })
    names[#names + 1] = color
      .. holder.name
      .. "|r"
      .. (holder.count > 1 and " x" .. holder.count or "")
  end
  tooltip:AddLine(ns.L["Reserved by"] .. " " .. table.concat(names, ", "), 1, 1, 1, true)
end

function Tooltip.start()
  if TooltipDataProcessor and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, addLines)
  end
end

return Tooltip
