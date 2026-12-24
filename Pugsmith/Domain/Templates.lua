-- The messages Pugsmith sends: default texts in English and Spanish, filling in %variables%, and
-- cutting what does not fit in one chat message.
local _, ns = ...

local Templates = {}
ns.Templates = Templates

Templates.MAX_BYTES = 255

-- Every message, in the order the Messages tab lists them.
Templates.ORDER = {
  "advert",
  "note",
  "scout",
  "ask",
  "invite",
  "full",
  "low",
  "grouped",
  "need",
  "sr",
  "hr",
  "loot",
  "time",
  "rules",
  "srpost",
  "remind",
  "rollsr",
  "rollopen",
  "rollfree",
  "award",
}

Templates.VARIABLES = {
  "raid",
  "size",
  "count",
  "need",
  "loot",
  "sr",
  "hr",
  "minscore",
  "time",
  "missing",
  "role",
  "item",
  "players",
  "player",
}

-- The variables that only mean something in some messages; the rest work in all of them.
local ONLY_IN = {
  missing = { ask = true },
  item = { rollsr = true, rollopen = true, rollfree = true, award = true },
  players = { rollsr = true },
  player = { award = true },
  role = {},
}
for _, kind in ipairs({
  "scout",
  "ask",
  "invite",
  "full",
  "low",
  "grouped",
  "need",
  "sr",
  "hr",
  "loot",
  "time",
}) do
  ONLY_IN.role[kind], ONLY_IN.player[kind] = true, true
end

---The variables a message can use.
---@param kind string
---@return table<string, boolean>
function Templates.usable(kind)
  local usable = {}
  for _, name in ipairs(Templates.VARIABLES) do
    usable[name] = not ONLY_IN[name] or ONLY_IN[name][kind] == true
  end
  return usable
end

Templates.DEFAULTS = {
  en = {
    advert = "LFM %raid% (%count%/%size%) - need %need% - %loot% - whisper class, spec and GS",
    note = "LFM %raid% - %loot% - w me class + GS",
    scout = "Hi! Want to join %raid%? %count%/%size%, %loot%. Whisper me your spec and GS for an invite",
    ask = "Hi! What's your %missing%?",
    invite = "Inviting! %loot% %sr%",
    full = "Sorry, we are full on %role% right now. I'll whisper you if a spot opens",
    low = "Sorry, we are asking for %minscore%+ GS for this run",
    grouped = "You are in a group: leave it and whisper me inv",
    need = "%raid% %count%/%size%, we need %need%",
    sr = "Soft reserve here: %sr%",
    hr = "Hard reserved: %hr%",
    loot = "Loot: %loot%",
    time = "We start %time%. Right now %count%/%size%, need %need%",
    rules = "Loot rules: %loot%. %sr%",
    srpost = "Soft reserve before we start: %sr%",
    remind = "You have no soft reserve yet: %sr%",
    rollsr = "%item% is soft reserved: %players% /roll",
    rollopen = "%item% - /roll for main spec, /roll 99 for off spec",
    rollfree = "%item% - everybody /roll",
    award = "%item% goes to %player%",
  },
  es = {
    advert = "LFM %raid% (%count%/%size%) - buscamos %need% - %loot% - susurra clase, spec y GS",
    note = "LFM %raid% - %loot% - susurra clase + GS",
    scout = "¡Hola! ¿Te vienes a %raid%? %count%/%size%, %loot%. Susúrrame spec y GS y te invito",
    ask = "¡Hola! ¿Me dices %missing%?",
    invite = "¡Te invito! %loot% %sr%",
    full = "Perdona, ahora mismo no queda hueco de %role%. Te susurro si se libra uno",
    low = "Perdona, para esta raid pedimos %minscore%+ de GS",
    grouped = "Estás en un grupo: sal y susúrrame inv",
    need = "%raid% %count%/%size%, buscamos %need%",
    sr = "Haz tu reserva aquí: %sr%",
    hr = "Reservado por la raid: %hr%",
    loot = "Loot: %loot%",
    time = "Empezamos %time%. Ahora mismo %count%/%size%, buscamos %need%",
    rules = "Reglas de loot: %loot%. %sr%",
    srpost = "Haz tu reserva antes de empezar: %sr%",
    remind = "Todavía no tienes reserva: %sr%",
    rollsr = "%item% está reservado: %players% /roll",
    rollopen = "%item% - /roll para main spec, /roll 99 para off spec",
    rollfree = "%item% - /roll todos",
    award = "%item% es para %player%",
  },
}

---Words the variables are written with.
Templates.WORDS = {
  en = {
    TANK = { "tank", "tanks" },
    HEALER = { "healer", "healers" },
    DAMAGER = { "dps", "dps" },
    MELEE = { "melee dps", "melee dps" },
    RANGED = { "ranged dps", "ranged dps" },
    none = "nobody else",
    spec = "class and role",
    reach = "spec, melee or ranged",
    score = "gear score",
    achievement = "achievement link",
    ["and"] = " and ",
    soon = "as soon as we are full",
    nothing = "nothing",
    msos = "MS > OS",
    plus = "+1",
    council = "loot council",
    free = "free roll",
  },
  es = {
    TANK = { "tanque", "tanques" },
    HEALER = { "healer", "healers" },
    DAMAGER = { "dps", "dps" },
    MELEE = { "dps melee", "dps melee" },
    RANGED = { "dps ranged", "dps ranged" },
    none = "a nadie más",
    spec = "clase y rol",
    reach = "spec, melee o ranged",
    score = "gear score",
    achievement = "el logro",
    ["and"] = " y ",
    soon = "en cuanto estemos todos",
    nothing = "nada",
    msos = "MS > OS",
    plus = "+1",
    council = "loot council",
    free = "tirada libre",
  },
}

---The loot rules in a few words: "2 SR, MS > OS, HR: Head of Onyxia".
---@param plan table
---@param language string
---@return string
function Templates.lootText(plan, language)
  local words = Templates.WORDS[language]
  local parts = {}
  if plan.loot == "softres" then
    parts[#parts + 1] = plan.reserves .. " SR"
  end
  if plan.loot == "softres" or plan.loot == "msos" then
    parts[#parts + 1] = words.msos .. (plan.plusOne and " " .. words.plus or "")
  else
    parts[#parts + 1] = words[plan.loot]
  end
  if plan.hardReserve ~= "" then
    parts[#parts + 1] = "HR: " .. plan.hardReserve
  end
  return table.concat(parts, ", ")
end

---Fills %variables% in. An unknown one stays as typed; one without a value disappears together
---with the separator before it.
---@param template string
---@param values table<string, string|number>
---@return string
function Templates.fill(template, values)
  local text = template:gsub("%%(%a+)%%", function(name)
    local value = values[name]
    if value == nil then
      return nil
    end
    return value == "" and "\1" or tostring(value)
  end)
  text = text:gsub("%s*%-%s*\1", ""):gsub("%s*\1", "")
  return (text:gsub("%s+", " "):gsub("^%s", ""):gsub("%s$", ""))
end

---Cuts a text into chat messages of at most 255 bytes, at a space, and never inside an item link
---or a UTF-8 letter.
---@param text string
---@return string[]
function Templates.split(text)
  local pieces = {}
  while #text > Templates.MAX_BYTES do
    local cut
    local position = 1
    while true do
      local space = text:find(" ", position, true)
      if not space or space > Templates.MAX_BYTES + 1 then
        break
      end
      local _, opened = text:sub(1, space):gsub("|H", "")
      local _, ends = text:sub(1, space):gsub("|h", "")
      if ends >= opened * 2 then
        cut = space
      end
      position = space + 1
    end
    if cut and cut > 1 then
      pieces[#pieces + 1] = text:sub(1, cut - 1)
      text = text:sub(cut + 1)
    else
      cut = Templates.MAX_BYTES
      while cut > 1 and text:byte(cut + 1) >= 128 and text:byte(cut + 1) < 192 do
        cut = cut - 1
      end
      pieces[#pieces + 1] = text:sub(1, cut)
      text = text:sub(cut + 1)
    end
  end
  if text ~= "" then
    pieces[#pieces + 1] = text
  end
  return pieces
end

return Templates
