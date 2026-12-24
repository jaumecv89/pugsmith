-- Reads what a pug whispers: class, spec, role, gear score, a linked achievement, and what they
-- ask for. English and Spanish. It never guesses a class from a spec two classes share.
local _, ns = ...

local WhisperParser = {}
ns.WhisperParser = WhisperParser

local MIN_SCORE, MAX_SCORE = 200, 9999
-- A message this short that names a topic ("sr", "loot rules") is a question even without "?".
local SHORT_WORDS = 3

local CLASS_WORDS = {
  WARRIOR = { "warrior", "warr", "war", "warri", "guerrero", "guerrera", "guerre" },
  PALADIN = { "paladin", "pala", "pally", "pal", "palading", "paly" },
  HUNTER = { "hunter", "hunt", "huntard", "cazador", "cazadora", "caza" },
  ROGUE = { "rogue", "rog", "rouge", "picaro", "picara" },
  PRIEST = { "priest", "sacerdote", "sacer", "sacerdotisa" },
  SHAMAN = { "shaman", "sham", "shammy", "shamy", "chaman", "chami" },
  MAGE = { "mage", "mago", "maga" },
  WARLOCK = { "warlock", "lock", "wlock", "wl", "brujo", "bruja" },
  DRUID = { "druid", "dudu", "drood", "druida" },
}

-- Whole words that name a spec. `class` only when no other class has the spec.
local SPEC_WORDS = {
  prot = { spec = "Protection", role = "TANK" },
  protection = { spec = "Protection", role = "TANK" },
  proteccion = { spec = "Protection", role = "TANK" },
  ppal = { spec = "Protection", role = "TANK", class = "PALADIN" },
  fury = { spec = "Fury", role = "DAMAGER", class = "WARRIOR" },
  furia = { spec = "Fury", role = "DAMAGER", class = "WARRIOR" },
  arms = { spec = "Arms", role = "DAMAGER", class = "WARRIOR" },
  armas = { spec = "Arms", role = "DAMAGER", class = "WARRIOR" },
  holy = { spec = "Holy", role = "HEALER" },
  sagrado = { spec = "Holy", role = "HEALER" },
  hpal = { spec = "Holy", role = "HEALER", class = "PALADIN" },
  hpala = { spec = "Holy", role = "HEALER", class = "PALADIN" },
  hpally = { spec = "Holy", role = "HEALER", class = "PALADIN" },
  ret = { spec = "Retribution", role = "DAMAGER", class = "PALADIN" },
  retri = { spec = "Retribution", role = "DAMAGER", class = "PALADIN" },
  retribution = { spec = "Retribution", role = "DAMAGER", class = "PALADIN" },
  retry = { spec = "Retribution", role = "DAMAGER", class = "PALADIN" },
  repre = { spec = "Retribution", role = "DAMAGER", class = "PALADIN" },
  hpriest = { spec = "Holy", role = "HEALER", class = "PRIEST" },
  disc = { spec = "Discipline", role = "HEALER", class = "PRIEST" },
  disci = { spec = "Discipline", role = "HEALER", class = "PRIEST" },
  shadow = { spec = "Shadow", role = "DAMAGER", class = "PRIEST" },
  sombra = { spec = "Shadow", role = "DAMAGER", class = "PRIEST" },
  spriest = { spec = "Shadow", role = "DAMAGER", class = "PRIEST" },
  resto = { spec = "Restoration", role = "HEALER" },
  restoration = { spec = "Restoration", role = "HEALER" },
  resta = { spec = "Restoration", role = "HEALER" },
  rsham = { spec = "Restoration", role = "HEALER", class = "SHAMAN" },
  rshaman = { spec = "Restoration", role = "HEALER", class = "SHAMAN" },
  rdruid = { spec = "Restoration", role = "HEALER", class = "DRUID" },
  tree = { spec = "Restoration", role = "HEALER", class = "DRUID" },
  ele = { spec = "Elemental", role = "DAMAGER", class = "SHAMAN" },
  elemental = { spec = "Elemental", role = "DAMAGER", class = "SHAMAN" },
  enh = { spec = "Enhancement", role = "DAMAGER", class = "SHAMAN" },
  enha = { spec = "Enhancement", role = "DAMAGER", class = "SHAMAN" },
  enhance = { spec = "Enhancement", role = "DAMAGER", class = "SHAMAN" },
  enhancement = { spec = "Enhancement", role = "DAMAGER", class = "SHAMAN" },
  mejora = { spec = "Enhancement", role = "DAMAGER", class = "SHAMAN" },
  boomkin = { spec = "Balance", role = "DAMAGER", class = "DRUID" },
  boomy = { spec = "Balance", role = "DAMAGER", class = "DRUID" },
  moonkin = { spec = "Balance", role = "DAMAGER", class = "DRUID" },
  balance = { spec = "Balance", role = "DAMAGER", class = "DRUID" },
  equilibrio = { spec = "Balance", role = "DAMAGER", class = "DRUID" },
  bear = { spec = "Feral", role = "TANK", class = "DRUID" },
  oso = { spec = "Feral", role = "TANK", class = "DRUID" },
  cat = { spec = "Feral", role = "DAMAGER", class = "DRUID" },
  -- Bear or cat: the role is asked.
  feral = { spec = "Feral", class = "DRUID" },
  bm = { spec = "Beast Mastery", role = "DAMAGER", class = "HUNTER" },
  mm = { spec = "Marksmanship", role = "DAMAGER", class = "HUNTER" },
  marksman = { spec = "Marksmanship", role = "DAMAGER", class = "HUNTER" },
  survival = { spec = "Survival", role = "DAMAGER", class = "HUNTER" },
  frost = { spec = "Frost", role = "DAMAGER", class = "MAGE" },
  fire = { spec = "Fire", role = "DAMAGER", class = "MAGE" },
  arcane = { spec = "Arcane", role = "DAMAGER", class = "MAGE" },
  affli = { spec = "Affliction", role = "DAMAGER", class = "WARLOCK" },
  affliction = { spec = "Affliction", role = "DAMAGER", class = "WARLOCK" },
  destro = { spec = "Destruction", role = "DAMAGER", class = "WARLOCK" },
  destruction = { spec = "Destruction", role = "DAMAGER", class = "WARLOCK" },
  demo = { spec = "Demonology", role = "DAMAGER", class = "WARLOCK" },
}

local ROLE_WORDS = {
  TANK = { "tank", "tanks", "tanque", "tanke", "tanking", "mt", "ot", "offtank", "maintank" },
  HEALER = {
    "heal",
    "heals",
    "healer",
    "healing",
    "healz",
    "heler",
    "cura",
    "curar",
    "sanador",
    "sanadora",
    "healear",
  },
  DAMAGER = { "dps", "dd", "dmg", "damage", "deeps", "rdps", "mdps", "caster" },
}

local REACH_WORDS = {
  MELEE = { "melee", "mele", "mdps", "meele" },
  RANGED = { "ranged", "range", "rdps", "caster", "distancia" },
}

---Classes with a single raid role: nobody needs to ask them.
WhisperParser.ONLY_DAMAGE = { MAGE = true, ROGUE = true, HUNTER = true, WARLOCK = true }

-- Topics somebody may ask about, in the order they are answered.
local TOPIC_WORDS = {
  { "sr", { "sr", "softres", "softreserve", "softreserves", "srs", "reserva", "reservas" } },
  { "hr", { "hr", "hardres", "hardreserve", "hardreserved", "hrs" } },
  { "loot", { "loot", "lootrules", "rules", "msos", "botin", "reglas" } },
  { "time", { "when", "time", "start", "starting", "pull", "cuando", "hora", "empezais" } },
  { "need", { "need", "needed", "lfm", "spot", "spots", "room", "full", "falta", "hueco" } },
}

local INVITE_WORDS = { "inv", "invite", "invi", "invitar", "invita", "invitame", "summon" }
local YES_WORDS =
  { "yes", "ye", "yep", "yeah", "yea", "sure", "ok", "okay", "si", "vale", "claro", "dale" }

local function lookup(groups)
  local map = {}
  for value, words in pairs(groups) do
    for _, word in ipairs(words) do
      map[word] = value
    end
  end
  return map
end

local function set(words)
  local result = {}
  for _, word in ipairs(words) do
    result[word] = true
  end
  return result
end

local CLASS_OF, ROLE_OF = lookup(CLASS_WORDS), lookup(ROLE_WORDS)
local REACH_OF = lookup(REACH_WORDS)
local INVITE, YES = set(INVITE_WORDS), set(YES_WORDS)
local TOPIC_OF = {}
for _, topic in ipairs(TOPIC_WORDS) do
  for _, word in ipairs(topic[2]) do
    TOPIC_OF[word] = topic[1]
  end
end

local ACCENTS = {
  ["á"] = "a",
  ["é"] = "e",
  ["í"] = "i",
  ["ó"] = "o",
  ["ú"] = "u",
  ["Á"] = "a",
  ["É"] = "e",
  ["Í"] = "i",
  ["Ó"] = "o",
  ["Ú"] = "u",
  ["ñ"] = "n",
}

local function plain(text)
  -- Links first: their hidden part is full of numbers.
  local clean = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:]*:", ""):gsub("|r", "")
  clean = clean:gsub("|H.-|h.-|h", " ")
  for accent, letter in pairs(ACCENTS) do
    clean = clean:gsub(accent, letter)
  end
  return clean:lower()
end

local SCORE_PATTERNS = {
  "gearscore%s*[:=]?%s*(%d+)",
  "%f[%a]gs%s*[:=]?%s*(%d+)",
  "(%d+)%+?%s*gearscore",
  "(%d+)%+?%s*gs%f[%A]",
}

local function inRange(value)
  value = tonumber(value)
  if value and value >= MIN_SCORE and value <= MAX_SCORE then
    return value
  end
end

-- "gs 812", "812gs", or a lone number when the player was just asked for it.
local function readScore(clean, expectsScore)
  for _, pattern in ipairs(SCORE_PATTERNS) do
    local score = inRange(clean:match(pattern))
    if score then
      return score
    end
  end
  if expectsScore then
    for number in clean:gmatch("%d+") do
      local score = inRange(number)
      if score then
        return score
      end
    end
  end
end

---Reads one whisper.
---@param text string
---@param expects table|nil { score = boolean } what the player was just asked
---@return table { class, spec, role, reach, score, achievement, invite, yes, no, topics, applies }
function WhisperParser.parse(text, expects)
  local result = { topics = {} }
  if type(text) ~= "string" then
    return result
  end
  result.achievement = text:find("|Hachievement:", 1, true) ~= nil
  local clean = plain(text)
  result.score = readScore(clean, expects and expects.score)

  local words, spec, no, topics = 0, nil, false, {}
  for word in clean:gmatch("[%a\128-\255]+") do
    words = words + 1
    result.class = result.class or CLASS_OF[word]
    result.role = result.role or ROLE_OF[word]
    result.reach = result.reach or REACH_OF[word]
    spec = spec or SPEC_WORDS[word]
    result.invite = result.invite or INVITE[word]
    result.yes = result.yes or YES[word]
    no = no or word == "no" or word == "nah" or word == "nope"
    if TOPIC_OF[word] then
      topics[TOPIC_OF[word]] = true
    end
  end
  if clean:match("^%s*%+%s*$") or clean:match("^%s*123%s*$") then
    result.invite = true
  end
  if spec then
    result.spec = spec.spec
    result.class = result.class or spec.class
    -- "prot warr dps?" is rare; "resto druid heal" is the norm: a role that is spelled out wins.
    result.role = result.role or spec.role
  end
  if result.reach then
    result.role = result.role or "DAMAGER"
  end
  if clean:find("?", 1, true) or words <= SHORT_WORDS then
    for _, topic in ipairs(TOPIC_WORDS) do
      if topics[topic[1]] then
        result.topics[#result.topics + 1] = topic[1]
      end
    end
  end
  -- "no thanks" is an answer, not an application; "need healer?" offers one.
  if no and words <= SHORT_WORDS then
    result.no, result.yes, result.invite = true, nil, nil
  end
  result.applies = (result.class or result.role or result.spec or result.score) ~= nil
    or result.achievement
    or result.invite == true
  return result
end

return WhisperParser
