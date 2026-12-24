-- People who want to come: what is known about each one, and what the autopilot does next. Pure
-- rules: who is asked, answered, invited or told there is no room.
local _, ns = ...

local Applicants = {}
ns.Applicants = Applicants

-- Automatic whispers one person can get in this many seconds: two autopilots never loop.
Applicants.MAX_REPLIES = 5
Applicants.REPLY_WINDOW = 1800
Applicants.TOPIC_COOLDOWN = 45
-- An invitation holds its place this long.
Applicants.INVITE_HOLD = 90

-- Sort order in the Recruit tab: who needs a click first.
Applicants.ORDER = {
  ready = 1,
  grouped = 2,
  asked = 3,
  contacted = 4,
  invited = 5,
  waitlist = 6,
  low = 7,
  chat = 8,
  declined = 9,
  joined = 10,
  dismissed = 11,
}

---@param key string
---@param name string
---@param now number
---@return table
function Applicants.new(key, name, now)
  return {
    key = key,
    name = name,
    status = "chat",
    messages = {},
    firstAt = now,
    lastAt = now,
    replies = {},
    topicAt = {},
  }
end

local MAX_MESSAGES = 20

---Adds a line to the conversation.
---@param applicant table
---@param text string
---@param now number
---@param mine boolean|nil the player wrote it, or Pugsmith for them
function Applicants.note(applicant, text, now, mine)
  local messages = applicant.messages
  messages[#messages + 1] = { text = text, at = now, mine = mine or nil }
  if #messages > MAX_MESSAGES then
    table.remove(messages, 1)
  end
end

---Adds what a whisper told us. A known fact is only replaced by a newer one.
---@param applicant table
---@param parsed table from WhisperParser.parse
---@param text string
---@param now number
function Applicants.learn(applicant, parsed, text, now)
  Applicants.note(applicant, text, now)
  applicant.lastAt = now
  -- The class the game reports beats the one typed.
  if not applicant.classKnown then
    applicant.class = parsed.class or applicant.class
  end
  applicant.spec = parsed.spec or applicant.spec
  applicant.role = parsed.role or applicant.role
  applicant.reach = parsed.reach or applicant.reach
  applicant.score = parsed.score or applicant.score
  applicant.achievement = parsed.achievement or applicant.achievement
  if not applicant.role and ns.WhisperParser.ONLY_DAMAGE[applicant.class] then
    applicant.role = "DAMAGER"
  end
  if parsed.applies then
    applicant.applied = true
  elseif parsed.yes and (applicant.status == "contacted" or applicant.status == "waitlist") then
    applicant.applied = true
  end
end

-- The raid only wants melee, or only ranged.
local function onlyOneReach(plan)
  return plan.reach == "MELEE" or plan.reach == "RANGED"
end

---What still has to be asked: "spec", "reach", "score", "achievement".
---@param applicant table
---@param plan table
---@return string[]
function Applicants.missing(applicant, plan)
  local missing = {}
  if not applicant.role then
    missing[#missing + 1] = "spec"
  elseif applicant.role == "DAMAGER" and onlyOneReach(plan) and not ns.Comp.reach(applicant) then
    missing[#missing + 1] = "reach"
  end
  if plan.minScore > 0 and not applicant.score then
    missing[#missing + 1] = "score"
  end
  if plan.askAchievement and not applicant.achievement then
    missing[#missing + 1] = "achievement"
  end
  return missing
end

---Places already promised, per role: invitations still on their way.
---@param list table[]
---@param now number
---@param except table|nil
---@return table
function Applicants.held(list, now, except)
  local held = { TANK = 0, HEALER = 0, DAMAGER = 0, total = 0 }
  for _, applicant in ipairs(list) do
    if
      applicant ~= except
      and applicant.status == "invited"
      and now - (applicant.invitedAt or 0) < Applicants.INVITE_HOLD
    then
      local role = applicant.role or "DAMAGER"
      held[role] = held[role] + 1
      held.total = held.total + 1
    end
  end
  return held
end

local function hasRoom(applicant, needs, held)
  if applicant.role == "DAMAGER" and needs.reach then
    local reach = ns.Comp.reach(applicant)
    if reach and reach ~= needs.reach then
      return false
    end
  end
  if needs.total - held.total <= 0 then
    return false
  end
  return needs[applicant.role] - held[applicant.role] > 0
end

---Decides what happens to somebody who just whispered.
---@param applicant table
---@param context table { plan, needs, held, mode = "off"|"reply"|"invite",
---caution = true when they failed to come before: the leader decides }
---@return table { status, reply, missing, invite }
function Applicants.decide(applicant, context)
  if applicant.status == "joined" or applicant.status == "dismissed" then
    return { status = applicant.status }
  end
  if not applicant.applied then
    return { status = applicant.status }
  end
  local missing = Applicants.missing(applicant, context.plan)
  if #missing > 0 then
    -- Knowing the role is enough to say there is no room, without asking anything else.
    if applicant.role and not hasRoom(applicant, context.needs, context.held) then
      return { status = "waitlist", reply = "full" }
    end
    return { status = "asked", reply = "ask", missing = missing }
  end
  if context.plan.minScore > 0 and applicant.score < context.plan.minScore then
    return { status = "low", reply = "low" }
  end
  if not hasRoom(applicant, context.needs, context.held) then
    return { status = "waitlist", reply = "full" }
  end
  if context.mode == "invite" and not context.caution then
    return { status = "invited", reply = "invite", invite = true }
  end
  return { status = "ready" }
end

---Whether an automatic whisper may go out: each message once until something changes, and never
---more than MAX_REPLIES in REPLY_WINDOW.
---@param applicant table
---@param kind string
---@param now number
---@param detail string|nil what the message asks; a different question is a different message
---@return boolean
function Applicants.mayReply(applicant, kind, now, detail)
  local recent = 0
  for _, reply in ipairs(applicant.replies) do
    if now - reply.at < Applicants.REPLY_WINDOW then
      recent = recent + 1
      if reply.kind == kind and reply.detail == detail then
        return false
      end
    end
  end
  return recent < Applicants.MAX_REPLIES
end

---Whether a question ("sr?") is answered now.
---@param applicant table
---@param topic string
---@param now number
---@return boolean
function Applicants.mayAnswer(applicant, topic, now)
  local last = applicant.topicAt[topic]
  if last and now - last < Applicants.TOPIC_COOLDOWN then
    return false
  end
  local recent = 0
  for _, reply in ipairs(applicant.replies) do
    if now - reply.at < Applicants.REPLY_WINDOW then
      recent = recent + 1
    end
  end
  return recent < Applicants.MAX_REPLIES
end

---Notes an automatic whisper.
function Applicants.replied(applicant, kind, now, detail)
  applicant.replies[#applicant.replies + 1] = { kind = kind, at = now, detail = detail }
end

---Everybody, most urgent first and then the newest.
---@param byKey table<string, table>
---@param hide table<string, boolean>|nil statuses left out
---@return table[]
function Applicants.sorted(byKey, hide)
  local list = {}
  for _, applicant in pairs(byKey) do
    if not (hide and hide[applicant.status]) then
      list[#list + 1] = applicant
    end
  end
  table.sort(list, function(a, b)
    local orderA, orderB = Applicants.ORDER[a.status], Applicants.ORDER[b.status]
    if orderA ~= orderB then
      return orderA < orderB
    end
    if a.lastAt ~= b.lastAt then
      return a.lastAt > b.lastAt
    end
    return a.key < b.key
  end)
  return list
end

---The next person on the waiting list for a role that opened, first come first served.
---@param byKey table<string, table>
---@param needs table
---@param held table
---@return table|nil
function Applicants.nextWaiting(byKey, needs, held)
  local best
  for _, applicant in pairs(byKey) do
    if applicant.status == "waitlist" and applicant.role and hasRoom(applicant, needs, held) then
      if
        not best
        or applicant.firstAt < best.firstAt
        or (applicant.firstAt == best.firstAt and applicant.key < best.key)
      then
        best = applicant
      end
    end
  end
  return best
end

return Applicants
