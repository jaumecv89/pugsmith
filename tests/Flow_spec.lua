-- Whole evenings through the game's events: what is said, who is invited, who gets the item.
local helpers = require("helpers")

describe("flow", function()
  local ns, stub

  before_each(function()
    stub = _G.wowstub
    stub.reset()
    ns = helpers.loadAddon()
    stub.fire("ADDON_LOADED", "Pugilist")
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
    _G.PugilistDB.avoid.kess = { name = "Kess" }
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
    _G.PugilistDB.channels.LookingForGroup = true
    assert.is_nil(ns.Recruiter.post())
    assert.are.equal("wait", ns.Recruiter.post())
    assert.are.equal(1, said("CHANNEL"))
    assert.are.equal(4, stub.chat[1].target)
    stub.tick(_G.PugilistDB.settings.adCooldown)
    assert.is_nil(ns.Recruiter.post())
  end)

  it("searches the finder for lone players of this raid", function()
    stub.finder.results = {
      {
        leaderName = "Mirlo",
        numMembers = 1,
        comment = "",
        player = { classFilename = "HUNTER", level = 60, lfgRoles = { dps = true } },
      },
      { leaderName = "Lider", numMembers = 12, player = {} },
    }
    assert.is_true(ns.Finder.search())
    assert.are.same({ 901 }, stub.finder.searches[1].activities)
    stub.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
    assert.are.equal(1, #ns.Finder.results())
    ns.Recruiter.contact(ns.Finder.results()[1])
    assert.are.equal("contacted", ns.Recruiter.get("mirlo").status)
  end)

  it("arranges the raid one move at a time", function()
    for index = 1, 9 do
      join("Mage" .. index, "MAGE")
      stub.group.members[#stub.group.members].group = index < 5 and 1 or 2
    end
    _G.PugilistDB.roles.mage1, _G.PugilistDB.roles.mage2 = "HEALER", "HEALER"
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
      assert.is_not_nil(_G.PugilistDB.softres)
    end)
  end)
end)
