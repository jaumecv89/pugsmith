-- The Recruit tab: on the left who signed up in the Group Finder, who whispered, or who raided with
-- the player before; on the right
-- the chosen person (UI/PersonCard).
local _, ns = ...

local RecruitTab = {}
ns.RecruitTab = RecruitTab

local L = ns.L
local LEFT, HEIGHT = 540, 572
local ROW = 43
local NAME_WIDTH = 190
-- A row's text: all of it for the note, less when the buttons show under the mouse.
local TEXT, TEXT_OVER = 456, 290
local OLD_SEARCH = 60

local views, roleTabs, list, empty, searchButton, listButton
local view, role = "finder", "ALL"
local chosen
local items = {}
local HIDDEN = { joined = true, dismissed = true }

local function c()
  return ns.Theme.colors
end

local function choose(key)
  chosen = key
  RecruitTab.refresh()
end

-- The buttons of a row only show under the mouse: the list is read, not a wall of buttons.
local function paintSide(row)
  local item, over = row.item, row.over
  if not item or item.header then
    for _, piece in ipairs({ row.ask, row.invite, row.state, row.zone }) do
      piece:Hide()
    end
    return
  end
  local status = ns.PersonCard.status(item.key)
  local fresh = status == nil
  local invitable = ns.PersonCard.canInvite(item.key)
  row.ask:SetShown(over and fresh)
  row.invite:SetShown(over and invitable)
  local badge = not fresh and not (over and invitable)
  row.state:SetShown(badge)
  if badge then
    row.state:set(ns.Words.status(status))
  end
  row.zone:SetShown(fresh and not over)
  row.note:SetWidth((over or badge) and TEXT_OVER or TEXT)
end

local function paintFill(row)
  local item = row.item
  local on = item and not item.header and item.key == chosen
  row.fill:setShown(on or (row.over and item and not item.header) or false)
  row.fill:setColor(on and c().zoneDim or c().surface)
  row.mark:SetShown(on or false)
end

local function buildRow(row)
  row.fill = ns.Widgets.round(row, 6, c().surface, "fill", "BACKGROUND", -4)
  row.mark = row:CreateTexture(nil, "ARTWORK")
  row.mark:SetSize(2, ROW - 16)
  row.mark:SetPoint("LEFT", 0, 0)

  row.section = CreateFrame("Frame", nil, row)
  row.section:SetAllPoints()
  row.section.icon = ns.Widgets.roleIcon(row.section, 14)
  row.section.icon:SetPoint("BOTTOMLEFT", 10, 7)
  row.section.name = ns.Widgets.label(row.section, 13, c().ink, "strong")
  row.section.name:SetPoint("BOTTOMLEFT", 30, 6)
  row.section.detail = ns.Widgets.label(row.section, 12, c().mute)
  row.section.detail:SetPoint("LEFT", row.section.name, "RIGHT", 8, 0)

  local person = CreateFrame("Frame", nil, row)
  person:SetAllPoints()
  row.person = person
  row.icon = ns.Widgets.classIcon(person, 28)
  row.icon:SetPoint("LEFT", 10, 0)
  row.name = ns.Widgets.label(person, 14, c().ink, "strong")
  row.roles = {}
  -- Tank, healer and damage at most.
  for index = 1, 3 do
    row.roles[index] = ns.Widgets.roleIcon(person, 14)
    row.roles[index]:SetPoint("LEFT", row.name, "RIGHT", 8 + (index - 1) * 18, 0)
  end
  row.score = ns.Widgets.label(person, 12, c().ink, "medium")
  row.known = ns.Widgets.label(person, 12, c().dim, "medium")
  row.known:SetPoint("LEFT", row.score, "RIGHT", 8, 0)
  row.note = ns.Widgets.label(person, 13, c().ink)
  row.note:SetPoint("TOPLEFT", 48, -24)
  row.unread = CreateFrame("Frame", nil, person)
  row.unread:SetSize(8, 8)
  row.unread:SetPoint("TOPLEFT", 33, -4)
  row.unread.dot = ns.Widgets.round(row.unread, 4, c().zone)
  row.zone = ns.Widgets.label(row, 12, c().dim)
  row.zone:SetJustifyH("RIGHT")
  row.state = ns.Widgets.badge(row)
  row.state:SetPoint("RIGHT", -12, 0)
  row.invite = ns.Widgets.button(row, L["Invite"], "ghost", function()
    ns.PersonCard.invite(row.item)
  end)
  row.invite:SetPoint("RIGHT", -6, 0)
  row.ask = ns.Widgets.button(row, L["Ask"], "ghost", function()
    ns.Recruiter.contact(row.item.player or ns.Players.asSignedUp(row.item.key))
  end)
  row.ask:SetPoint("RIGHT", row.invite, "LEFT", -6, 0)
  ns.Widgets.tip(row.ask, ns.PersonCard.askHelp)

  local function hover(over)
    row.over = over
    paintFill(row)
    paintSide(row)
  end
  -- Moving onto one of its buttons leaves the row for the game, not for the player.
  for _, piece in ipairs({ row, row.ask, row.invite }) do
    piece:HookScript("OnEnter", function()
      hover(true)
    end)
    piece:HookScript("OnLeave", function()
      hover(row:IsMouseOver())
    end)
  end
  row:SetScript("OnClick", function()
    if not row.item.header then
      choose(row.item.key)
    end
  end)
end

local function paintSection(row, item)
  local needs = ns.Recruiter.needs()
  local missing = ns.FinderList.missing(item.header, needs)
  local unknown = item.header == "DAMAGER"
  row.section.icon:setRole(item.header, unknown and c().mute or nil)
  row.section.name:SetText(unknown and L["DPS, melee or ranged"] or ns.Words.roles(item.header))
  local text = L["you need no more"]
  if missing > 0 then
    local damage = ns.Comp.split(item.header) == "DAMAGER" and not needs.reach
    text = string.format(damage and L["you need %d dps of any kind"] or L["you need %d"], missing)
  end
  row.section.detail:SetText(item.count .. "  ·  " .. text)
end

local function paintRow(row, item)
  row.item = item
  row.section:SetShown(item.header ~= nil)
  row.person:SetShown(item.header == nil)
  ns.Theme.paint(row.mark, c().zone)
  paintFill(row)
  paintSide(row)
  if item.header then
    paintSection(row, item)
    return
  end
  local who = ns.PersonCard.describe(item.key)
  local record = ns.Players.get(item.key)
  local second = view == "known" and ns.Words.memory(record) or who.last
  row.icon:setClass(who.class)
  row.name:SetWidth(0)
  row.name:SetText(who.name)
  row.name:SetWidth(math.min(NAME_WIDTH, row.name:GetStringWidth() + 1))
  row.name:SetTextColor(ns.Widgets.classColor(who.class))
  row.name:ClearAllPoints()
  -- Without a note the name sits in the middle, so the ones who wrote something stand out.
  if second ~= "" then
    row.name:SetPoint("TOPLEFT", 48, -4)
  else
    row.name:SetPoint("LEFT", 48, 0)
  end
  row.note:SetText(second)
  for index, icon in ipairs(row.roles) do
    icon:SetShown(who.roles[index] ~= nil)
    if who.roles[index] then
      icon:setRole(who.roles[index], who.roles[index] == "DAMAGER" and c().mute or nil)
    end
  end
  row.score:ClearAllPoints()
  row.score:SetPoint("LEFT", row.name, "RIGHT", 10 + #who.roles * 18, 0)
  row.score:SetText(
    who.tooLow and string.format(L["Level %d"], who.level) or who.score and "GS " .. who.score or ""
  )
  row.score:SetTextColor(unpack(who.tooLow and c().warn or c().ink))
  local mark = ns.Words.mark(record)
  local again = record and record.raids > 0 and view ~= "known"
  row.known:SetText(mark or again and L["Raided with you"] or "")
  local standing = ns.Memory.standing(record)
  row.known:SetTextColor(unpack(standing > 0 and c().good or standing < 0 and c().warn or c().mute))
  -- On the name's line, in what the name leaves free.
  local taken = 48 + row.name:GetWidth() + 10 + #who.roles * 18 + 22
  taken = taken + row.score:GetStringWidth() + row.known:GetStringWidth()
  local free = LEFT - 22 - 12 - taken
  row.zone:ClearAllPoints()
  row.zone:SetPoint("RIGHT", row, "TOPRIGHT", -12, second ~= "" and -13 or -ROW / 2)
  row.zone:SetWidth(math.max(1, free))
  local zone = who.style and who.style .. "  ·  " .. who.zone or who.zone
  row.zone:SetText(free > 50 and zone or "")
  row.zone:SetTextColor(unpack(who.atRaid and c().good or c().dim))
  row.unread:SetShown(item.applicant ~= nil and item.applicant.unread == true)
  row.unread.dot:setColor(c().zone)
end

local function buildList(parent)
  local card = ns.Widgets.card(parent)
  card:SetPoint("TOPLEFT", 24, 0)
  card:SetSize(LEFT, HEIGHT)
  views = ns.Widgets.tabs(card, {
    { value = "finder", label = L["Group Finder"] },
    { value = "whispers", label = L["Whispers"] },
    { value = "known", label = L["Known"] },
  }, function(value)
    RecruitTab.setView(value)
    RecruitTab.refresh()
  end)
  views:SetPoint("TOPLEFT", 12, -12)
  searchButton = ns.Widgets.button(card, L["Search"], "ghost", function()
    ns.Finder.search()
  end)
  searchButton:SetPoint("TOPRIGHT", -12, -13)

  local options = { { value = "ALL", label = L["All"] } }
  for index, each in ipairs({ "TANK", "HEALER", "MELEE", "RANGED" }) do
    options[index + 1] = { value = each, label = ns.Words.roles(each) }
  end
  roleTabs = ns.Widgets.tabs(card, options, function(value)
    role = value
    list.toTop()
    RecruitTab.refresh()
  end, { size = 12, height = 28, pad = 20 })
  roleTabs:SetPoint("TOPLEFT", 12, -52)
  listButton = ns.Widgets.button(card, L["List the raid"], "quiet", ns.FinderCard.toggleListing)
  listButton:SetPoint("TOPRIGHT", -4, -51)
  ns.Widgets.tip(
    listButton,
    L["Puts your raid in the Group Finder. The note is typed in the game's own window."]
  )

  list = ns.Widgets.list(card, ROW, buildRow, paintRow)
  empty = {
    finder = ns.Widgets.empty(card, "Search"),
    whispers = ns.Widgets.empty(card, "Post"),
    known = ns.Widgets.empty(card, "Chat"),
  }
  for _, piece in pairs(empty) do
    piece:SetPoint("CENTER", 0, -20)
  end
end

function RecruitTab.build(parent)
  buildList(parent)
  ns.PersonCard.build(parent, 24 + LEFT + 16, HEIGHT)
end

local function signedUp()
  local found = {}
  local roster = ns.Group.roster()
  for _, player in ipairs(ns.Finder.results()) do
    local applicant = ns.Recruiter.get(player.key)
    local dismissed = applicant and applicant.status == "dismissed"
    if not roster[player.key] and not PugsmithDB.avoid[player.key] and not dismissed then
      found[#found + 1] = player
    end
  end
  return found
end

local function paintEmpty(shown)
  for name, piece in pairs(empty) do
    piece:SetShown(shown and name == view)
  end
  local state = ns.Finder.state
  local title, help = L["Look for players"], L["See who signed up alone for this raid."]
  if state.searching then
    title, help = L["Searching…"], ""
  elseif state.failed then
    title, help = L["The search failed"], L["Try again in a few seconds."]
  elseif state.at then
    title, help = L["Nobody for now"], L["Nobody signed up alone for this raid with these roles."]
  end
  empty.finder:set(title, help, not state.searching and L["Search"] or nil, ns.Finder.search)
  empty.whispers:set(
    L["No whispers yet"],
    L["Post the ad with the autopilot on: whoever answers appears here with their class, role and GS."],
    L["Post ad"],
    ns.Hero.post
  )
  empty.known:set(
    L["Nobody yet"],
    L["Whoever is in the raid while a loot session is open is remembered here for the next one."]
  )
end

local function withCount(text, count)
  return count > 0 and text .. "  " .. count or text
end

-- Keeps the chosen person while they are on the list, or takes the first one.
local function keepChoice()
  local first
  for _, item in ipairs(items) do
    if item.key and item.key == chosen then
      return
    end
    first = first or item.key
  end
  chosen = first
end

---After asking somebody, chooses the next one for a role that is missing.
function RecruitTab.nextToAsk()
  if view ~= "finder" or ns.PersonCard.status(chosen) ~= "contacted" then
    return
  end
  local following = ns.FinderList.nextToAsk(items, ns.Recruiter.needs(), chosen, function(key)
    return ns.PersonCard.status(key) ~= nil
  end)
  if following then
    choose(following)
    for index, item in ipairs(items) do
      if item.key == following then
        list.reveal(index)
      end
    end
  end
end

function RecruitTab.refresh()
  local players = signedUp()
  local known = ns.Players.all()
  local applicants = ns.Applicants.sorted(ns.Recruiter.all(), HIDDEN)
  local finder = view == "finder"
  local wanted = role ~= "ALL" and role or nil
  if finder then
    items = ns.FinderList.rows(players, ns.Recruiter.needs(), wanted, PugsmithDB.players)
    for _, item in ipairs(items) do
      item.key = item.player and item.player.key
    end
  elseif view == "known" then
    items = ns.Players.all(wanted)
  else
    items = {}
    for index, applicant in ipairs(applicants) do
      items[index] = { key = applicant.key, applicant = applicant }
    end
  end
  keepChoice()
  local current = chosen and ns.Recruiter.get(chosen)
  if current then
    current.unread = nil
  end

  views:setLabel("finder", withCount(L["Group Finder"], #players))
  views:setLabel("whispers", withCount(L["Whispers"], #applicants))
  views:setLabel("known", withCount(L["Known"], #known))
  views:setValue(view)
  roleTabs:setValue(role)
  roleTabs:SetShown(view ~= "whispers")
  searchButton:SetShown(finder and #items > 0)
  searchButton:setEnabled(not ns.Finder.state.searching)
  listButton:SetShown(finder)
  listButton:setText(ns.Finder.listed() and L["Take the listing down"] or L["List the raid"])
  local top = view ~= "whispers" and 86 or 54
  list:ClearAllPoints()
  list:SetPoint("TOPLEFT", 6, -top)
  list:SetSize(LEFT - 12, HEIGHT - top - 6)
  list:setItems(items)
  paintEmpty(#items == 0)
  ns.PersonCard.show(chosen)
end

---@param value string "finder", "whispers" or "known"
---@param key string|nil the person to show
function RecruitTab.setView(value, key)
  view, chosen = value, key
  if list then
    list.toTop()
  end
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
