local helpers = require("helpers")

describe("addon", function()
  local ns

  before_each(function()
    _G.wowstub.reset()
    ns = helpers.loadAddon()
    _G.wowstub.fire("ADDON_LOADED", "Pugsmith")
  end)

  it("starts with the default plan and the autopilot off", function()
    assert.are.equal("onyxia", _G.PugsmithDB.plan.raid)
    assert.are.equal("off", ns.Recruiter.mode())
    assert.are.equal("dev", ns.Init.version())
  end)

  it("reads the loot switches of the first version", function()
    local function system(plan)
      return ns.DB.cleanAccount({ plan = plan }).plan.loot
    end
    assert.are.equal("softres", system({}))
    assert.are.equal("council", system({ softReserve = false, msos = true, council = true }))
    assert.are.equal("msos", system({ softReserve = false, msos = true, council = false }))
    assert.are.equal("free", system({ softReserve = false, msos = false, council = false }))
    assert.are.equal("council", system({ loot = "council" }))
  end)

  it("draws every tab, alone and in test mode", function()
    for _ = 1, 2 do
      for _, tab in ipairs({ "raid", "recruit", "loot", "messages", "settings" }) do
        ns.MainWindow.open(tab)
        _G.wowstub.tick(1)
        assert.are.equal(tab, ns.MainWindow.current())
      end
      for _, view in ipairs({ "given", "reserves", "drops" }) do
        ns.LootTab.setView(view)
        ns.MainWindow.open("loot")
      end
      ns.Simulator.start()
      _G.wowstub.tick(20)
    end
  end)

  it("keeps a control lit while the mouse is on it, whatever paints it again", function()
    local button = ns.Widgets.button(_G.UIParent, "Go", "ghost")
    local function edge()
      return button.regions[#button.regions - 1].tint
    end
    local rest = edge()[4]
    button.scripts.OnEnter(button)
    local lit = edge()[4]
    assert.is_true(lit > rest)
    button:setKind("ghost")
    button:setText("Go on")
    assert.are.equal(lit, edge()[4])
    button.scripts.OnLeave(button)
    assert.are.equal(rest, edge()[4])
  end)

  it("moves a list by its bar", function()
    local seen = {}
    local list = ns.Widgets.list(_G.UIParent, 20, function() end, function(_, item, index)
      seen[index] = item
    end)
    list:SetPoint("TOPLEFT")
    list:SetSize(100, 100)
    local items = {}
    for index = 1, 30 do
      items[index] = index
    end
    list:setItems(items)
    assert.is_nil(seen[30])
    local y = 500
    _G.GetCursorPosition = function()
      return 0, y
    end
    local rail = list.children[1]
    rail.scripts.OnMouseDown(rail)
    y = 0
    rail.scripts.OnUpdate(rail)
    assert.are.equal(30, seen[30])
    rail.scripts.OnMouseUp(rail)
    assert.is_nil(rail.scripts.OnUpdate)
  end)

  it("survives the mouse over everything, alone and in test mode", function()
    for _ = 1, 2 do
      for _, tab in ipairs({ "raid", "recruit", "loot", "messages", "settings" }) do
        ns.MainWindow.open(tab)
        _G.wowstub.tick(1)
        for _, frame in ipairs(_G.wowstub.frames) do
          if frame:IsVisible() and frame.scripts.OnEnter then
            frame.scripts.OnEnter(frame)
            if frame.scripts.OnLeave then
              frame.scripts.OnLeave(frame)
            end
          end
        end
      end
      ns.Simulator.start()
      _G.wowstub.tick(20)
      ns.Finder.search()
    end
  end)

  it("puts the player's own data back after test mode, and sends nothing", function()
    _G.PugsmithDB.plan.srLink = "https://softres.it/raid/mine"
    ns.Simulator.start()
    ns.Recruiter.setMode("invite")
    _G.wowstub.tick(30)
    assert.is_true(#ns.Simulator.said() > 3)
    _G.wowstub.fire("PLAYER_LOGOUT")
    assert.are.equal("https://softres.it/raid/mine", _G.PugsmithDB.plan.srLink)
    assert.is_nil(_G.PugsmithDB.session)
    assert.is_nil(_G.PugsmithDB.softres)
    assert.are.equal(0, #_G.wowstub.chat)
    assert.are.equal(0, #_G.wowstub.invited)
  end)

  it("leaves test mode from the window's header", function()
    ns.Simulator.start()
    ns.MainWindow.open("raid")
    local leave = _G.PugsmithMainWindow.header.leave
    assert.is_true(leave:IsShown())
    leave.scripts.OnClick(leave)
    _G.wowstub.tick(1)
    assert.is_false(ns.Simulator.active)
    assert.is_false(leave:IsShown())
  end)

  it("adds a tab to the game's Group Finder that opens Recruit", function()
    _G.LFGParentFrame = _G.CreateFrame("Frame", nil, _G.UIParent)
    _G.LFGParentFrame.WhoListingTab = _G.CreateFrame("Frame", nil, _G.LFGParentFrame)
    _G.wowstub.fire("ADDON_LOADED", "Blizzard_GroupFinder_VanillaStyle")
    local tab = _G.PugsmithFinderTab
    local card = _G.PugsmithFinderCard
    assert.is_true(card:IsVisible())
    PugsmithDB.settings.finderCard = false
    ns.FinderCard.refresh()
    assert.is_false(card:IsShown())
    PugsmithDB.settings.finderCard = true
    ns.FinderCard.refresh()
    assert.is_true(card:IsShown())
    tab.mouseUp(tab, "LeftButton", true)
    assert.are.equal("recruit", ns.MainWindow.current())
    assert.are.equal(1, #_G.wowstub.finder.searches)
    assert.is_false(_G.LFGParentFrame:IsShown())
    _G.LFGParentFrame, _G.PugsmithFinderTab = nil, nil
  end)

  it("lists the raid with the playstyle the game asks for", function()
    assert.is_nil(ns.Finder.toggleListing())
    assert.are.same({ 901 }, _G.wowstub.finder.listing.activityIDs)
    assert.are.equal(3, _G.wowstub.finder.listing.generalPlaystyle)
    ns.Finder.toggleListing()
    ns.Recruiter.setPlan("playstyle", "Expert")
    ns.Finder.toggleListing()
    assert.are.equal(4, _G.wowstub.finder.listing.generalPlaystyle)
    assert.are.same({ style = "Expert", note = "" }, ns.Finder.listing())
    ns.Recruiter.setPlan("playstyle", "Learning")
    assert.is_nil(ns.Finder.updateListing())
    local sent = _G.wowstub.finder.listing
    assert.are.same({ 1, 1, true }, {
      sent.generalPlaystyle,
      sent.voiceMode,
      sent.newPlayerFriendly,
    })
    ns.Finder.toggleListing()
    assert.is_nil(ns.Finder.listing())
  end)

  it("answers /pug", function()
    _G.SlashCmdList.PUGSMITH("")
    assert.is_true(ns.MainWindow.isShown())
    _G.SlashCmdList.PUGSMITH("")
    assert.is_false(ns.MainWindow.isShown())
    _G.SlashCmdList.PUGSMITH("nonsense")
    assert.is_true(#_G.wowstub.printed > 3)
    _G.SlashCmdList.PUGSMITH("debug")
  end)
end)
