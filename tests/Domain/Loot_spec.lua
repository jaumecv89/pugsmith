local helpers = require("helpers")

local ns = {}
for _, name in ipairs({ "Names", "Json", "SoftRes", "Loot" }) do
  helpers.load("Domain/" .. name .. ".lua", ns)
end

local function roster(...)
  local members = {}
  for _, name in ipairs({ ... }) do
    members[ns.Names.key(name)] = { name = name, class = "MAGE" }
  end
  return members
end

describe("Json", function()
  it("reads what softres.it writes", function()
    local data = ns.Json.decode('{"a":[1,2.5,-3],"b":{"c":"\\u00e9 \\"x\\""},"d":null,"e":true}')
    assert.are.same({ 1, 2.5, -3 }, data.a)
    assert.are.equal('é "x"', data.b.c)
    assert.is_true(data.e)
  end)

  it("refuses broken text", function()
    for _, text in ipairs({ "", "{", '{"a":}', "[1,]", "nope", '{"a":1} x' }) do
      assert.is_nil((ns.Json.decode(text)), text)
    end
  end)
end)

describe("SoftRes", function()
  local export = {
    metadata = { id = "abc123" },
    softreserves = {
      { name = "Kess", class = "Hunter", plusOnes = 1, items = { { id = 10 }, { id = 10 } } },
      { name = "Brassa", class = "Mage", items = { { id = 10 }, { id = 20 } } },
      { name = "Stranger", class = "Mage", items = { { id = 20 } } },
      { name = "|cffff0000Evil", items = { { id = "x" } } },
    },
    hardreserves = { { id = 30, ["for"] = "Guild" } },
  }

  it("reads the Gargul export and matches it with the raid", function()
    local softres = ns.SoftRes.fromExport(export)
    assert.are.equal("https://softres.it/raid/abc123", softres.url)
    assert.are.equal(3, #softres.players)
    local view = ns.SoftRes.match(softres, roster("Kess Vale", "Brasa", "Farol"), {})
    assert.are.equal(2, view.byItem[10][2].count)
    assert.are.equal("Kess Vale", view.byItem[10][2].name)
    assert.are.same({ "farol" }, view.missing)
    assert.are.equal("Stranger", view.unmatched[1].name)
    assert.are.equal("Guild", ns.SoftRes.items(softres, view)[1].hard)
  end)

  it("follows a link made by hand", function()
    local view =
      ns.SoftRes.match(ns.SoftRes.fromExport(export), roster("Farol"), { stranger = "farol" })
    assert.are.equal("farol", view.byItem[20][1].key)
  end)

  it("reads the CSV export", function()
    local softres =
      ns.SoftRes.fromCsv('ItemId,Name,Class,Note,Plus\n10,Kess,Hunter,"a, b",2\n20,Kess,Hunter,,2')
    assert.are.same({ 10, 20 }, softres.players[1].items)
    assert.are.equal("a, b", softres.players[1].note)
    assert.is_nil(ns.SoftRes.fromCsv("hello,world\n1,2"))
  end)
end)

describe("Loot", function()
  it("lets only the reserves roll, once per reserve", function()
    local round = { holders = { mirlo = 2, kess = 1 }, rolls = {}, used = {} }
    assert.is_true((ns.Loot.addRoll(round, "mirlo", "Mirlo", 10, 1, 100)))
    assert.is_true((ns.Loot.addRoll(round, "mirlo", "Mirlo", 90, 1, 100)))
    assert.is_false((ns.Loot.addRoll(round, "mirlo", "Mirlo", 99, 1, 100)))
    assert.is_false((ns.Loot.addRoll(round, "zed", "Zed", 100, 1, 100)))
    assert.is_false((ns.Loot.addRoll(round, "kess", "Kess", 100, 50, 100)))
    assert.are.equal(90, round.rolls[1].value)
  end)

  it("ranks main spec first, then fewer +1, then the roll, and sees a tie", function()
    local rolls = {
      { key = "a", kind = "OS", value = 99 },
      { key = "b", kind = "MS", value = 80 },
      { key = "c", kind = "MS", value = 20 },
    }
    assert.are.equal("b", ns.Loot.rank(rolls)[1].key)
    assert.are.equal("c", ns.Loot.rank(rolls, { b = 1 })[1].key)
    rolls[3].value = 80
    assert.is_true(select(2, ns.Loot.rank(rolls)))
  end)

  it("keeps the night's ledger", function()
    local session = ns.Loot.newSession("onyxia", 0)
    local items = { { id = 1, name = "Ring", quality = 4 }, { id = 2, name = "Axe", quality = 4 } }
    assert.are.equal(2, #ns.Loot.addDrops(session, "corpse", items, "Onyxia", 0))
    assert.are.equal(0, #ns.Loot.addDrops(session, "corpse", items, "Onyxia", 0))
    ns.Loot.award(session.drops[1], { key = "kess", name = "Kess" }, "MS", 88, 5)
    assert.are.same({ kess = 1 }, ns.Loot.plusOnes(session))
    assert.are.equal("Ring - Kess (MS 88)", ns.Loot.export(session))
    ns.Loot.award(session.drops[2], nil, "DE", nil, 6)
    assert.are.same({ { key = "kess", name = "Kess", count = 1 } }, ns.Loot.received(session))
    ns.Loot.undo(session.drops[2])
    ns.Loot.undo(session.drops[1])
    assert.are.equal(2, #ns.Loot.list(session, "pending"))
  end)

  it("reads the trade time", function()
    assert.are.equal(6120, ns.Loot.parseTime("1 hr 42 min"))
    assert.are.equal(3480, ns.Loot.parseTime("58 min"))
  end)
end)
