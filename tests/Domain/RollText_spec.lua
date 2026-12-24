local helpers = require("helpers")

describe("RollText", function()
  local RollText

  before_each(function()
    RollText = helpers.load("Domain/RollText.lua", {})
  end)

  it("reads English roll lines", function()
    local pattern = RollText.pattern("%s rolls %d (%d-%d)")
    local name, value, min, max = RollText.parse("Lil-Boke rolls 92 (1-100)", pattern)
    assert.are.same({ "Lil-Boke", 92, 1, 100 }, { name, value, min, max })
  end)

  it("reads Spanish roll lines", function()
    local pattern = RollText.pattern("%s tira los dados y obtiene %d (%d-%d).")
    local name, value, min, max =
      RollText.parse("Cashual tira los dados y obtiene 40 (1-99).", pattern)
    assert.are.same({ "Cashual", 40, 1, 99 }, { name, value, min, max })
  end)

  it("ignores other lines", function()
    local pattern = RollText.pattern("%s rolls %d (%d-%d)")
    assert.is_nil(RollText.parse("Lil-Boke has gone offline.", pattern))
    assert.is_nil(RollText.parse(nil, pattern))
  end)
end)
