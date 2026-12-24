-- Fills the raid: keeps the plan, listens to whispers, asks, answers and invites. The rules are in
-- Domain/Applicants; this carries them out.
local _, ns = ...

local Recruiter = {}
ns.Recruiter = Recruiter

Recruiter.MODES = { "off", "reply", "invite" }

-- The autopilot survives a /reload, not a whole evening away.
local RESUME_WINDOW = 900
local JOINED_NOTE = "joined"

local applicants = {}
local lastPost = 0
local wasFull = false
local adReady = true

local function plan()
  return PugsmithDB.plan
end

local function settings()
  return PugsmithDB.settings
end

---@param key string|nil
---@return table|nil
function Recruiter.get(key)
  return key and applicants[key]
end

---@return table<string, table>
function Recruiter.all()
  return applicants
end

---@return string "off", "reply" or "invite"
function Recruiter.mode()
  return PugsmithCharDB.mode or "off"
end

---@param mode string
function Recruiter.setMode(mode)
  PugsmithCharDB.mode = mode
  PugsmithCharDB.modeAt = time()
  if mode ~= "off" then
    wasFull = Recruiter.needs().total == 0
  end
  ns.Events.send("RECRUIT")
end

---Called once the saved variables are loaded.
function Recruiter.start()
  if time() - (PugsmithCharDB.modeAt or 0) > RESUME_WINDOW then
    PugsmithCharDB.mode = "off"
  end
end

---@return table counts from Comp.count
function Recruiter.counts()
  return ns.Comp.count(ns.Group.members())
end

---@return table needs from Comp.needs
function Recruiter.needs()
  return ns.Comp.needs(plan(), Recruiter.counts())
end

---Changes the plan. A new raid brings its size, its own link and hard reserves; a new size its
---usual tanks and healers.
---@param field string
---@param value any
function Recruiter.setPlan(field, value)
  local current = plan()
  if field == "raid" and value ~= current.raid then
    local texts = PugsmithDB.raidTexts
    texts[current.raid] = { srLink = current.srLink, hardReserve = current.hardReserve }
    local own = texts[value] or {}
    current.srLink, current.hardReserve = own.srLink or "", own.hardReserve or ""
  end
  current[field] = value
  if field == "raid" then
    current.size = ns.Raids.get(value).size
    ns.Finder.clear()
  end
  if field == "raid" or field == "size" then
    current.tanks, current.healers = ns.Comp.defaults(current.size)
  end
  ns.Events.send("PLAN")
end

---The text of a message as the player wrote it, or the default one.
---@param kind string
---@return string
function Recruiter.template(kind)
  return PugsmithDB.templates[kind] or ns.Templates.DEFAULTS[settings().chatLanguage][kind]
end

---The soft reserve link, or "" when there is none or the raid hands its loot out otherwise.
---@return string
function Recruiter.link()
  return plan().loot == "softres" and plan().srLink or ""
end

---The values of every %variable% now.
---@param extra table|nil
---@return table
function Recruiter.values(extra)
  local current = plan()
  local language = settings().chatLanguage
  local words = ns.Templates.WORDS[language]
  local counts = Recruiter.counts()
  local values = {
    raid = ns.Raids.get(current.raid).short,
    size = current.size,
    count = counts.total,
    need = ns.Comp.needText(ns.Comp.needs(current, counts), words),
    loot = ns.Templates.lootText(current, language),
    sr = Recruiter.link(),
    hr = current.hardReserve ~= "" and current.hardReserve or words.nothing,
    minscore = current.minScore,
    time = current.startTime ~= "" and current.startTime or words.soon,
    missing = "",
    role = words.DAMAGER[1],
    item = "",
    players = "",
    player = "",
  }
  for name, value in pairs(extra or {}) do
    values[name] = value
  end
  return values
end

---A message ready to send.
---@param kind string
---@param extra table|nil
---@return string
function Recruiter.message(kind, extra)
  return ns.Templates.fill(Recruiter.template(kind), Recruiter.values(extra))
end

local function wordsFor(applicant, missing)
  local words = ns.Templates.WORDS[settings().chatLanguage]
  local asked = {}
  for _, what in ipairs(missing or {}) do
    asked[#asked + 1] = words[what]
  end
  local kind = applicant.role or "DAMAGER"
  if kind == "DAMAGER" and plan().reach ~= "ANY" then
    kind = ns.Comp.reach(applicant) or kind
  end
  return {
    missing = table.concat(asked, words["and"]),
    role = words[kind][1],
    player = applicant.name,
  }
end

local function reply(applicant, kind, missing)
  local now = time()
  local detail = missing and table.concat(missing, ",")
  if not ns.Applicants.mayReply(applicant, kind, now, detail) then
    return
  end
  if ns.Chat.whisper(applicant.name, Recruiter.message(kind, wordsFor(applicant, missing))) then
    ns.Applicants.replied(applicant, kind, now, detail)
  end
end

local function answerTopics(applicant, topics)
  local now = time()
  for _, topic in ipairs(topics) do
    -- No link yet: "sr?" is answered with the loot rules.
    local kind = topic == "sr" and Recruiter.link() == "" and "loot" or topic
    if ns.Applicants.mayAnswer(applicant, kind, now) then
      if ns.Chat.whisper(applicant.name, Recruiter.message(kind, wordsFor(applicant))) then
        applicant.topicAt[kind] = now
        ns.Applicants.replied(applicant, kind, now, tostring(now))
      end
      return
    end
  end
end

local function invite(applicant)
  applicant.status = "invited"
  applicant.invitedAt = time()
  ns.Inviter.invite(applicant.name)
end

local function listOf()
  local list = {}
  for _, applicant in pairs(applicants) do
    list[#list + 1] = applicant
  end
  return list
end

local function act(applicant)
  local mode = Recruiter.mode()
  local decision = ns.Applicants.decide(applicant, {
    plan = plan(),
    needs = Recruiter.needs(),
    held = ns.Applicants.held(listOf(), time(), applicant),
    mode = mode,
    caution = ns.Memory.standing(PugsmithDB.players[applicant.key]) < 0,
  })
  local before = applicant.status
  applicant.status = decision.status
  if
    decision.reply
    and (settings().tellFull or decision.reply == "ask" or decision.reply == "invite")
  then
    if mode ~= "off" then
      reply(applicant, decision.reply, decision.missing)
    end
  end
  if decision.invite then
    invite(applicant)
  elseif decision.status == "ready" and before ~= "ready" then
    ns.Events.send("READY", applicant)
  end
end

---Somebody whispered.
---@param name string
---@param text string
---@param class string|nil the class file the game reports
function Recruiter.heard(name, text, class)
  local key = ns.Group.key(name)
  if not key then
    return
  end
  local now = time()
  local applicant = applicants[key] or ns.Applicants.new(key, name, now)
  applicants[key] = applicant
  if class then
    applicant.class, applicant.classKnown = class, true
  end
  local expects = { score = applicant.status == "asked" and not applicant.score }
  local parsed = ns.WhisperParser.parse(text, expects)
  local member = ns.Group.roster()[key]
  ns.Applicants.learn(applicant, parsed, text, now)
  applicant.unread = true
  if member then
    applicant.status = "joined"
  elseif PugsmithDB.avoid[key] then
    applicant.status = "dismissed"
  elseif ns.Group.canInvite() then
    if parsed.no and applicant.status == "contacted" then
      applicant.status = "declined"
    elseif parsed.applies or parsed.yes or applicant.status == "asked" then
      -- Back after an invitation that went nowhere: "I left my group, inv".
      if applicant.status == "invited" and parsed.invite then
        applicant.status = "ready"
      end
      if applicant.status ~= "invited" then
        act(applicant)
      end
    end
  end
  if #parsed.topics > 0 and Recruiter.mode() ~= "off" and applicant.status ~= "dismissed" then
    answerTopics(applicant, parsed.topics)
  end
  ns.Events.send("RECRUIT")
end

---@return boolean somebody still on the list wrote something the player has not opened
function Recruiter.unread()
  for _, applicant in pairs(applicants) do
    if applicant.unread and applicant.status ~= "joined" and applicant.status ~= "dismissed" then
      return true
    end
  end
  return false
end

---A whisper went out, from Pugsmith or typed in the chat: it joins the conversation.
---@param name string
---@param text string
function Recruiter.sent(name, text)
  local applicant = applicants[ns.Group.key(name) or ""]
  if applicant then
    ns.Applicants.note(applicant, text, time(), true)
    ns.Events.send("RECRUIT")
  end
end

---The game answered an invitation.
---@param name string
---@param status string "grouped" or "declined"
function Recruiter.inviteAnswered(name, status)
  local applicant = applicants[ns.Group.key(name) or ""]
  if not applicant or applicant.status ~= "invited" then
    return
  end
  applicant.status = status
  if status == "grouped" and Recruiter.mode() ~= "off" then
    reply(applicant, "grouped")
  end
  ns.Events.send("RECRUIT")
end

---Invites an applicant from a click, whatever the rules say.
---@param key string
function Recruiter.invite(key)
  local applicant = applicants[key]
  if applicant and ns.Group.canInvite() then
    invite(applicant)
    reply(applicant, "invite")
    ns.Events.send("RECRUIT")
  end
end

---Takes somebody off the list.
---@param key string
function Recruiter.dismiss(key)
  local applicant = applicants[key]
  if applicant then
    applicant.status = "dismissed"
    ns.Events.send("RECRUIT")
  end
end

---Never invites or answers this player again (until taken off the list in Settings).
---@param key string
---@param name string|nil for somebody who never whispered
function Recruiter.avoid(key, name)
  local applicant = applicants[key]
  PugsmithDB.avoid[key] = { name = applicant and applicant.name or name or key, at = time() }
  Recruiter.dismiss(key)
  ns.Events.send("RECRUIT")
end

local function fromFinder(player)
  local applicant = applicants[player.key] or ns.Applicants.new(player.key, player.name, time())
  applicants[player.key] = applicant
  if player.class then
    applicant.class, applicant.classKnown = player.class, true
  end
  local only
  for _, role in ipairs(ns.Comp.ROLES) do
    if player.roles[role] then
      only = only == nil and role or false
    end
  end
  applicant.role = applicant.role or only or nil
  for _, field in ipairs({ "score", "spec", "reach" }) do
    applicant[field] = applicant[field] or player[field]
  end
  return applicant
end

---Whispers a player from the Group Finder: the autopilot takes it from their answer.
---@param player table from Finder.results
function Recruiter.contact(player)
  local applicant = fromFinder(player)
  if ns.Chat.whisper(applicant.name, Recruiter.message("scout", wordsFor(applicant))) then
    applicant.status = "contacted"
    applicant.lastAt = time()
  end
  ns.Events.send("RECRUIT")
end

---Whispers what the player typed.
---@param key string
---@param text string
---@param player table|nil from Finder.results, for somebody who never whispered
---@return boolean sent
function Recruiter.say(key, text, player)
  local applicant = applicants[key] or (player and fromFinder(player))
  if not applicant or not ns.Chat.whisper(applicant.name, strtrim(text)) then
    return false
  end
  if applicant.status == "chat" and not applicant.applied then
    applicant.status = "contacted"
  end
  applicant.lastAt = time()
  ns.Events.send("RECRUIT")
  return true
end

---Invites a player from the Group Finder straight away.
---@param player table
function Recruiter.inviteFromFinder(player)
  Recruiter.invite(fromFinder(player).key)
end

---Seconds until the ad may be posted again.
---@return number
function Recruiter.adWait()
  return math.max(0, lastPost + settings().adCooldown - time())
end

---The channels the ad goes to: the chosen ones the player is in.
---@return table[]
function Recruiter.adChannels()
  local chosen = {}
  for _, channel in ipairs(ns.Chat.channels()) do
    if PugsmithDB.channels[channel.name] then
      chosen[#chosen + 1] = channel
    end
  end
  return chosen
end

---Posts the ad. From a click or a key press only.
---@return string|nil problem "wait" or "channel"
function Recruiter.post()
  if Recruiter.adWait() > 0 then
    return "wait"
  end
  local channels = Recruiter.adChannels()
  if #channels == 0 then
    return "channel"
  end
  local text = Recruiter.message("advert")
  for _, channel in ipairs(channels) do
    ns.Chat.post(channel.id, text)
  end
  lastPost = time()
  adReady = false
  ns.Events.send("AD")
  return nil
end

-- The raid changed: who arrived, and whether a place opened for the waiting list.
local function onRoster()
  if not PugsmithDB then
    return
  end
  local roster = ns.Group.roster()
  for key, applicant in pairs(applicants) do
    if roster[key] then
      applicant.status = JOINED_NOTE
    elseif applicant.status == JOINED_NOTE then
      -- Left or was removed: they start again if they whisper.
      applicant.status = "chat"
      applicant.applied = nil
    end
  end
  local needs = Recruiter.needs()
  local full = needs.total == 0
  if full and not wasFull and Recruiter.mode() ~= "off" then
    PugsmithCharDB.mode = "off"
    print(string.format(ns.L["%s: the raid is full, autopilot off."], ns.BRAND))
  elseif not full and Recruiter.mode() ~= "off" and settings().fillFromWaitlist then
    local held = ns.Applicants.held(listOf(), time())
    local waiting = ns.Applicants.nextWaiting(applicants, needs, held)
    if waiting then
      act(waiting)
    end
  end
  wasFull = full
  ns.Events.send("RECRUIT")
end

ns.Events.subscribe("ROSTER", onRoster)

-- Posts the soft reserve link in raid chat every few minutes, until the loot session starts.
local function repeatLink()
  if
    not plan().srRepeat
    or Recruiter.link() == ""
    or ns.LootMaster.running()
    or time() - (PugsmithCharDB.linkAt or 0) < settings().linkMinutes * 60
    or Recruiter.counts().total < 2
    or not ns.Group.canInvite()
    or ns.Chat.locked()
  then
    return
  end
  PugsmithCharDB.linkAt = time()
  ns.Chat.group(Recruiter.message("srpost"))
end

---Once a second: the ad's countdown, the soft reserve link, and invitations nobody answered.
function Recruiter.tick()
  repeatLink()
  local wait = Recruiter.adWait()
  if wait == 0 and not adReady then
    adReady = true
    if settings().adSound and Recruiter.mode() ~= "off" and PlaySound then
      PlaySound(SOUNDKIT and SOUNDKIT.TELL_MESSAGE or 3081, "Master")
    end
  end
  local now, changed = time(), false
  for _, applicant in pairs(applicants) do
    if
      applicant.status == "invited"
      and now - (applicant.invitedAt or 0) >= ns.Applicants.INVITE_HOLD
    then
      applicant.status, changed = "ready", true
    end
  end
  ns.Events.send("AD")
  if changed then
    ns.Events.send("RECRUIT")
  end
end

---Forgets everybody (test mode, or a new raid).
function Recruiter.reset()
  applicants = {}
  lastPost, adReady, wasFull = 0, true, false
  ns.Events.send("RECRUIT")
end

-- Arranging the raid: one move, then the next once the raid shows it.
local MOVE_PACE = 0.6
local arranging

local function step()
  if not arranging then
    return
  end
  local move = arranging.left > 0
    and not InCombatLockdown()
    and ns.Groups.nextMove(ns.Group.members(), arranging.plan)
  if not move then
    arranging = nil
    ns.Events.send("ROSTER")
    return
  end
  arranging.left = arranging.left - 1
  ns.Group.apply(move)
  C_Timer.After(MOVE_PACE, step)
end

---Spreads tanks, healers, melee and ranged over the groups.
function Recruiter.arrange()
  local members = ns.Group.members()
  local groups = ns.Groups.arrange(members)
  if ns.Simulator.active then
    ns.Simulator.arrange(groups)
    return
  end
  if IsInRaid() and Recruiter.canArrange() and not arranging then
    arranging = { plan = groups, left = #members * 2 }
    step()
  end
end

---@return boolean
function Recruiter.canArrange()
  if ns.Simulator.active then
    return true
  end
  return IsInRaid() and ns.Group.canInvite() and not InCombatLockdown()
end

return Recruiter
