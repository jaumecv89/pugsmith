-- Hands out the loot: soft reserves, the night's drops and the open roll.
local _, ns = ...

local LootMaster = {}
ns.LootMaster = LootMaster

local COUNTDOWN = 3

local round
local view, viewStale = nil, true

local function db()
  return PugsmithDB
end

local function changed()
  ns.Events.send("LOOT")
end

---@return boolean a loot session is open
function LootMaster.running()
  return db() ~= nil and db().session ~= nil
end

---@return table|nil
function LootMaster.session()
  return db().session
end

function LootMaster.startSession()
  if not db().session then
    db().session = ns.Loot.newSession(db().plan.raid, time())
    changed()
  end
end

---Closes the night. The export is taken before from the Loot tab.
function LootMaster.endSession()
  db().session = nil
  LootMaster.cancelRoll()
  changed()
end

---@return table[] drops still to hand out
function LootMaster.pending()
  return db().session and ns.Loot.list(db().session, "pending") or {}
end

---@param source string
---@param items table[]
---@param boss string|nil
function LootMaster.addLooted(source, items, boss)
  if #ns.Loot.addDrops(db().session, source, items, boss, time()) > 0 then
    changed()
  end
end

---@param link string
function LootMaster.addLink(link)
  local id = ns.Items.idFromLink(link)
  if not id then
    return
  end
  local item = ns.Items.info(id)
  item.link = item.link or link
  ns.Loot.addDrops(db().session, nil, { item }, nil, time())
  print(string.format(ns.L["%s: %s added to hand out."], ns.BRAND, ns.Items.text(item)))
  changed()
end

-- Unpacks the softres.it export: base64, zlib, JSON.
local function unpackExport(text)
  local util = C_EncodingUtil
  if not (util and util.DecodeBase64 and util.DecompressString) then
    return nil
  end
  local ok, packed = pcall(util.DecodeBase64, text)
  if not ok or type(packed) ~= "string" then
    return nil
  end
  local method = Enum and Enum.CompressionMethod and Enum.CompressionMethod.Zlib
  local fine, json = pcall(util.DecompressString, packed, method)
  if fine and type(json) == "string" then
    return json
  end
end

---Reads a pasted export: softres.it's "Gargul" text, its JSON, or its CSV.
---@param text string
---@return boolean
function LootMaster.import(text)
  text = strtrim(text)
  local softres
  if text:sub(1, 1) == "{" then
    softres = ns.SoftRes.fromExport((ns.Json.decode(text)))
  elseif text:find(",", 1, true) then
    softres = ns.SoftRes.fromCsv(text)
  else
    local json = unpackExport((text:gsub("%s", "")))
    softres = json and ns.SoftRes.fromExport((ns.Json.decode(json)))
  end
  if not softres then
    return false
  end
  softres.importedAt = time()
  db().softres = softres
  wipe(db().links)
  if db().plan.loot ~= "softres" then
    ns.Recruiter.setPlan("loot", "softres")
  end
  if softres.url ~= "" and db().plan.srLink == "" then
    ns.Recruiter.setPlan("srLink", softres.url)
  end
  viewStale = true
  changed()
  return true
end

function LootMaster.clearSoftres()
  db().softres = nil
  viewStale = true
  changed()
end

---The reserves matched with the raid, or nil without a list.
---@return table|nil
function LootMaster.view()
  if not db().softres then
    return nil
  end
  if viewStale or not view then
    view = ns.SoftRes.match(db().softres, ns.Group.roster(), db().links)
    viewStale = false
  end
  return view
end

---Who in the raid reserved an item; nobody when the raid does not use soft reserves.
---@param id number
---@return table[]
function LootMaster.holders(id)
  if db().plan.loot ~= "softres" then
    return {}
  end
  local current = LootMaster.view()
  return current and current.byItem[id] or {}
end

---Says that a name on the list is this raider.
---@param exportName string
---@param key string
function LootMaster.link(exportName, key)
  db().links[exportName:lower()] = key
  viewStale = true
  changed()
end

---Whispers the list's link to everybody in the raid without a reserve.
---@return number whispered
function LootMaster.remind()
  local current = LootMaster.view()
  local roster = ns.Group.roster()
  local sent = 0
  for _, key in ipairs(current and current.missing or {}) do
    local member = roster[key]
    if
      member
      and not member.me
      and ns.Chat.whisper(member.name, ns.Recruiter.message("remind"))
    then
      sent = sent + 1
    end
  end
  return sent
end

---@return table|nil the open or just closed round
function LootMaster.round()
  return round
end

---@return boolean
function LootMaster.rolling()
  return round ~= nil and round.open
end

---Opens a roll. With reserves in the raid only their owners roll; a lone one needs no roll.
---@param dropId number
---@param everybody boolean|nil ignore the reserves
function LootMaster.roll(dropId, everybody)
  local drop = db().session and ns.Loot.find(db().session, dropId)
  if not drop or drop.status ~= "pending" then
    return
  end
  local holders = everybody and {} or LootMaster.holders(drop.item.id)
  round = {
    drop = drop,
    rolls = {},
    used = {},
    open = true,
    free = db().plan.loot == "free",
    endsAt = GetTime() + db().settings.rollSeconds,
    seconds = db().settings.rollSeconds,
    said = COUNTDOWN + 1,
  }
  local text = ns.Items.text(drop.item)
  if #holders > 0 then
    round.holders = {}
    local names = {}
    for _, holder in ipairs(holders) do
      round.holders[holder.key] = holder.count
      names[#names + 1] = holder.name .. (holder.count > 1 and " x" .. holder.count or "")
    end
    ns.Chat.group(
      ns.Recruiter.message("rollsr", { item = text, players = table.concat(names, ", ") }),
      true
    )
  else
    ns.Chat.group(
      ns.Recruiter.message(round.free and "rollfree" or "rollopen", { item = text }),
      true
    )
  end
  ns.Events.send("ROUND")
end

---A /roll seen in chat.
function LootMaster.rolled(name, value, min, max)
  if not LootMaster.rolling() then
    return
  end
  local key = ns.Group.key(name)
  if key and ns.Loot.addRoll(round, key, ns.Group.clean(name), value, min, max) then
    ns.Events.send("ROUND")
  end
end

---The +1 of each player, or nil when the raid does not count them.
---@return table<string, number>|nil
function LootMaster.plus()
  local plan = db().plan
  local counts = plan.plusOne and (plan.loot == "softres" or plan.loot == "msos")
  return counts and db().session and ns.Loot.plusOnes(db().session) or nil
end

---@return table[] ranked
---@return boolean tie
function LootMaster.ranking()
  if not round then
    return {}, false
  end
  return ns.Loot.rank(round.rolls, LootMaster.plus())
end

function LootMaster.closeRoll()
  if round then
    round.open = false
    ns.Events.send("ROUND")
  end
end

---Forgets the round without giving anything.
function LootMaster.cancelRoll()
  round = nil
  ns.Events.send("ROUND")
end

---Gives a drop.
---@param dropId number
---@param key string
---@param kind string "SR", "MS", "OS", "ROLL" or "GIVEN"
---@param value number|nil
function LootMaster.award(dropId, key, kind, value)
  local drop = db().session and ns.Loot.find(db().session, dropId)
  local member = ns.Group.roster()[key]
  if not drop or not member then
    return
  end
  local winner = { key = key, name = member.name, class = member.class }
  ns.Loot.award(drop, winner, kind, value, time())
  ns.Chat.group(
    ns.Recruiter.message("award", { item = ns.Items.text(drop.item), player = member.name })
  )
  if round and round.drop == drop then
    round = nil
    ns.Events.send("ROUND")
  end
  changed()
end

---@param dropId number
function LootMaster.disenchant(dropId)
  local drop = ns.Loot.find(db().session, dropId)
  if drop then
    ns.Loot.award(drop, nil, "DE", nil, time())
    changed()
  end
end

---@param dropId number
function LootMaster.undo(dropId)
  local drop = ns.Loot.find(db().session, dropId)
  if drop then
    ns.Loot.undo(drop)
    changed()
  end
end

---Takes a drop added by mistake off the list.
---@param dropId number
function LootMaster.remove(dropId)
  for index, drop in ipairs(db().session.drops) do
    if drop.id == dropId then
      table.remove(db().session.drops, index)
      if round and round.drop == drop then
        round = nil
        ns.Events.send("ROUND")
      end
      changed()
      return
    end
  end
end

---Counts the open roll down.
function LootMaster.tick()
  if not LootMaster.rolling() then
    return
  end
  local left = math.ceil(round.endsAt - GetTime())
  if left <= 0 then
    LootMaster.closeRoll()
  elseif left <= COUNTDOWN and left < round.said then
    round.said = left
    ns.Chat.group(left .. "...")
  end
end

ns.Events.subscribe("ROSTER", function()
  viewStale = true
  if db() then
    changed()
  end
end)

return LootMaster
