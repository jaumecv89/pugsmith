local helpers = require("helpers")

describe("locales", function()
  local en, es

  before_each(function()
    local ns = {}
    en = helpers.load("Locales/enUS.lua", ns)
    es = helpers.load("Locales/esES.lua", ns)
  end)

  it("translates every English key into Spanish", function()
    for key in pairs(en) do
      assert.is_string(es[key], "missing esES translation: " .. key)
    end
  end)

  it("has no Spanish key without an English source", function()
    for key in pairs(es) do
      assert.is_true(en[key] == true, "esES key not in enUS: " .. key)
    end
  end)

  it("keeps the same format placeholders", function()
    for key, value in pairs(es) do
      local _, expected = key:gsub("%%[sd]", "")
      local _, actual = value:gsub("%%[sd]", "")
      assert.are.equal(expected, actual, "placeholder mismatch: " .. key)
    end
  end)
end)
