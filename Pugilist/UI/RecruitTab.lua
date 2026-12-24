-- The Recruit tab: players from the Group Finder on the left, people who whispered on the right.
local _, ns = ...

local RecruitTab = {}
ns.RecruitTab = RecruitTab

local L = ns.L
local LEFT, RIGHT = 508, 548
local ROW_FINDER, ROW_APPLICANT = 50, 62
local OLD_SEARCH = 60

local finderList, finderEmpty, finderCount, searchButton, listButton
local inbox, inboxEmpty, inboxCount
local filters = { TANK = true, HEALER = true, DAMAGER = true }
local filterChips = {}

local function c()
  return ns.Theme.colors
end

local function colored(label, class)
  label:SetTextColor(ns.Widgets.classColor(class))
end

local function buildFinderRow(row)
  ns.Widgets.hoverRow(row)
  row.icon = ns.Widgets.classIcon(row, 32)
  row.icon:SetPoint("LEFT", 10, 0)
  row.name = ns.Widgets.label(row, 14, c().ink, "strong")
  row.name:SetPoint("TOPLEFT", 52, -8)
  row.name:SetWidth(170)
  row.detail = ns.Widgets.label(row, 12, c().dim)
  row.detail:SetPoint("TOPLEFT", 52, -28)
  row.detail:SetWidth(250)
  row.roles = {}
  for index, role in ipairs(ns.Comp.ROLES) do
    local icon = ns.Widgets.roleIcon(row, 16)
    icon:SetPoint("TOPLEFT", 236 + (index - 1) * 21, -8)
    row.roles[role] = icon
  end
  row.invite = ns.Widgets.button(row, L["Invite"], "ghost", function()
    ns.Recruiter.inviteFromFinder(row.player)
  end)
  row.invite:SetPoint("RIGHT", -8, 0)
  row.ask = ns.Widgets.button(row, L["Ask"], "ghost", function()
    ns.Recruiter.contact(row.player)
  end)
  row.ask:SetPoint("RIGHT", row.invite, "LEFT", -6, 0)
  ns.Widgets.tip(row.ask, L["Whispers them; the autopilot goes on from their answer."])
  row.state = ns.Widgets.badge(row)
  row.state:SetPoint("RIGHT", -12, 0)
end

local function paintFinderRow(row, player)
  row.player = player
  row.icon:setClass(player.class)
  row.name:SetText(player.name)
  colored(row.name, player.class)
  local detail = player.comment ~= "" and player.comment or player.zone or ""
  if player.level and player.level < 60 then
    detail = string.format(L["Level %d"], player.level) .. (detail ~= "" and " · " .. detail or "")
  end
  row.detail:SetText(detail)
  local x = 0
  for _, role in ipairs(ns.Comp.ROLES) do
    local icon = row.roles[role]
    icon:SetShown(player.roles[role])
    if player.roles[role] then
      icon:setRole(role)
      icon:ClearAllPoints()
      icon:SetPoint("TOPLEFT", 236 + x, -8)
      x = x + 21
    end
  end
  local applicant = ns.Recruiter.get(player.key)
  local busy = applicant ~= nil and applicant.status ~= "chat"
  row.state:SetShown(busy)
  row.ask:SetShown(not busy)
  row.invite:SetShown(not busy)
  if busy then
    row.state:set(ns.Words.status(applicant.status))
  end
end

local function buildFinder(parent)
  local card = ns.Widgets.card(parent)
  card:SetPoint("TOPLEFT", 24, 0)
  card:SetSize(LEFT, 572)
  local title = ns.Widgets.label(card, 15, c().ink, "display")
  title:SetPoint("TOPLEFT", 16, -16)
  title:SetText(L["Group Finder"])
  finderCount = ns.Widgets.label(card, 12, c().dim)
  finderCount:SetPoint("LEFT", title, "RIGHT", 8, -1)
  searchButton = ns.Widgets.button(card, L["Search"], "ghost", function()
    ns.Finder.search()
  end)
  searchButton:SetPoint("TOPRIGHT", -14, -10)
  listButton = ns.Widgets.button(card, L["List the raid"], "quiet", function()
    local problem = ns.Finder.toggleListing()
    if problem then
      print(
        string.format(L["%s: the game did not take the listing. Use its own window."], ns.BRAND)
      )
    end
  end)
  listButton:SetPoint("RIGHT", searchButton, "LEFT", -6, 0)
  ns.Widgets.tip(listButton, L["Puts your raid in the Group Finder, without a note."])
  local x = 14
  for _, role in ipairs(ns.Comp.ROLES) do
    local chip = ns.Widgets.chip(card, ns.Words.roles(role), function()
      filters[role] = not filters[role]
      RecruitTab.refresh()
    end)
    chip:SetPoint("TOPLEFT", x, -50)
    x = x + chip:GetWidth() + 6
    filterChips[role] = chip
  end
  finderList = ns.Widgets.list(card, ROW_FINDER, buildFinderRow, paintFinderRow)
  finderList:SetPoint("TOPLEFT", 6, -90)
  finderList:SetSize(LEFT - 12, 474)
  finderEmpty = ns.Widgets.label(card, 13, c().mute)
  finderEmpty:SetPoint("TOPLEFT", 16, -104)
  finderEmpty:SetWidth(LEFT - 40)
  finderEmpty:SetWordWrap(true)
end

local function detailOf(applicant)
  local parts = {}
  if applicant.spec then
    parts[#parts + 1] = applicant.spec
  end
  if applicant.score then
    parts[#parts + 1] = "GS " .. applicant.score
  end
  if applicant.achievement then
    parts[#parts + 1] = L["Achievement"]
  end
  return table.concat(parts, "  ·  ")
end

local function openWhisper(applicant)
  local lines = {}
  for index = math.max(1, #applicant.messages - 2), #applicant.messages do
    -- The text is somebody else's: no colours or links from it in the window.
    lines[#lines + 1] = (applicant.messages[index].text:gsub("|", "||"))
  end
  ns.Dialog.open({
    title = applicant.name,
    help = table.concat(lines, "\n"),
    accept = L["Whisper"],
    onAccept = function(text)
      ns.Chat.whisper(applicant.name, strtrim(text))
    end,
  })
end

local function buildApplicantRow(row)
  ns.Widgets.hoverRow(row)
  row.icon = ns.Widgets.classIcon(row, 36)
  row.icon:SetPoint("LEFT", 10, 0)
  row.role = ns.Widgets.roleIcon(row, 15)
  row.role:SetPoint("TOPLEFT", 56, -9)
  row.name = ns.Widgets.label(row, 14, c().ink, "strong")
  row.name:SetPoint("TOPLEFT", 76, -9)
  row.detail = ns.Widgets.label(row, 12, c().mute, "medium")
  row.detail:SetPoint("LEFT", row.name, "RIGHT", 10, 0)
  row.text = ns.Widgets.label(row, 12, c().dim)
  row.text:SetPoint("TOPLEFT", 56, -34)
  row.text:SetWidth(270)
  row.dismiss = ns.Widgets.glyphButton(row, "close", function()
    if IsShiftKeyDown() then
      ns.Recruiter.avoid(row.applicant.key)
    else
      ns.Recruiter.dismiss(row.applicant.key)
    end
  end)
  row.dismiss:SetPoint("RIGHT", -4, 0)
  ns.Widgets.tip(row.dismiss, L["Click: off the list. Shift+click: never again"])
  row.invite = ns.Widgets.button(row, L["Invite"], "ghost", function()
    ns.Recruiter.invite(row.applicant.key)
  end)
  row.invite:SetPoint("RIGHT", row.dismiss, "LEFT", -4, 0)
  row.state = ns.Widgets.badge(row)
  row.state:SetPoint("RIGHT", row.invite, "LEFT", -10, 0)
  row:SetScript("OnClick", function()
    openWhisper(row.applicant)
  end)
end

local CAN_INVITE = { ready = true, chat = true, asked = true, waitlist = true, low = true }
CAN_INVITE.grouped, CAN_INVITE.declined, CAN_INVITE.contacted = true, true, true

local function paintApplicantRow(row, applicant)
  row.applicant = applicant
  row.icon:setClass(applicant.class)
  row.role:SetShown(applicant.role ~= nil)
  if applicant.role then
    row.role:setRole(applicant.role)
  end
  row.name:ClearAllPoints()
  row.name:SetPoint("TOPLEFT", applicant.role and 76 or 56, -9)
  row.name:SetText(applicant.name)
  colored(row.name, applicant.class)
  row.detail:SetText(detailOf(applicant))
  local last = applicant.messages[#applicant.messages]
  row.text:SetText(last and (last.text:gsub("|", "||")) or L["No answer yet"])
  row.state:set(ns.Words.status(applicant.status))
  row.invite:SetShown(CAN_INVITE[applicant.status] == true)
  row.invite:setKind(applicant.status == "ready" and "primary" or "ghost")
end

local function buildInbox(parent)
  local card = ns.Widgets.card(parent)
  card:SetPoint("TOPLEFT", 24 + LEFT + 16, 0)
  card:SetSize(RIGHT, 572)
  local title = ns.Widgets.label(card, 15, c().ink, "display")
  title:SetPoint("TOPLEFT", 16, -16)
  title:SetText(L["Whispers"])
  inboxCount = ns.Widgets.label(card, 12, c().dim)
  inboxCount:SetPoint("LEFT", title, "RIGHT", 8, -1)
  inbox = ns.Widgets.list(card, ROW_APPLICANT, buildApplicantRow, paintApplicantRow)
  inbox:SetPoint("TOPLEFT", 6, -50)
  inbox:SetSize(RIGHT - 12, 514)
  inboxEmpty = ns.Widgets.label(card, 13, c().mute)
  inboxEmpty:SetPoint("TOPLEFT", 16, -64)
  inboxEmpty:SetWidth(RIGHT - 40)
  inboxEmpty:SetWordWrap(true)
  inboxEmpty:SetSpacing(4)
  inboxEmpty:SetText(
    L["Nobody has whispered yet. Turn the autopilot on and post the ad: whoever answers appears here with their class, role and GS."]
  )
end

function RecruitTab.build(parent)
  buildFinder(parent)
  buildInbox(parent)
end

local function filtered()
  local list = {}
  local roster = ns.Group.roster()
  for _, player in ipairs(ns.Finder.results()) do
    local wanted = false
    for role, on in pairs(filters) do
      wanted = wanted or (on and player.roles[role])
    end
    if wanted and not roster[player.key] and not PugilistDB.avoid[player.key] then
      list[#list + 1] = player
    end
  end
  return list
end

local function finderMessage(count)
  local state = ns.Finder.state
  if state.searching then
    return L["Searching…"]
  elseif state.failed then
    return L["The search failed. Try again in a few seconds."]
  elseif not state.at then
    return L["Press Search to see who signed up alone for this raid."]
  elseif count == 0 then
    return L["Nobody signed up alone for this raid with these roles."]
  end
  return ""
end

local HIDDEN = { joined = true, dismissed = true }

function RecruitTab.refresh()
  local players = filtered()
  finderList:setItems(players)
  finderCount:SetText(#players > 0 and #players or "")
  finderEmpty:SetText(finderMessage(#players))
  finderEmpty:SetShown(#players == 0)
  searchButton:setEnabled(not ns.Finder.state.searching)
  listButton:setText(ns.Finder.listed() and L["Take the listing down"] or L["List the raid"])
  for role, chip in pairs(filterChips) do
    chip:setOn(filters[role])
  end
  local applicants = ns.Applicants.sorted(ns.Recruiter.all(), HIDDEN)
  inbox:setItems(applicants)
  inboxCount:SetText(#applicants > 0 and #applicants or "")
  inboxEmpty:SetShown(#applicants == 0)
end

---Searches when the last results are old. Called from the click that opens the tab.
function RecruitTab.searchIfOld()
  local age = ns.Finder.age()
  if not age or age > OLD_SEARCH then
    ns.Finder.search()
  end
end

ns.MainWindow.registerTab("recruit", RecruitTab)

return RecruitTab
