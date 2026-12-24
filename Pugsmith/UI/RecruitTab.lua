-- The Recruit tab: on the left who signed up in the Group Finder, who whispered, or who raided with
-- the player before; on the right
-- the chosen person (UI/PersonCard). With nobody chosen the finder and the known players
-- are a table as wide as the window.
local _, ns = ...

local RecruitTab = {}
ns.RecruitTab = RecruitTab

local L = ns.L
local LEFT, WIDE, HEIGHT = 540, 1072, 572
local ROW, TABLE_ROW = 43, 32
local NAME_WIDTH = 190
-- A row's text: all of it for the note, less when the buttons show under the mouse.
local TEXT, TEXT_OVER = 456, 290
local OLD_SEARCH = 60

local views, roleTabs, list, empty, searchButton, listButton
local view, role = "finder", "ALL"
local card, sheet, heads, auto, keys
local column
local chosen
local items = {}
local HIDDEN = { joined = true, dismissed = true }

local function c()
  return ns.Theme.colors
end

---Opens somebody's card, or goes back to the whole table.
---@param key string|nil
function RecruitTab.choose(key)
  chosen = key
  RecruitTab.refresh()
  for index, item in ipairs(items) do
    if key and item.key == key then
      list.reveal(index)
    end
  end
end

-- The buttons of a row only show under the mouse: the list is read, not a wall of buttons.
local function paintSide(row)
  local item, over = row.item, row.over
  if not item or item.header then
    for _, piece in ipairs({ row.ask, row.invite, row.state, row.zone }) do
      piece:Hide()
    end
    if row.style then
      row.style:Hide()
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
  if row.style then
    row.style:SetShown(fresh and not over)
  else
    row.note:SetWidth((over or badge) and TEXT_OVER or TEXT)
  end
end

local function paintFill(row)
  local item = row.item
  local on = item and not item.header and item.key == chosen
  row.fill:setShown(on or (row.over and item and not item.header) or false)
  row.fill:setColor(on and c().zoneDim or c().raisedRow)
  row.mark:SetShown(on or false)
end

-- What the rows of the list and of the table share.
local function buildCommon(row, height)
  row.fill = ns.Widgets.round(row, 6, c().surface, "fill", "BACKGROUND", -4)
  row.mark = row:CreateTexture(nil, "ARTWORK")
  row.mark:SetSize(2, height - 14)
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
  row.icon = ns.Widgets.classIcon(person, height - 12 > 28 and 28 or 22)
  row.icon:SetPoint("LEFT", 10, 0)
  row.name = ns.Widgets.label(person, 14, c().ink, "strong")
  -- Tank, healer and damage at most.
  row.roles = {}
  for index = 1, 3 do
    row.roles[index] = ns.Widgets.roleIcon(person, 14)
  end
  row.score = ns.Widgets.label(person, 12, c().ink, "medium")
  row.known = ns.Widgets.label(person, 12, c().dim, "medium")
  row.note = ns.Widgets.label(person, 13, c().ink)
  row.unread = CreateFrame("Frame", nil, person)
  row.unread:SetSize(8, 8)
  row.unread:SetPoint("TOPLEFT", 33, -4)
  row.unread.dot = ns.Widgets.round(row.unread, 4, c().zone)
  row.zone = ns.Widgets.label(row, 12, c().dim)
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
      RecruitTab.choose(
        row.item.key ~= chosen and row.item.key or view == "whispers" and chosen or nil
      )
    end
  end)
end

local function buildRow(row)
  buildCommon(row, ROW)
  for index, icon in ipairs(row.roles) do
    icon:SetPoint("LEFT", row.name, "RIGHT", 8 + (index - 1) * 18, 0)
  end
  row.known:SetPoint("LEFT", row.score, "RIGHT", 8, 0)
  row.note:SetPoint("TOPLEFT", 48, -24)
  row.zone:SetJustifyH("RIGHT")
end

-- The table's columns: where each starts and how wide it is. The buttons take the place of the
-- last two under the mouse.
local COLUMNS = {
  { id = "name", label = "Player", x = 42, width = 164 },
  { id = "role", label = "Role", x = 214, width = 54 },
  { id = "note", label = "Note", x = 374, width = 442 },
  { id = "style", label = "Playstyle", x = 824, width = 92 },
  { id = "zone", label = "Zone", x = 920, width = 124 },
}
local TAG_X, TAG_WIDTH = 262, 108
-- Where the notes start: the room for the tags is theirs when nobody has one.
local noteX = COLUMNS[3].x

local function placeNote(piece)
  piece:SetPoint("LEFT", noteX, 0)
  piece:SetWidth(COLUMNS[3].x + COLUMNS[3].width - noteX)
end

local function buildTableRow(row)
  buildCommon(row, TABLE_ROW)
  row.style = ns.Widgets.label(row, 12, c().mute)
  for _, each in ipairs(COLUMNS) do
    if each.id ~= "role" then
      row[each.id]:SetPoint("LEFT", each.x, 0)
      row[each.id]:SetWidth(each.width)
    end
  end
  for index, icon in ipairs(row.roles) do
    icon:SetPoint("LEFT", COLUMNS[2].x + (index - 1) * 18, 0)
  end
  row.known:SetPoint("LEFT", TAG_X, 0)
  row.known:SetWidth(TAG_WIDTH)
  row.ask:SetHeight(25)
  row.invite:SetHeight(25)
  -- The whole note when it does not fit.
  ns.Widgets.tip(row, function()
    local cut = row.item and not row.item.header and row.note:IsTruncated()
    return ns.Group.readable(cut) and cut and row.note:GetText() or nil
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

-- What is remembered of somebody, in two words.
local function tagText(record)
  local again = record and record.raids > 0 and view ~= "known"
  return ns.Words.mark(record) or again and L["Raided with you"] or ""
end

-- The part of a row that does not depend on where its pieces are. Returns who it is, or nil for a
-- heading.
local function paintCommon(row, item)
  row.item = item
  row.section:SetShown(item.header ~= nil)
  row.person:SetShown(item.header == nil)
  ns.Theme.paint(row.mark, c().zone)
  paintFill(row)
  paintSide(row)
  if item.header then
    paintSection(row, item)
    return nil
  end
  local who = ns.PersonCard.describe(item.key)
  local record = ns.Players.get(item.key)
  row.icon:setClass(who.class)
  row.name:SetText(who.name)
  row.name:SetTextColor(ns.Widgets.classColor(who.class))
  row.note:SetText(view == "known" and ns.Words.memory(record) or who.last)
  for index, icon in ipairs(row.roles) do
    icon:SetShown(who.roles[index] ~= nil)
    if who.roles[index] then
      icon:setRole(who.roles[index], who.roles[index] == "DAMAGER" and c().mute or nil)
    end
  end
  row.known:SetText(tagText(record))
  local standing = ns.Memory.standing(record)
  row.known:SetTextColor(unpack(standing > 0 and c().good or standing < 0 and c().warn or c().mute))
  row.zone:SetTextColor(unpack(who.atRaid and c().good or c().dim))
  row.unread:SetShown(item.applicant ~= nil and item.applicant.unread == true)
  row.unread.dot:setColor(c().zone)
  return who
end

local function scoreText(who)
  return who.tooLow and string.format(L["Level %d"], who.level)
    or who.score and "GS " .. who.score
    or ""
end

local function paintTableRow(row, item)
  local who = paintCommon(row, item)
  if not who then
    return
  end
  -- One label for both: the level when it is too low, or what is remembered.
  if who.tooLow then
    row.known:SetText(scoreText(who))
    row.known:SetTextColor(unpack(c().warn))
  end
  placeNote(row.note)
  row.style:SetText(who.style or "")
  row.zone:SetText(who.zone)
end

local function paintRow(row, item)
  row.name:SetWidth(0)
  local who = paintCommon(row, item)
  if not who then
    return
  end
  local second = row.note:GetText() or ""
  row.name:SetWidth(math.min(NAME_WIDTH, row.name:GetStringWidth() + 1))
  row.name:ClearAllPoints()
  -- Without a note the name sits in the middle, so the ones who wrote something stand out.
  if second ~= "" then
    row.name:SetPoint("TOPLEFT", 48, -4)
  else
    row.name:SetPoint("LEFT", 48, 0)
  end
  row.score:ClearAllPoints()
  row.score:SetPoint("LEFT", row.name, "RIGHT", 10 + #who.roles * 18, 0)
  row.score:SetText(scoreText(who))
  row.score:SetTextColor(unpack(who.tooLow and c().warn or c().ink))
  -- On the name's line, in what the name leaves free.
  local taken = 48 + row.name:GetWidth() + 10 + #who.roles * 18 + 22
  taken = taken + row.score:GetStringWidth() + row.known:GetStringWidth()
  local free = LEFT - 22 - 12 - taken
  row.zone:ClearAllPoints()
  row.zone:SetPoint("RIGHT", row, "TOPRIGHT", -12, second ~= "" and -13 or -ROW / 2)
  row.zone:SetWidth(math.max(1, free))
  local zone = who.style and who.style .. "  ·  " .. who.zone or who.zone
  row.zone:SetText(free > 50 and zone or "")
end

-- The names of the columns; in the finder a click sorts by them.
local function buildHeads()
  heads = CreateFrame("Frame", nil, card)
  heads:SetPoint("TOPLEFT", 6, -86)
  heads:SetSize(WIDE - 12, 24)
  heads.byId = {}
  for _, each in ipairs(COLUMNS) do
    local head = CreateFrame("Button", nil, heads)
    head:SetSize(each.width, 24)
    head:SetPoint("LEFT", each.x, 0)
    head.label = ns.Widgets.label(head, 11, c().dim, "medium")
    head.label:SetPoint("LEFT")
    head.label:SetText(L[each.label])
    -- By role is the order the list comes in; a note cannot be read, so it cannot be sorted.
    head.sorts = each.id ~= "note"
    head:SetScript("OnClick", function()
      if head.sorts and view == "finder" then
        column = each.id ~= "role" and each.id or nil
        sheet.toTop()
        RecruitTab.refresh()
      end
    end)
    ns.Widgets.tip(head, function()
      return head.sorts and view == "finder" and L["Click: sort by this"] or nil
    end)
    heads.byId[each.id] = head
  end
  local rule = ns.Widgets.rule(heads)
  rule:SetPoint("BOTTOMLEFT", 10, 0)
  rule:SetPoint("BOTTOMRIGHT", -20, 0)
end

local function anyTag()
  for _, item in ipairs(items) do
    if item.key then
      local tagged = tagText(ns.Players.get(item.key)) ~= ""
      if tagged or ns.PersonCard.describe(item.key).tooLow then
        return true
      end
    end
  end
  return false
end

local function paintHeads()
  noteX = anyTag() and COLUMNS[3].x or TAG_X
  placeNote(heads.byId.note)
  local finder = view == "finder"
  for id, head in pairs(heads.byId) do
    local on = finder and id == (column or "role")
    head.label:SetTextColor(unpack(on and c().ink or c().dim))
  end
  heads.byId.style:SetShown(finder)
  heads.byId.zone:SetShown(finder)
  heads.byId.note.label:SetText(finder and L["Note"] or L["Raids together"])
end

local function buildList(parent)
  card = ns.Widgets.card(parent)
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
    sheet.toTop()
    RecruitTab.refresh()
  end, { size = 12, height = 28, pad = 20 })
  roleTabs:SetPoint("TOPLEFT", 12, -52)
  listButton = ns.Widgets.button(card, L["List the raid"], "quiet", ns.FinderCard.toggleListing)
  listButton:SetPoint("TOPRIGHT", -12, -51)
  ns.Widgets.tip(
    listButton,
    L["Puts your raid in the Group Finder. The note is typed in the game's own window."]
  )

  list = ns.Widgets.list(card, ROW, buildRow, paintRow)
  sheet = ns.Widgets.list(card, TABLE_ROW, buildTableRow, paintTableRow)
  sheet:SetPoint("TOPLEFT", 6, -112)
  sheet:SetSize(WIDE - 12, HEIGHT - 118)
  buildHeads()
  empty = {
    finder = ns.Widgets.empty(card, "Search"),
    whispers = ns.Widgets.empty(card, "Post"),
    known = ns.Widgets.empty(card, "Chat"),
  }
  for _, piece in pairs(empty) do
    piece:SetPoint("CENTER", 0, -20)
  end
end

-- Moving the list under the mouse would make the player click on somebody else, and closing a card
-- would lose what they are typing.
local function mustStayStill()
  if not card:IsVisible() or view ~= "finder" then
    return false
  end
  return list:IsVisible() and list:IsMouseOver()
    or sheet:IsVisible() and sheet:IsMouseOver()
    or GetCurrentKeyBoardFocus() ~= nil
end

local function ageText()
  local age = ns.Finder.age()
  if ns.Finder.state.searching then
    return L["Searching…"]
  elseif not age then
    return ""
  elseif PugsmithDB.settings.finderAuto and mustStayStill() then
    return L["Paused: mouse on the list"]
  elseif age < 60 then
    return string.format(L["Updated %d s ago"], age)
  end
  return string.format(L["Updated %d min ago"], age / 60)
end

-- The game only searches from a click or a key press, so no timer can do it. Any key the player
-- presses while the list is open, to walk or to cast, is used to search again.
local function listen()
  local wanted = PugsmithDB.settings.finderAuto and view == "finder"
  -- A frame that did not pass the keys on would leave the player unable to move, and the game
  -- refuses that setting in combat: until it is made, the frame does not hear the keyboard.
  if wanted and not keys.ready and not InCombatLockdown() then
    keys:SetPropagateKeyboardInput(true)
    keys:EnableKeyboard(true)
    keys:SetScript("OnKeyDown", ns.Finder.refreshIfOld)
    keys.ready = true
  end
  keys:SetShown(wanted and keys.ready == true)
end

local function buildAuto()
  keys = CreateFrame("Frame", nil, card)
  keys:Hide()
  auto = ns.Widgets.toggle(card, L["Auto-refresh"], function()
    local settings = PugsmithDB.settings
    settings.finderAuto = not settings.finderAuto
    if settings.finderAuto then
      ns.Finder.refreshIfOld()
    end
    RecruitTab.refresh()
  end)
  auto:SetPoint("RIGHT", searchButton, "LEFT", -18, 0)
  ns.Widgets.tip(
    auto,
    L["The game only searches when you press something: with this on, any key, even to walk, searches again every 30 seconds."]
  )
  auto.age = ns.Widgets.label(auto, 12, c().dim)
  auto.age:SetPoint("RIGHT", auto, "LEFT", -16, 0)
  local passed = 0
  auto:SetScript("OnUpdate", function(_, elapsed)
    passed = passed + elapsed
    if passed >= 0.5 then
      passed = 0
      auto.age:SetText(ageText())
    end
  end)
end

function RecruitTab.build(parent)
  buildList(parent)
  buildAuto()
  ns.Finder.still = mustStayStill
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

-- Somebody who has left the finder keeps their card while there is a conversation.
local function stillTalking(key)
  local applicant = ns.Recruiter.get(key)
  if view ~= "finder" or not applicant or applicant.status == "dismissed" then
    return false
  end
  for _, player in ipairs(ns.Finder.results()) do
    if player.key == key then
      return false
    end
  end
  return not PugsmithDB.avoid[key] and not ns.Group.roster()[key]
end

-- Keeps the chosen person while they are on the list. Whispers always show somebody; the others go
-- back to the table.
local function keepChoice()
  local first
  for _, item in ipairs(items) do
    if item.key and item.key == chosen then
      return
    end
    first = first or item.key
  end
  if not (chosen and stillTalking(chosen)) then
    chosen = view == "whispers" and first or nil
  end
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
    RecruitTab.choose(following)
  end
end

function RecruitTab.refresh()
  local players = signedUp()
  local known = ns.Players.all()
  local applicants = ns.Applicants.sorted(ns.Recruiter.all(), HIDDEN)
  local finder = view == "finder"
  local wanted = role ~= "ALL" and role or nil
  if finder then
    items = ns.FinderList.rows(players, ns.Recruiter.needs(), wanted, PugsmithDB.players, column)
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
  local closable = view ~= "whispers"
  local wide = closable and not chosen
  card:SetWidth(wide and WIDE or LEFT)
  list:SetShown(not wide)
  sheet:SetShown(wide and #items > 0)
  heads:SetShown(wide and #items > 0)
  -- Beside a card there is no room for it; it goes on working.
  auto:SetShown(finder and wide and #items > 0)
  auto:setOn(PugsmithDB.settings.finderAuto)
  auto.age:SetText(ageText())
  listen()
  if wide then
    paintHeads()
    sheet:setItems(items)
  else
    list:setItems(items)
  end
  paintEmpty(#items == 0)
  ns.PersonCard.show(chosen, closable)
end

---@param value string "finder", "whispers" or "known"
---@param key string|nil the person to show
function RecruitTab.setView(value, key)
  view, chosen = value, key
  if list then
    list.toTop()
    sheet.toTop()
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
