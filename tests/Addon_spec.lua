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
