-- Everything Pugsmith says. Whispers and group lines go through a paced queue; the channel ad only
-- leaves from the player's own click or key press, because the game asks for one.
local _, ns = ...

local Chat = {}
ns.Chat = Chat

-- Seconds between two queued lines, under the server's chat throttle.
local PACE = 0.4
local MAX_QUEUE = 60

local queue = {}
local ticking = false

---Whether the game currently hides chat from addons (boss fights, restricted maps).
---@return boolean
function Chat.locked()
  if ns.Simulator.active then
    return false
  end
  if C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() then
    return true
  end
  local kinds = Enum and Enum.AddOnRestrictionType
  local active = C_RestrictedActions and C_RestrictedActions.IsAddOnRestrictionActive
  if kinds and active then
    for _, name in ipairs({ "Encounter", "Chat" }) do
      if kinds[name] and active(kinds[name]) then
        return true
      end
    end
  end
  return false
end

local function send(text, channel, target)
  if ns.Simulator.active then
    ns.Simulator.heard(text, channel, target)
    return
  end
  local sender = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
  sender(text, channel, nil, target)
end

local function pump()
  ticking = false
  -- What waited out a boss fight is dropped, not sent late.
  if Chat.locked() then
    wipe(queue)
    return
  end
  local line = table.remove(queue, 1)
  if line then
    send(line.text, line.channel, line.target)
  end
  if #queue > 0 then
    ticking = true
    C_Timer.After(PACE, pump)
  end
end

local function push(text, channel, target)
  if Chat.locked() or #queue >= MAX_QUEUE then
    return false
  end
  for _, piece in ipairs(ns.Templates.split(text)) do
    queue[#queue + 1] = { text = piece, channel = channel, target = target }
  end
  if not ticking then
    pump()
  end
  return true
end

---Forgets the lines waiting to go out.
function Chat.clear()
  wipe(queue)
end

---@param name string
---@param text string
---@return boolean queued
function Chat.whisper(name, text)
  if not ns.Group.readable(name) or text == "" then
    return false
  end
  return push(text, "WHISPER", name)
end

---Says a line in the raid or party; alone it is only printed.
---@param text string
---@param warning boolean|nil as a raid warning when the player may
function Chat.group(text, warning)
  if ns.Simulator.active then
    push(text, warning and "RAID_WARNING" or "RAID")
  elseif IsInRaid() then
    local may = UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")
    push(text, warning and may and "RAID_WARNING" or "RAID")
  elseif IsInGroup() then
    push(text, "PARTY")
  else
    print(ns.BRAND .. ": " .. text)
  end
end

-- "Community:123:1" is how the game stores a community's channel: its real name is asked for.
local function channelLabel(name)
  local resolve = ChatFrameUtil and ChatFrameUtil.ResolveChannelName
  if resolve and name:find("^Community:") then
    local ok, label = pcall(resolve, name)
    if ok and ns.Group.readable(label) and label ~= "" then
      return ns.FinderList.note(label)
    end
  end
  return name
end

---The channels the player is in: { id, name, label = the name to show }.
---@return table[]
function Chat.channels()
  if ns.Simulator.active then
    return ns.Simulator.channels()
  end
  local found = {}
  local list = GetChannelList and { GetChannelList() } or {}
  for index = 1, #list, 3 do
    if not list[index + 2] then
      found[#found + 1] = {
        id = list[index],
        name = list[index + 1],
        label = channelLabel(list[index + 1]),
      }
    end
  end
  return found
end

---Posts in a channel at once. Call it from a click or a key binding only.
---@param id number
---@param text string
function Chat.post(id, text)
  send(ns.Templates.split(text)[1], "CHANNEL", id)
end

return Chat
