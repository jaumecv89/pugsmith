// Runs the busted specs with a small stand-in for busted (CI runs the real one).
//   npm test [part of a spec's path]
import { luaFiles, runLua } from "./lua.mjs";

const SHIM = `
local real_print = print
local results, stack, befores = {}, {}, {}
function describe(name, fn)
  stack[#stack + 1] = name
  befores[#befores + 1] = {}
  fn()
  stack[#stack], befores[#befores] = nil, nil
end
function before_each(fn) table.insert(befores[#befores], fn) end
function it(name, fn)
  local ok, problem = xpcall(function()
    for _, list in ipairs(befores) do for _, before in ipairs(list) do before() end end
    fn()
  end, function(e) return type(e) == "string" and e .. "\\n" .. debug.traceback("", 2) or tostring(e) end)
  results[#results + 1] = (ok and "ok   " or "FAIL ") .. table.concat(stack, " ") .. " " .. name .. (ok and "" or "\\n" .. problem)
end
local function show(v)
  if type(v) ~= "table" then return tostring(v) end
  local parts = {}
  for k, x in pairs(v) do parts[#parts + 1] = tostring(k) .. "=" .. show(x) end
  table.sort(parts)
  return "{" .. table.concat(parts, ", ") .. "}"
end
local function same(a, b)
  if type(a) ~= "table" or type(b) ~= "table" then return a == b end
  for k, v in pairs(a) do if not same(v, b[k]) then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end
local function check(ok, text, note) if not ok then error((note and note .. ": " or "") .. text, 3) end end
local original_assert = assert
assert = setmetatable({
  are = {
    equal = function(a, b, note) check(a == b, "expected " .. show(a) .. ", got " .. show(b), note) end,
    same = function(a, b, note) check(same(a, b), "expected " .. show(a) .. ", got " .. show(b), note) end,
  },
  is_true = function(v, note) check(v == true, "expected true, got " .. show(v), note) end,
  is_false = function(v, note) check(v == false, "expected false, got " .. show(v), note) end,
  is_nil = function(v, note) check(v == nil, "expected nil, got " .. show(v), note) end,
  is_not_nil = function(v, note) check(v ~= nil, "expected a value", note) end,
  is_table = function(v, note) check(type(v) == "table", "expected a table, got " .. show(v), note) end,
  is_string = function(v, note) check(type(v) == "string", "expected a string, got " .. show(v), note) end,
}, { __call = function(_, ...) return original_assert(...) end })
require("wowstub")
SPEC_RESULTS = results
`;

const only = process.argv[2] ?? "";
const specs = luaFiles("tests").filter((file) => file.endsWith("_spec.lua") && file.includes(only));
let failed = 0;
let passed = 0;
for (const spec of specs) {
  let output;
  try {
    output = runLua(`${SHIM}\nassert(loadfile("${spec}"))()\nreturn table.concat(SPEC_RESULTS, "\\0"):gsub("%z", "\\n@@")`);
  } catch (error) {
    output = `FAIL ${spec}\n${error.message}`;
  }
  for (const line of (output ?? "").split("\n@@")) {
    if (line.startsWith("FAIL")) {
      failed++;
      console.log(`${spec}\n  ${line}\n`);
    } else if (line) passed++;
  }
}
console.log(`${passed} passed, ${failed} failed`);
process.exitCode = failed ? 1 : 0;
