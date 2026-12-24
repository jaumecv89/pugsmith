local helpers = require("helpers")

local ns = {}
for _, name in ipairs({
  "Names",
  "WhisperParser",
  "Comp",
  "Templates",
  "Applicants",
  "Groups",
  "Memory",
  "FinderList",
}) do
  helpers.load("Domain/" .. name .. ".lua", ns)
end

describe("WhisperParser", function()
  local cases = {
    { "resto sham 812 gs inv pls", class = "SHAMAN", role = "HEALER", score = 812, invite = true },
    { "prot warr gs: 840", class = "WARRIOR", role = "TANK", score = 840 },
    { "hola, hay hueco? soy holy priest 790 gs", class = "PRIEST", role = "HEALER", score = 790 },
    { "fury warrior", class = "WARRIOR", role = "DAMAGER" },
    { "inv", invite = true },
    { "+", invite = true },
  }
  for _, case in ipairs(cases) do
    it("reads '" .. case[1] .. "'", function()
      local got = ns.WhisperParser.parse(case[1])
      for _, field in ipairs({ "class", "role", "score", "invite" }) do
        assert.are.equal(case[field], got[field], field)
      end
      assert.is_true(got.applies)
    end)
  end

  it("takes a lone number as the score only when it was asked", function()
    assert.is_nil(ns.WhisperParser.parse("805").score)
    assert.are.equal(805, ns.WhisperParser.parse("805", { score = true }).score)
  end)

  it("hears questions and refusals", function()
    assert.are.same({ "sr" }, ns.WhisperParser.parse("sr?").topics)
    assert.are.same({ "hr" }, ns.WhisperParser.parse("any hr?").topics)
    local refused = ns.WhisperParser.parse("no thanks")
    assert.is_true(refused.no)
    assert.is_false(refused.applies)
  end)

  it("ignores ordinary talk", function()
    assert.is_false(ns.WhisperParser.parse("lol nice mount where did you get it").applies)
  end)
end)

describe("Comp", function()
  it("counts what is missing, never more than the free places", function()
    local plan = { size = 10, tanks = 2, healers = 2 }
    local members = {}
    for index = 1, 8 do
      members[index] = { role = "DAMAGER", class = "MAGE" }
    end
    local needs = ns.Comp.needs(plan, ns.Comp.count(members))
    assert.are.same({ TANK = 2, HEALER = 0, DAMAGER = 0, total = 2 }, needs)
    assert.are.equal("2 tanks", ns.Comp.needText(needs, ns.Templates.WORDS.en))
  end)
end)

describe("Templates", function()
  it("has every message in both languages", function()
    for _, kind in ipairs(ns.Templates.ORDER) do
      assert.is_string(ns.Templates.DEFAULTS.en[kind], kind)
      assert.is_string(ns.Templates.DEFAULTS.es[kind], kind)
    end
  end)

  it("drops an empty value with its separator and keeps unknown ones", function()
    assert.are.equal("LFM - end", ns.Templates.fill("LFM - %sr% - end", { sr = "" }))
    assert.are.equal("%what%", ns.Templates.fill("%what%", {}))
  end)

  it("splits long texts under the chat limit without losing words", function()
    local text = ("palabra ñandú "):rep(60):gsub("%s$", "")
    local pieces = ns.Templates.split(text)
    for _, piece in ipairs(pieces) do
      assert.is_true(#piece <= 255)
    end
    assert.are.equal(text, table.concat(pieces, " "))
  end)
end)

describe("Applicants", function()
  local plan, needs, held

  before_each(function()
    plan = { minScore = 700, askAchievement = false }
    needs = { TANK = 0, HEALER = 1, DAMAGER = 3, total = 4 }
    held = { TANK = 0, HEALER = 0, DAMAGER = 0, total = 0 }
  end)

  local function decide(text, mode)
    local applicant = ns.Applicants.new("kess", "Kess", 0)
    ns.Applicants.learn(applicant, ns.WhisperParser.parse(text), text, 0)
    local context = { plan = plan, needs = needs, held = held, mode = mode or "reply" }
    return ns.Applicants.decide(applicant, context), applicant
  end

  it("asks for what is missing", function()
    assert.are.same({ "spec", "score" }, (decide("inv")).missing)
    assert.are.same({ "score" }, (decide("mage")).missing)
  end)

  it("marks who fits, and invites them only in invite mode", function()
    assert.are.equal("ready", (decide("resto druid 800gs")).status)
    assert.is_true((decide("resto druid 800gs", "invite")).invite)
  end)

  it("turns away a low score and a full role", function()
    assert.are.equal("low", (decide("mage 650gs")).status)
    assert.are.equal("waitlist", (decide("prot warrior 800gs")).status)
  end)

  it("takes only the damage it is looking for", function()
    needs.reach, plan.reach = "RANGED", "RANGED"
    assert.are.equal("ready", (decide("mage 800gs")).status)
    assert.are.equal("ready", (decide("ele shaman 800gs")).status)
    assert.are.equal("waitlist", (decide("rogue 800gs")).status)
    assert.are.same({ "reach" }, (decide("shaman dps 800gs")).missing)
    assert.are.equal("waitlist", (decide("shaman melee dps 800gs")).status)
    assert.are.equal("ready", (decide("resto druid 800gs")).status)
  end)

  it("keeps the place of somebody already invited", function()
    held.HEALER, held.total = 1, 1
    assert.are.equal("waitlist", (decide("resto druid 800gs", "invite")).status)
  end)

  it("never whispers the same thing twice nor more than the limit", function()
    local _, applicant = decide("inv")
    assert.is_true(ns.Applicants.mayReply(applicant, "ask", 0, "spec"))
    ns.Applicants.replied(applicant, "ask", 0, "spec")
    assert.is_false(ns.Applicants.mayReply(applicant, "ask", 10, "spec"))
    for index = 1, ns.Applicants.MAX_REPLIES do
      ns.Applicants.replied(applicant, "x" .. index, 0)
    end
    assert.is_false(ns.Applicants.mayReply(applicant, "full", 10))
  end)

  it("takes the first on the waiting list whose role opened", function()
    local list = {}
    for index, role in ipairs({ "TANK", "HEALER", "HEALER" }) do
      local applicant = ns.Applicants.new("p" .. index, "P" .. index, 10 - index)
      applicant.status, applicant.role = "waitlist", role
      list[applicant.key] = applicant
    end
    assert.are.equal("p3", ns.Applicants.nextWaiting(list, needs, held).key)
  end)
end)

describe("Templates.usable", function()
  it("offers only the variables a message fills in", function()
    assert.is_false(ns.Templates.usable("advert").item)
    assert.is_true(ns.Templates.usable("award").item)
    assert.is_true(ns.Templates.usable("ask").missing)
    -- No default text uses one it cannot fill.
    for _, texts in pairs(ns.Templates.DEFAULTS) do
      for kind, text in pairs(texts) do
        for name in text:gmatch("%%(%a+)%%") do
          assert.is_true(ns.Templates.usable(kind)[name], kind .. " " .. name)
        end
      end
    end
  end)
end)

describe("Memory", function()
  local who = { name = "Kess", class = "MAGE", kind = "RANGED" }
  local DAY = 86400

  it("counts evenings, not sessions or roster changes", function()
    local record = ns.Memory.new(who)
    assert.is_true(ns.Memory.met(record, who, 1000, 1000))
    assert.is_false(ns.Memory.met(record, who, 1000, 1000 + 5 * 3600))
    assert.is_false(ns.Memory.met(record, who, 20000, 20000))
    assert.is_true(ns.Memory.met(record, who, DAY, DAY))
    assert.are.equal(2, record.raids)
  end)

  it("forgets the oldest without a mark", function()
    local records =
      { old = { raids = 1, last = 1, mark = "good" }, plain = { raids = 1, last = 2 } }
    for index = 1, ns.Memory.MAX - 1 do
      records["p" .. index] = { raids = 1, last = 10 + index }
    end
    ns.Memory.prune(records)
    assert.is_not_nil(records.old)
    assert.is_nil(records.plain)
    assert.is_not_nil(records.p1)
  end)
end)

describe("FinderList", function()
  local function player(name, class, note, roles)
    return { key = name, class = class, comment = note, roles = roles }
  end

  local function shape(rows)
    local parts = {}
    for index, row in ipairs(rows) do
      parts[index] = row.header or row.player.key
    end
    return table.concat(parts, " ")
  end

  it("groups by what is missing, notes first and low levels last", function()
    local dps = { DAMAGER = true }
    local players = {
      player("mage", "MAGE", "", dps),
      player("rogue", "ROGUE", "", dps),
      player("lock", "WARLOCK", "GS 830", dps),
      player("bear", "DRUID", "", { TANK = true, DAMAGER = true }),
      player("sham", "SHAMAN", "", dps),
      player("alt", "HUNTER", "|Kt830|k", dps),
    }
    players[6].level = 19
    local needs = { TANK = 0, HEALER = 0, DAMAGER = 4, total = 4, reach = "RANGED" }
    assert.are.equal(
      "RANGED lock mage alt DAMAGER bear sham MELEE rogue",
      shape(ns.FinderList.rows(players, needs))
    )
    assert.are.equal(
      "DAMAGER bear sham MELEE rogue",
      shape(ns.FinderList.rows(players, needs, "MELEE"))
    )
  end)

  it("sorts inside each role by a column, the empty ones last", function()
    local dps = { DAMAGER = true }
    local players = {
      player("a", "MAGE", "", dps),
      player("b", "MAGE", "", dps),
      player("c", "MAGE", "", dps),
    }
    players[1].zone, players[2].zone, players[3].zone = "", "Tanaris", "Ashenvale"
    local needs = { TANK = 0, HEALER = 0, DAMAGER = 3, total = 3 }
    assert.are.equal("RANGED c b a", shape(ns.FinderList.rows(players, needs, nil, nil, "zone")))
  end)

  it("leaves the game's code for a note whole, and nothing else", function()
    assert.are.equal("|Kt365|k", ns.FinderList.note("|Kt365|k"))
    assert.are.equal("||cffff0000red||r", ns.FinderList.note("|cffff0000red|r"))
    assert.are.equal("||Kt1||k ||Hitem:1||h", ns.FinderList.note("|Kt1|k |Hitem:1|h"))
    assert.are.equal("", ns.FinderList.note(nil))
  end)
end)

describe("Groups", function()
  local function raid()
    local members = {}
    for index = 1, 23 do
      local role = index <= 3 and "TANK" or index <= 8 and "HEALER" or "DAMAGER"
      members[index] = {
        key = string.format("m%02d", index),
        index = index,
        role = role,
        class = index % 2 == 0 and "MAGE" or "WARRIOR",
        group = math.ceil(index / 5),
      }
    end
    return members
  end

  it("puts a healer in every group and nobody in a sixth place", function()
    local members = raid()
    local plan = ns.Groups.arrange(members)
    local healers, load = {}, {}
    for _, member in ipairs(members) do
      local group = plan[member.key]
      load[group] = (load[group] or 0) + 1
      if member.role == "HEALER" then
        healers[group] = (healers[group] or 0) + 1
      end
    end
    for group = 1, 5 do
      assert.are.equal(1, healers[group])
      assert.is_true(load[group] <= 5)
    end
  end)

  it("gets there with the moves the game allows", function()
    local members = raid()
    local plan = ns.Groups.arrange(members)
    local steps = 0
    local move = ns.Groups.nextMove(members, plan)
    while move do
      steps = steps + 1
      assert.is_true(steps < 50, "never ends")
      local member = members[move.index]
      if move.with then
        local other = members[move.with]
        member.group, other.group = other.group, member.group
      else
        member.group = move.group
      end
      move = ns.Groups.nextMove(members, plan)
    end
    for _, member in ipairs(members) do
      assert.are.equal(plan[member.key], member.group)
    end
  end)
end)
