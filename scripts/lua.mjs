// Lua 5.1 in Node (WebAssembly), so the tests and the preview run without installing Lua.
// Files reach Lua through read_file(); loadfile, require and io.lines are built on it.
import { readdirSync, readFileSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import bindings from "lua-wasm-bindings/dist/lua.51.js";

const { lauxlib, lua, lualib } = bindings;
export const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");

export function luaFiles(folder) {
  return readdirSync(path.join(ROOT, folder), { recursive: true, withFileTypes: true })
    .filter((entry) => entry.isFile() && /\.(lua|toc)$/.test(entry.name))
    .map((entry) => path.relative(ROOT, path.join(entry.parentPath, entry.name)).replaceAll("\\", "/"));
}

const PRELUDE = `
function loadfile(path)
  if not FILES[path] then return nil, "no file " .. path end
  return loadstring(FILES[path], "@" .. path)
end
function io.lines(path) return (FILES[path] .. "\\n"):gmatch("(.-)\\n") end
function io.open(path) return FILES[path] and { close = function() end } or nil end
function io.popen()
  local names = {}
  for path in pairs(FILES) do
    if path:find("^Pugilist/.*%.lua$") then names[#names + 1] = path end
  end
  local index = 0
  return { lines = function() return function() index = index + 1 return names[index] end end, close = function() end }
end
package.loaders = { function(name)
  local path = "tests/" .. name .. ".lua"
  if FILES[path] then return assert(loadfile(path)) end
end }
`;

/** Runs a Lua chunk with the addon and test files at hand and returns the string it returns. */
export function runLua(code, extra = {}) {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  const run = (source, name) => {
    const size = Buffer.byteLength(source);
    let status = lauxlib.luaL_loadbuffer(L, source, size, name);
    if (status === 0) status = lua.lua_pcall(L, 0, 1, 0);
    if (status !== 0) throw new Error(lua.lua_tostring(L, -1));
  };
  // Long bracket literals of a level no file uses.
  const quote = (text) => `[=====[\n${text}]=====]`;
  run("FILES = {}", "=files");
  const files = Object.fromEntries(
    [...luaFiles("Pugilist"), ...luaFiles("tests")].map((file) => [
      file,
      readFileSync(path.join(ROOT, file), "utf8").replaceAll("\r\n", "\n"),
    ]),
  );
  for (const [name, text] of Object.entries({ ...files, ...extra })) {
    run(`FILES[${JSON.stringify(name)}] = ${quote(text)}`, "=files");
  }
  run(PRELUDE, "=prelude");
  run(code, "=main");
  const result = lua.lua_tostring(L, -1);
  lua.lua_close(L);
  return result;
}
