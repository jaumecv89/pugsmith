-- One person in full: who they are, their note in the Group Finder, the conversation, and what can
-- be done with them. The right half of the Recruit tab.
local _, ns = ...

local PersonCard = {}
ns.PersonCard = PersonCard

local L = ns.L
local WIDTH = 516
local PAD = 18
local BUBBLE = 350
local BUBBLE_GAP = 8

local card, content, nobody, icon, name, detail, state
local invite, ask, dismiss, never
local note, noteText, talk, silence, input
local memory, good, missed, close
local bubbles = {}
local current
local older = 0

local function c()
  return ns.Theme.colors
end

-- The text is somebody else's: no colours or links from it in the window.
local function plain(text)
  return (text:gsub("|", "||"))
end

local function playerOf(key)
  for _, player in ipairs(ns.Finder.results()) do
    if player.key == key then
      return player
    end
  end
  return ns.Players.asSignedUp(key)
end

local CAN_INVITE = { ready = true, chat = true, asked = true, waitlist = true, low = true }
CAN_INVITE.grouped, CAN_INVITE.declined, CAN_INVITE.contacted = true, true, true

---@param key string
---@return string|nil status nil for somebody only seen in the Group Finder or on another evening
function PersonCard.status(key)
  local applicant = ns.Recruiter.get(key)
  if ns.Group.roster()[key] then
    return "joined"
  elseif not applicant or (applicant.status == "chat" and #applicant.messages == 0) then
    return nil
  end
  return applicant.status
end

---@param key string
---@return boolean
function PersonCard.canInvite(key)
  local status = PersonCard.status(key)
  return status == nil or CAN_INVITE[status] == true
end

---Asks whoever is on the card and goes to the next one. From a click.
function PersonCard.ask()
  ns.Recruiter.contact(playerOf(current))
  ns.RecruitTab.nextToAsk()
end

---What Ask does with the autopilot as it is now.
---@return string
function PersonCard.askHelp()
  return ns.Recruiter.mode() == "off"
      and L["Whispers them. The autopilot is off: their answer waits for you in Whispers."]
    or L["Whispers them; the autopilot goes on from their answer."]
end

---Invites the person of a list row or { key }.
---@param item table { key }
function PersonCard.invite(item)
  local player = playerOf(item.key)
  if ns.Recruiter.get(item.key) then
    ns.Recruiter.invite(item.key)
  elseif player then
    ns.Recruiter.inviteFromFinder(player)
  end
end

---What is known of somebody, from the Group Finder, their whispers and other evenings.
---@param key string
---@return table { name, class, spec, score, level, tooLow, style, roles = kinds, zone, atRaid,
---note, last }
function PersonCard.describe(key)
  local player, applicant = playerOf(key), ns.Recruiter.get(key)
  local roles = {}
  if applicant and applicant.role then
    roles[1] = ns.Comp.kind(applicant)
  elseif player then
    roles = ns.FinderList.kinds(player)
  end
  player, applicant = player or {}, applicant or { messages = {} }
  local signed = ns.FinderList.note(player.comment)
  -- Their own words, not the answer they got; ours only when there is nothing else.
  local newest = applicant.messages[#applicant.messages]
  local last = signed ~= "" and signed or newest and L["You:"] .. " " .. plain(newest.text) or ""
  for _, message in ipairs(applicant.messages) do
    last = not message.mine and plain(message.text) or last
  end
  local zone = player.zone or ""
  local raid = ns.Raids.find(zone)
  return {
    name = applicant.name or player.name,
    class = applicant.class or player.class,
    spec = applicant.spec or player.spec,
    score = applicant.score,
    level = player.level,
    tooLow = ns.FinderList.tooLow(player),
    style = ns.Words.style(player.style),
    roles = roles,
    zone = zone,
    atRaid = raid ~= nil and raid.id == PugsmithDB.plan.raid,
    note = signed,
    last = last,
  }
end

local function bubble(index)
  local frame = bubbles[index]
  if not frame then
    frame = CreateFrame("Frame", nil, talk)
    frame.fill = ns.Widgets.round(frame, 9, c().surface)
    frame.text = ns.Widgets.label(frame, 13, c().ink)
    frame.text:SetPoint("TOPLEFT", 12, -8)
    frame.text:SetWordWrap(true)
    frame.text:SetSpacing(3)
    frame.time = ns.Widgets.label(frame, 11, c().dim)
    bubbles[index] = frame
  end
  return frame
end

local function layBubble(index, message)
  local frame = bubble(index)
  frame.text:SetWidth(0)
  frame.text:SetText(plain(message.text))
  local width = math.min(BUBBLE, math.ceil(frame.text:GetStringWidth()) + 2)
  frame.text:SetWidth(width)
  frame:SetSize(width + 24, math.ceil(frame.text:GetStringHeight()) + 16)
  frame.fill:setColor(message.mine and c().zoneDim or c().bubble)
  frame.clock = date("%H:%M", message.at)
  frame.time:SetText(frame.clock)
  frame.time:ClearAllPoints()
  if message.mine then
    frame.time:SetPoint("RIGHT", frame, "LEFT", -8, 0)
  else
    frame.time:SetPoint("LEFT", frame, "RIGHT", 8, 0)
  end
  return frame
end

-- The newest messages that fit; the mouse wheel goes back.
local function paintTalk(messages)
  older = math.max(0, math.min(older, #messages - 1))
  local room, used, shown = talk:GetHeight(), 0, {}
  for index = #messages - older, 1, -1 do
    local frame = layBubble(#shown + 1, messages[index])
    used = used + frame:GetHeight() + BUBBLE_GAP
    if used > room and #shown > 0 then
      break
    end
    shown[#shown + 1] = { frame = frame, mine = messages[index].mine }
  end
  local y, clock = 0, nil
  for index = #shown, 1, -1 do
    local frame = shown[index].frame
    -- The time once a minute, not on every line.
    frame.time:SetShown(frame.clock ~= clock)
    clock = frame.clock
    frame:ClearAllPoints()
    if shown[index].mine then
      frame:SetPoint("TOPRIGHT", 0, -y)
    else
      frame:SetPoint("TOPLEFT", 0, -y)
    end
    frame:Show()
    y = y + frame:GetHeight() + BUBBLE_GAP
  end
  for index = #shown + 1, #bubbles do
    bubbles[index]:Hide()
  end
end

local function say(text)
  local player = playerOf(current)
  return ns.Recruiter.say(current, text, player)
end

local function markButton(text, mark, tone, help)
  local chip = ns.Widgets.chip(content, text, function()
    local who = PersonCard.describe(current)
    ns.Players.mark(current, mark, { name = who.name, class = who.class, kind = who.roles[1] })
  end)
  chip.tone = tone
  ns.Widgets.tip(chip, help)
  return chip
end

local function buildHead()
  icon = ns.Widgets.classIcon(content, 44)
  icon:SetPoint("TOPLEFT", PAD, -PAD)
  name = ns.Widgets.label(content, 19, c().ink, "display")
  name:SetPoint("TOPLEFT", 74, -19)
  name:SetWidth(290)
  detail = ns.Widgets.label(content, 12, c().mute, "medium")
  detail:SetPoint("TOPLEFT", 74, -45)
  detail:SetWidth(WIDTH - 74 - PAD)
  state = ns.Widgets.badge(content)
  close = ns.Widgets.closeButton(content, function()
    ns.RecruitTab.choose(nil)
  end)
  close:SetPoint("TOPRIGHT", -10, -12)
  ns.Widgets.tip(close, L["Back to the whole list"])

  invite = ns.Widgets.button(content, L["Invite"], "primary", function()
    PersonCard.invite({ key = current })
  end)
  ask = ns.Widgets.button(content, L["Ask"], "ghost", function()
    PersonCard.ask()
  end)
  ns.Widgets.tip(ask, PersonCard.askHelp)
  never = ns.Widgets.button(content, L["Never invite"], "quiet", function()
    ns.Recruiter.avoid(current, name:GetText())
  end)
  never:SetPoint("TOPRIGHT", -PAD, -78)
  ns.Widgets.tip(never, L["Never invites nor answers them again. Undo it in Settings."])
  dismiss = ns.Widgets.button(content, L["Dismiss"], "quiet", function()
    ns.Recruiter.dismiss(current)
  end)
  dismiss:SetPoint("RIGHT", never, "LEFT", 0, 0)
  local rule = ns.Widgets.rule(content)
  rule:SetPoint("TOPLEFT", PAD, -120)
  rule:SetPoint("TOPRIGHT", -PAD, -120)
  memory = ns.Widgets.label(content, 12, c().mute, "medium")
  memory:SetPoint("TOPLEFT", PAD, -138)
  missed = markButton(
    L["No-show"],
    "missed",
    "warn",
    L["Said they would come and did not. The autopilot never invites them by itself."]
  )
  missed:SetPoint("TOPRIGHT", -PAD, -130)
  good = markButton(L["Good player"], "good", "good", L["Goes first in the Group Finder list."])
  good:SetPoint("RIGHT", missed, "LEFT", -6, 0)
end

---@param parent table
---@param x number
---@param height number
function PersonCard.build(parent, x, height)
  card = ns.Widgets.card(parent)
  card:SetPoint("TOPLEFT", x, 0)
  card:SetSize(WIDTH, height)
  nobody = ns.Widgets.empty(card, "Chat")
  nobody:SetPoint("CENTER", 0, -20)
  content = CreateFrame("Frame", nil, card)
  content:SetAllPoints()
  buildHead()

  note = CreateFrame("Frame", nil, content)
  note:SetPoint("TOPLEFT", PAD, -174)
  note:SetWidth(WIDTH - PAD * 2)
  local heading = ns.Widgets.heading(note, L["Their note in the Group Finder"])
  heading:SetPoint("TOPLEFT")
  noteText = ns.Widgets.label(note, 14, c().ink)
  noteText:SetPoint("TOPLEFT", 0, -18)
  noteText:SetWidth(WIDTH - PAD * 2)
  noteText:SetWordWrap(true)
  noteText:SetSpacing(4)

  talk = CreateFrame("Frame", nil, content)
  talk:EnableMouseWheel(true)
  talk:SetScript("OnMouseWheel", function(_, delta)
    older = older + delta
    PersonCard.show(current, close:IsShown())
  end)
  silence = ns.Widgets.label(talk, 13, c().dim)
  silence:SetPoint("TOPLEFT")
  silence:SetText(L["You have not talked yet."])
  input = ns.Widgets.input(content, WIDTH - PAD * 2, {
    placeholder = L["Whisper… Enter sends it"],
    max = 255,
    onEnter = say,
  })
  input:SetPoint("BOTTOMLEFT", PAD, PAD)
end

local function detailText(who)
  local parts = {}
  local roles = {}
  for index, role in ipairs(who.roles) do
    roles[index] = ns.Words.role(role)
  end
  parts[1] = ns.Words.class(who.class)
  parts[#parts + 1] = who.spec
  parts[#parts + 1] = #roles > 0 and table.concat(roles, ", ") or nil
  parts[#parts + 1] = who.score and "GS " .. who.score or nil
  if who.tooLow then
    parts[#parts + 1] = string.format(L["Level %d"], who.level)
  end
  parts[#parts + 1] = who.style
  parts[#parts + 1] = who.zone ~= "" and who.zone or nil
  return table.concat(parts, "  ·  ")
end

local function paintActions(key)
  local canInvite = PersonCard.canInvite(key)
  local status = PersonCard.status(key)
  local canAsk = status == nil and playerOf(key) ~= nil
  invite:SetShown(canInvite)
  ask:SetShown(canAsk)
  -- Somebody unknown is asked first; somebody who answered is invited.
  invite:setKind(canAsk and "ghost" or "primary")
  ask:setKind("primary")
  ask:ClearAllPoints()
  ask:SetPoint("TOPLEFT", PAD, -78)
  invite:ClearAllPoints()
  if canAsk then
    invite:SetPoint("LEFT", ask, "RIGHT", 8, 0)
  else
    invite:SetPoint("TOPLEFT", PAD, -78)
  end
  dismiss:SetShown(ns.Recruiter.get(key) ~= nil and status ~= "joined")
  state:SetShown(status ~= nil)
  if status then
    state:set(ns.Words.status(status))
  end
  local record = ns.Players.get(key)
  memory:SetText(ns.Words.memory(record))
  good:setOn(record ~= nil and record.mark == "good")
  missed:setOn(record ~= nil and record.mark == "missed")
end

---Shows somebody, or nobody.
---@param key string|nil
---@param closable boolean|nil the list behind takes the whole window when the card is closed
function PersonCard.show(key, closable)
  card:SetShown(key ~= nil or not closable)
  close:SetShown(closable == true)
  state:ClearAllPoints()
  state:SetPoint("TOPRIGHT", closable and -46 or -PAD, closable and -17 or -20)
  if key ~= current then
    current, older = key, 0
    input.box:ClearFocus()
    input:setText("")
  end
  content:SetShown(key ~= nil)
  nobody:SetShown(key == nil)
  if not key then
    nobody:set(L["Nobody chosen"], L["Choose somebody to read their note and talk to them."])
    return
  end
  local who = PersonCard.describe(key)
  local applicant = ns.Recruiter.get(key)
  icon:setClass(who.class)
  name:SetText(who.name)
  name:SetTextColor(ns.Widgets.classColor(who.class))
  detail:SetText(detailText(who))
  paintActions(key)

  local top = 174
  note:SetShown(who.note ~= "")
  if who.note ~= "" then
    noteText:SetText(who.note)
    local height = 18 + math.ceil(noteText:GetStringHeight())
    note:SetHeight(height)
    top = top + height + 18
  end
  talk:ClearAllPoints()
  talk:SetPoint("TOPLEFT", PAD, -top)
  talk:SetPoint("BOTTOMRIGHT", -PAD, PAD + 42)
  local messages = applicant and applicant.messages or {}
  silence:SetShown(#messages == 0)
  paintTalk(messages)
end

return PersonCard
