-- Incoming whispers and the game's answers to an invitation, handed to the Recruiter.
local _, ns = ...

local Whispers = {}
ns.Whispers = Whispers

local readable = ns.Group.readable
local hidden = 0

---@return number whispers that could not be read (boss fights)
function Whispers.hiddenCount()
  return hidden
end

ns.Events.on("CHAT_MSG_WHISPER", function(_, text, sender, ...)
  if not readable(text) or not readable(sender) then
    hidden = hidden + 1
    return
  end
  local guid = select(10, ...)
  local class
  if readable(guid) and GetPlayerInfoByGUID then
    local _, file = GetPlayerInfoByGUID(guid)
    class = readable(file) and file ~= "" and file or nil
  end
  ns.Recruiter.heard(ns.Group.clean(sender), text, class)
end)

-- What the player or Pugsmith wrote, once the game has sent it.
ns.Events.on("CHAT_MSG_WHISPER_INFORM", function(_, text, target)
  if readable(text) and readable(target) then
    ns.Recruiter.sent(ns.Group.clean(target), text)
  end
end)

-- The client's own sentences, so every language works.
local ANSWERS = {
  { "ERR_ALREADY_IN_GROUP_S", "grouped" },
  { "ERR_DECLINE_GROUP_S", "declined" },
  { "ERR_BAD_PLAYER_NAME_S", "declined" },
}
local patterns

local function answerPatterns()
  if not patterns then
    patterns = {}
    for _, answer in ipairs(ANSWERS) do
      local format = _G[answer[1]]
      if type(format) == "string" then
        patterns[#patterns + 1] = { ns.RollText.pattern(format), answer[2] }
      end
    end
  end
  return patterns
end

ns.Events.on("CHAT_MSG_SYSTEM", function(_, text)
  if not readable(text) then
    return
  end
  for _, answer in ipairs(answerPatterns()) do
    local name = text:match(answer[1])
    if name then
      ns.Recruiter.inviteAnswered(ns.Group.clean(name), answer[2])
      return
    end
  end
end)

return Whispers
