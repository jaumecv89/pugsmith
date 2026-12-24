-- What the game says about loot: corpses the player opens, items Alt+clicked, /roll lines, and how
-- long each item can still be traded.
local _, ns = ...

local LootWatch = {}
ns.LootWatch = LootWatch

local readable = ns.Group.readable
local ITEM_SLOT = 1
local INTERVAL = 15

local lastBoss

local function lootItem(slot)
  if GetLootSlotType and GetLootSlotType(slot) ~= ITEM_SLOT then
    return nil
  end
  local id = ns.Items.idFromLink(GetLootSlotLink(slot))
  local _, name, _, _, quality = GetLootSlotInfo(slot)
  if not id or not readable(quality) or quality < PugilistDB.settings.minQuality then
    return nil
  end
  return ns.Items.info(id, { name = readable(name) and name or nil, quality = quality })
end

ns.Events.on("LOOT_OPENED", function()
  if not ns.LootMaster.running() then
    return
  end
  local items, source = {}, nil
  for slot = 1, GetNumLootItems() do
    local item = lootItem(slot)
    if item then
      items[#items + 1] = item
      local guid = GetLootSourceInfo and GetLootSourceInfo(slot)
      source = source or (readable(guid) and guid) or nil
    end
  end
  if #items > 0 then
    ns.LootMaster.addLooted(source or ("boss:" .. (lastBoss or "?")), items, lastBoss)
  end
end)

ns.Events.on("ENCOUNTER_END", function(_, _, name, _, _, success)
  if readable(success) and success == 1 and readable(name) then
    lastBoss = name
  end
end)

if hooksecurefunc and HandleModifiedItemClick then
  hooksecurefunc("HandleModifiedItemClick", function(link)
    if IsAltKeyDown() and PugilistDB and ns.LootMaster.running() then
      ns.LootMaster.addLink(link)
    end
  end)
end

local rollPattern
ns.Events.on("CHAT_MSG_SYSTEM", function(_, text)
  if not ns.LootMaster.rolling() or not readable(text) then
    return
  end
  rollPattern = rollPattern or ns.RollText.pattern(RANDOM_ROLL_RESULT or "%s rolls %d (%d-%d)")
  local name, value, min, max = ns.RollText.parse(text, rollPattern)
  if name then
    ns.LootMaster.rolled(name, value, min, max)
  end
end)

local tradePattern
local function readTradeTime(bag, slot)
  if not (C_TooltipInfo and C_TooltipInfo.GetBagItem) then
    return nil
  end
  if not tradePattern then
    local format = BIND_TRADE_TIME_REMAINING
    tradePattern = type(format) == "string" and ns.RollText.pattern(format) or "for the next (.+)%."
  end
  local data = C_TooltipInfo.GetBagItem(bag, slot)
  for _, line in ipairs(data and data.lines or {}) do
    if readable(line.leftText) then
      local left = line.leftText:match(tradePattern)
      if left then
        return ns.Loot.parseTime(left)
      end
    end
  end
end

-- One bag copy per drop still to hand out.
local function readBags()
  local wanted = {}
  for _, drop in ipairs(ns.LootMaster.pending()) do
    wanted[drop.item.id] = wanted[drop.item.id] or {}
    table.insert(wanted[drop.item.id], drop)
  end
  if not next(wanted) or not (C_Container and C_Container.GetContainerItemID) then
    return
  end
  for bag = 0, NUM_BAG_SLOTS or 4 do
    for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
      local id = C_Container.GetContainerItemID(bag, slot)
      local drops = id and wanted[id]
      if drops and #drops > 0 then
        local left = readTradeTime(bag, slot)
        if left then
          table.remove(drops, 1).tradeUntil = time() + left
        end
      end
    end
  end
end

---Starts reading the trade time of the items in the bags.
function LootWatch.start()
  C_Timer.NewTicker(INTERVAL, function()
    if not ns.Simulator.active and ns.LootMaster.running() and not InCombatLockdown() then
      readBags()
      ns.Events.send("LOOT")
    end
  end)
end

return LootWatch
