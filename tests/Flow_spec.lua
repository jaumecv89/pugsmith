-- Whole evenings through the game's events: what is said, who is invited, who gets the item.
local helpers = require("helpers")

describe("flow", function()
  local ns, stub

  before_each(function()
    stub = _G.wowstub
    stub.reset()
    ns = helpers.loadAddon()
    stub.fire("ADDON_LOADED", "Pugsmith")
    stub.group.raid = true
    stub.group.members = { { name = "Tester", class = "WARRIOR", group = 1 } }
    stub.fire("GROUP_ROSTER_UPDATE")
    stub.tick(1)
  end)

  local function whisper(name, text)
    stub.fire("CHAT_MSG_WHISPER", text, name)
    stub.tick(1)
  end

  local function join(name, class)
    stub.group.members[#stub.group.members + 1] = { name = name, class = class, group = 1 }
    stub.fire("GROUP_ROSTER_UPDATE")
    stub.tick(1)
  end

  local function said(channel)
    local count = 0
    for _, line in ipairs(stub.chat) do
      count = count + (line.channel == channel and 1 or 0)
    end
    return count
  end

  it("says nothing while the autopilot is off", function()
    whisper("Kess", "mage dps gs 800 inv")
    assert.are.equal(0, #stub.chat)
    assert.are.equal("ready", ns.Recruiter.get("kess").status)
  end)

  it("asks, then invites, and knows when they join", function()
    ns.Recruiter.setPlan("minScore", 700)
    ns.Recruiter.setMode("invite")
    whisper("Kess", "mage")
    assert.are.equal("Kess", stub.chat[1].target)
    assert.are.equal(0, #stub.invited)
    whisper("Kess", "805")
    assert.are.same({ "Kess" }, stub.invited)
    join("Kess", "MAGE")
    assert.are.equal("joined", ns.Recruiter.get("kess").status)
  end)

  it("only proposes the invitation in replies mode", function()
    ns.Recruiter.setMode("reply")
    whisper("Kess", "mage")
    assert.are.equal(0, #stub.invited)
    ns.Recruiter.invite("kess")
    assert.are.same({ "Kess" }, stub.invited)
  end)

  it("leaves alone who is on the never-invite list", function()
    ns.Recruiter.setMode("invite")
    _G.PugsmithDB.avoid.kess = { name = "Kess" }
    whisper("Kess", "mage inv")
    assert.are.equal(0, #stub.chat + #stub.invited)
  end)

  it("answers a question once", function()
    ns.Recruiter.setMode("reply")
    ns.Recruiter.setPlan("srLink", "https://softres.it/raid/x")
    whisper("Kess", "sr?")
    whisper("Kess", "sr?")
    assert.are.equal(1, #stub.chat)
    assert.is_true(stub.chat[1].text:find("softres.it/raid/x", 1, true) ~= nil)
  end)

  it("ignores hidden whispers and stays quiet in a boss fight", function()
    ns.Recruiter.setMode("invite")
    stub.fire("CHAT_MSG_WHISPER", stub.makeSecret(), "Kess")
    assert.are.equal(1, ns.Whispers.hiddenCount())
    stub.chatLocked = true
    whisper("Kess", "inv")
    assert.are.equal(0, #stub.chat)
  end)

  it("tells somebody in another group to leave it", function()
    ns.Recruiter.setMode("invite")
    whisper("Kess", "mage inv")
    stub.fire("CHAT_MSG_SYSTEM", "Kess is already in a group.")
    assert.are.equal("grouped", ns.Recruiter.get("kess").status)
    whisper("Kess", "left, inv")
    assert.are.equal(2, #stub.invited)
  end)

  it("switches itself off when the raid is full", function()
    ns.Recruiter.setPlan("size", 10)
    ns.Recruiter.setMode("invite")
    for index = 1, 9 do
      join("Mage" .. index, "MAGE")
    end
    assert.are.equal("off", ns.Recruiter.mode())
  end)

  it("turns the party into a raid before the invitations that need it", function()
    stub.group.raid = false
    join("Farol", "DRUID")
    ns.Inviter.invite("Kess")
    assert.are.equal(0, #stub.invited)
    stub.fire("GROUP_ROSTER_UPDATE")
    stub.tick(1)
    assert.are.same({ "Kess" }, stub.invited)
  end)

  it("posts the ad in the chosen channels, once per cooldown", function()
    stub.channels = { { id = 1, name = "General" }, { id = 4, name = "LookingForGroup" } }
    assert.are.equal("channel", ns.Recruiter.post())
    _G.PugsmithDB.channels.LookingForGroup = true
    assert.is_nil(ns.Recruiter.post())
    assert.are.equal("wait", ns.Recruiter.post())
    assert.are.equal(1, said("CHANNEL"))
    assert.are.equal(4, stub.chat[1].target)
    stub.tick(_G.PugsmithDB.settings.adCooldown)
    assert.is_nil(ns.Recruiter.post())
  end)

  it("shows a community's channel by its name", function()
    stub.channels = { { id = 1, name = "General" }, { id = 6, name = "Community:217:1" } }
    _G.ChatFrameUtil = {
      ResolveChannelName = function()
        return "Friends - Raids"
      end,
    }
    local channels = ns.Chat.channels()
    _G.ChatFrameUtil = nil
    assert.are.equal("General", channels[1].label)
    assert.are.equal("Community:217:1", channels[2].name)
    assert.are.equal("Friends - Raids", channels[2].label)
  end)

  it("searches the finder for lone players of this raid", function()
    stub.finder.results = {
      {
        leaderName = "Mirlo",
        numMembers = 1,
        comment = "|Kt830|k",
        generalPlaystyle = 3,
        player = { classFilename = "HUNTER", level = 60, lfgRoles = { dps = true } },
      },
      { leaderName = "Lider", numMembers = 12, player = {} },
    }
    assert.is_true(ns.Finder.search())
    assert.are.same({ 901 }, stub.finder.searches[1].activities)
    stub.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
    assert.are.equal(1, #ns.Finder.results())
    -- The note is a code, not a score.
    assert.are.equal("FunSerious", ns.Finder.results()[1].style)
    assert.are.equal("|Kt830|k", ns.PersonCard.describe("mirlo").note)
    ns.Recruiter.contact(ns.Finder.results()[1])
    assert.are.equal("contacted", ns.Recruiter.get("mirlo").status)
    assert.is_nil(ns.Recruiter.get("mirlo").score)
  end)

  it("remembers who raided, once per session, and never the player", function()
    join("Kess", "MAGE")
    assert.is_nil(ns.Players.get("kess"))
    ns.LootMaster.startSession()
    stub.fire("GROUP_ROSTER_UPDATE")
    join("Farol", "DRUID")
    assert.are.equal(1, ns.Players.get("kess").raids)
    assert.are.equal(1, ns.Players.get("farol").raids)
    assert.is_nil(ns.Players.get("tester"))
    ns.LootMaster.endSession()
    ns.LootMaster.startSession()
    assert.are.equal(1, ns.Players.get("kess").raids)
  end)

  it("leaves a no-show for the leader to invite", function()
    ns.Players.mark("kess", "missed", { name = "Kess", class = "MAGE", kind = "RANGED" })
    ns.Recruiter.setMode("invite")
    whisper("Kess", "mage inv")
    assert.are.equal(0, #stub.invited)
    assert.are.equal("ready", ns.Recruiter.get("kess").status)
    ns.Players.mark("kess", "missed")
    assert.is_nil(ns.Players.get("kess"))
  end)

  it("asks one player after another", function()
    local function signed(name)
      return {
        leaderName = name,
        numMembers = 1,
        comment = "",
        player = { classFilename = "HUNTER", level = 60, lfgRoles = { dps = true } },
      }
    end
    stub.finder.results = { signed("Ana"), signed("Bea"), signed("Cid"), signed("Dan") }
    ns.Players.mark("cid", "missed", { name = "Cid", class = "HUNTER", kind = "RANGED" })
    ns.MainWindow.open("recruit")
    ns.Finder.search()
    stub.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
    ns.RecruitTab.setView("finder", "ana")
    ns.RecruitTab.refresh()
    for _ = 1, 3 do
      ns.PersonCard.ask()
      stub.tick(1)
    end
    assert.are.equal(3, said("WHISPER"))
    assert.are.equal("contacted", ns.Recruiter.get("dan").status)
    assert.is_nil(ns.Recruiter.get("cid"))
  end)

  it("searches again from a key press, and drops who leaves the finder", function()
    local function signed(name)
      return {
        leaderName = name,
        numMembers = 1,
        comment = "",
        player = { classFilename = "HUNTER", level = 60, lfgRoles = { dps = true } },
      }
    end
    local function press()
      for _, frame in ipairs(stub.frames) do
        if frame.scripts.OnKeyDown and frame:IsVisible() then
          assert.is_true(frame.keyboard and frame.propagates)
          frame.scripts.OnKeyDown(frame, "W")
        end
      end
    end
    stub.finder.results = { signed("Ana"), signed("Bea") }
    ns.MainWindow.open("recruit")
    ns.RecruitTab.setView("finder")
    ns.Finder.search()
    stub.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
    local searches = #stub.finder.searches

    stub.tick(40)
    press()
    assert.are.equal(searches, #stub.finder.searches)

    _G.PugsmithDB.settings.finderAuto = true
    ns.RecruitTab.refresh()
    stub.tick(40)
    assert.are.equal(searches, #stub.finder.searches)
    press()
    press()
    assert.are.equal(searches + 1, #stub.finder.searches)
    stub.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
    press()
    assert.are.equal(searches + 1, #stub.finder.searches)

    -- Nothing moves while the player is about to click.
    ns.Recruiter.contact(ns.Finder.results()[1])
    ns.RecruitTab.choose("ana")
    local still = ns.Finder.still
    ns.Finder.still = function()
      return true
    end
    stub.finder.results[1].isDelisted = true
    stub.fire("LFG_LIST_SEARCH_RESULT_UPDATED", 1)
    stub.tick(2)
    assert.are.equal(2, #ns.Finder.results())
    ns.Finder.still = still
    stub.tick(1)
    assert.are.equal("bea", ns.Finder.results()[1].key)
    assert.are.equal(1, #ns.Finder.results())
    -- The conversation with who left stays open: asking for the next one starts from it.
    ns.RecruitTab.refresh()
    ns.RecruitTab.nextToAsk()
    assert.are.equal("contacted", ns.PersonCard.status("ana"))

    -- A search from the game's window replaces the results these came from.
    stub.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
    stub.finder.results = {}
    stub.fire("LFG_LIST_SEARCH_RESULT_UPDATED", 1)
    stub.tick(1)
    assert.are.equal(1, #ns.Finder.results())
  end)

  it("keeps both sides of a conversation", function()
    whisper("Kess", "hello")
    assert.is_true(ns.Recruiter.say("kess", " hi, spec? "))
    assert.are.equal("hi, spec?", stub.chat[1].text)
    stub.fire("CHAT_MSG_WHISPER_INFORM", "hi, spec?", "Kess")
    stub.fire("CHAT_MSG_WHISPER_INFORM", "dinner later?", "Friend")
    local messages = ns.Recruiter.get("kess").messages
    assert.are.equal(2, #messages)
    assert.is_true(messages[2].mine)
    assert.is_nil(ns.Recruiter.get("friend"))
  end)

  it("asks for ranged only in the ad, and counts melee and ranged", function()
    join("Kess", "MAGE")
    join("Farol", "DRUID")
    ns.Recruiter.setPlan("reach", "RANGED")
    assert.is_true(ns.Recruiter.message("advert"):find("ranged dps", 1, true) ~= nil)
    local counts = ns.Recruiter.counts()
    assert.are.same({ 1, 1, 3 }, { counts.MELEE, counts.RANGED, counts.DAMAGER })
    _G.PugsmithDB.roles.farol = "MELEE"
    assert.are.equal(2, ns.Recruiter.counts().MELEE)
  end)

  it("arranges the raid one move at a time", function()
    for index = 1, 9 do
      join("Mage" .. index, "MAGE")
      stub.group.members[#stub.group.members].group = index < 5 and 1 or 2
    end
    _G.PugsmithDB.roles.mage1, _G.PugsmithDB.roles.mage2 = "HEALER", "HEALER"
    stub.fire("GROUP_ROSTER_UPDATE")
    stub.tick(1)
    ns.Recruiter.arrange()
    assert.is_true(#stub.moves <= 1)
    stub.tick(20)
    local groups = {}
    for _, member in ipairs(ns.Group.members()) do
      if member.role == "HEALER" then
        groups[member.group] = true
      end
    end
    assert.are.same({ true, true }, groups)
  end)

  it("posts the soft reserve link every few minutes until the loot session starts", function()
    join("Kess", "MAGE")
    ns.Recruiter.setPlan("srLink", "https://softres.it/raid/x")
    stub.tick(5)
    assert.are.equal(0, said("RAID"))
    ns.Recruiter.setPlan("srRepeat", true)
    stub.tick(5)
    assert.are.equal(1, said("RAID"))
    stub.tick(_G.PugsmithDB.settings.linkMinutes * 60)
    assert.are.equal(2, said("RAID"))
    ns.LootMaster.startSession()
    stub.tick(_G.PugsmithDB.settings.linkMinutes * 60)
    assert.are.equal(2, said("RAID"))
  end)

  it("keeps each raid's own link, and none without soft reserves", function()
    ns.Recruiter.setPlan("srLink", "https://softres.it/raid/ony")
    ns.Recruiter.setPlan("raid", "hyjal")
    assert.are.equal("", ns.Recruiter.link())
    ns.Recruiter.setPlan("raid", "onyxia")
    assert.are.equal("https://softres.it/raid/ony", ns.Recruiter.link())
    ns.Recruiter.setPlan("loot", "council")
    assert.are.equal("Loot rules: loot council.", ns.Recruiter.message("rules"))
  end)

  describe("loot", function()
    before_each(function()
      join("Kess", "MAGE")
      join("Farol", "DRUID")
      stub.packed = '{"metadata":{"id":"x"},"softreserves":[{"name":"Kess","items":[{"id":7}]}]}'
      assert.is_true(ns.LootMaster.import("packedexport"))
      stub.items[7] = { name = "Ring", link = "|Hitem:7|h[Ring]|h", quality = 4 }
      ns.LootMaster.startSession()
      ns.LootMaster.addLink("|Hitem:7|h[Ring]|h")
    end)

    it("rolls a reserved item among its reserves and gives it", function()
      local drop = ns.LootMaster.pending()[1]
      ns.LootMaster.roll(drop.id)
      stub.fire("CHAT_MSG_SYSTEM", "Farol rolls 99 (1-100)")
      stub.fire("CHAT_MSG_SYSTEM", "Kess rolls 12 (1-100)")
      stub.tick(30)
      assert.is_false(ns.LootMaster.rolling())
      local ranked = ns.LootMaster.ranking()
      assert.are.equal(1, #ranked)
      ns.LootMaster.award(drop.id, ranked[1].key, ranked[1].kind, ranked[1].value)
      assert.are.equal(0, #ns.LootMaster.pending())
      assert.are.equal("Ring - Kess (SR 12)", ns.Loot.export(ns.LootMaster.session()))
      assert.are.equal(1, said("RAID_WARNING"))
    end)

    it("lets everybody roll once when the raid does not use reserves", function()
      ns.Recruiter.setPlan("loot", "free")
      local drop = ns.LootMaster.pending()[1]
      ns.LootMaster.roll(drop.id)
      stub.fire("CHAT_MSG_SYSTEM", "Kess rolls 12 (1-100)")
      stub.fire("CHAT_MSG_SYSTEM", "Farol rolls 99 (1-99)")
      stub.fire("CHAT_MSG_SYSTEM", "Farol rolls 40 (1-100)")
      local ranked = ns.LootMaster.ranking()
      assert.are.equal("farol", ranked[1].key)
      assert.are.equal("ROLL", ranked[1].kind)
      assert.are.equal(2, #ranked)
    end)

    it("gives a drop by hand", function()
      ns.Recruiter.setPlan("loot", "council")
      local drop = ns.LootMaster.pending()[1]
      ns.GiveWindow.open(drop.id)
      ns.LootMaster.award(drop.id, "farol", "GIVEN")
      assert.is_false(_G.PugsmithGiveWindow:IsShown())
      assert.are.equal("Ring - Farol", ns.Loot.export(ns.LootMaster.session()))
    end)

    it("reminds only who has no reserve", function()
      stub.chat = {}
      ns.LootMaster.remind()
      stub.tick(3)
      assert.are.equal(1, #stub.chat)
      assert.are.equal("Farol", stub.chat[1].target)
    end)

    it("refuses a text that is not an export", function()
      assert.is_false(ns.LootMaster.import("hello"))
      assert.is_false(ns.LootMaster.import("{broken"))
      assert.is_not_nil(_G.PugsmithDB.softres)
    end)
  end)
end)
