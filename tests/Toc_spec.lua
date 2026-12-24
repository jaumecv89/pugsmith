local helpers = require("helpers")

-- Lists Lua files under Pugilist/ using the shell, since Lua 5.1 has no directory API.
local function luaFilesOnDisk()
  local files = {}
  local pipe = assert(io.popen('find Pugilist -name "*.lua"'))
  for line in pipe:lines() do
    files[#files + 1] = (line:gsub("^Pugilist/", ""))
  end
  pipe:close()
  return files
end

describe("Pugilist.toc", function()
  it("lists only files that exist", function()
    for _, file in ipairs(helpers.tocFiles()) do
      local handle = io.open("Pugilist/" .. file)
      assert.is_not_nil(handle, "listed in TOC but missing: " .. file)
      handle:close()
    end
  end)

  it("lists every Lua file of the addon", function()
    local listed = {}
    for _, file in ipairs(helpers.tocFiles()) do
      listed[file] = true
    end
    for _, file in ipairs(luaFilesOnDisk()) do
      assert.is_true(listed[file] == true, "file not in TOC: " .. file)
    end
  end)

  it("loads Core/Init.lua last", function()
    local files = helpers.tocFiles()
    assert.are.equal("Core/Init.lua", files[#files])
  end)
end)
