-- Names the windows give to roles, statuses, classes and messages.
local _, ns = ...

local Words = {}
ns.Words = Words

local L = ns.L

local ROLES = { TANK = "Tanks", HEALER = "Healers", DAMAGER = "DPS" }
local ROLE = { TANK = "Tank", HEALER = "Healer", DAMAGER = "DPS" }

-- status -> text, badge tone
local STATUS = {
  chat = { "Whisper", "neutral" },
  asked = { "Asked", "neutral" },
  ready = { "Ready", "good" },
  invited = { "Invited", "zone" },
  joined = { "In the raid", "neutral" },
  waitlist = { "Waiting list", "warn" },
  low = { "Low GS", "warn" },
  grouped = { "In another group", "warn" },
  declined = { "Declined", "neutral" },
  contacted = { "Contacted", "zone" },
}

local MESSAGES = {
  advert = { "Channel ad", "Posted in the chosen channels with the Post button." },
  scout = { "First contact", "To a player from the Group Finder when you press Ask." },
  ask = { "Asking", "When somebody whispers without their role, GS or achievement." },
  invite = { "Invitation", "Sent together with the invitation." },
  full = { "Role full", "When there is no place left for their role." },
  low = { "Low GS", "When their GS is under the minimum." },
  grouped = { "In another group", "When the invitation fails because they are in a group." },
  need = { "Answer: what we need", 'To "need heals?", "any spot?".' },
  sr = { "Answer: soft reserve", 'To "sr?".' },
  hr = { "Answer: hard reserve", 'To "hr?".' },
  loot = { "Answer: loot", 'To "loot rules?".' },
  time = { "Answer: start time", 'To "when do you start?".' },
  rules = { "Loot rules for the raid", "Raid chat, with the Loot rules button." },
  remind = { "Reserve reminder", "To raiders without a soft reserve." },
  rollsr = { "Roll: reserved item", "Raid warning when a reserved item is rolled." },
  rollopen = { "Roll: open item", "Raid warning when anybody may roll." },
  award = { "Item given", "Raid chat when an item is given." },
}

---@param role string
---@return string "Tanks"
function Words.roles(role)
  return L[ROLES[role]]
end

---@param role string
---@return string "Tank"
function Words.role(role)
  return L[ROLE[role]]
end

---@param status string
---@return string text
---@return string tone
function Words.status(status)
  local entry = STATUS[status] or STATUS.chat
  return L[entry[1]], entry[2]
end

---@param kind string
---@return string name
---@return string when
function Words.message(kind)
  return L[MESSAGES[kind][1]], L[MESSAGES[kind][2]]
end

---The class in the client's language.
---@param classFile string|nil
---@return string
function Words.class(classFile)
  local names = LOCALIZED_CLASS_NAMES_MALE
  return classFile and (names and names[classFile] or classFile) or ""
end

---"3 tanks, 1 healer" in the window's language.
---@param needs table
---@return string
function Words.needs(needs)
  local words = ns.Templates.WORDS[ns.Locale.current == "esES" and "es" or "en"]
  return ns.Comp.needText(needs, words)
end

---"5 min" or "1 h 5 min".
---@param seconds number
---@return string
function Words.duration(seconds)
  local minutes = math.floor(seconds / 60)
  if minutes < 1 then
    return "< 1 min"
  elseif minutes >= 60 then
    return string.format("%d h %d min", math.floor(minutes / 60), minutes % 60)
  end
  return minutes .. " min"
end

return Words
