// Draws the addon's windows without the game: the addon runs in Lua 5.1 with tests/wowstub.lua, the
// frames it creates are read back and painted on a canvas, and each scene becomes a PNG in preview/.
//   npm run preview [-- scene…]
// Item icons come from Wowhead's image server and are kept in preview/.cache.
import { existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import path from "node:path";
import opentype from "opentype.js";
import { chromium } from "playwright";
import { ROOT, runLua } from "./lua.mjs";

// Spanish has its own folder, so both languages can be drawn at once.
const OUT = path.join(ROOT, "preview", process.argv.includes("--es") ? "es" : "");
const CACHE = path.join(ROOT, "preview", ".cache");
mkdirSync(CACHE, { recursive: true });
mkdirSync(OUT, { recursive: true });

// Lua run after the addon starts, and the window to capture.
const main = (tab, more = "") =>
  `ns.Simulator.start() stub.tick(24) ${more} ns.MainWindow.open("${tab}") stub.tick(1)`;
const STRESS = `local list = ns.Simulator.members()
  for i = #list + 1, 40 do list[i] = { key = "long" .. i, name = "Maximiliana Montenegro", class = "DRUID", role = i % 2 == 0 and "HEALER" or "DAMAGER", group = math.ceil(i / 5), online = i % 7 ~= 0 } end
  ns.Events.send("ROSTER") stub.tick(1)`;
const SCENES = {
  raid: main("raid"),
  recruit: main("recruit", "ns.Finder.search() stub.tick(1)"),
  chosen: main("recruit", 'ns.Finder.search() stub.tick(1) ns.RecruitTab.setView("finder", "destello")'),
  "known-table": main("recruit", 'ns.RecruitTab.setView("known")'),
  untagged: main("recruit", 'ns.Finder.search() PugsmithDB.players = {} for _, p in ipairs(ns.Finder.results()) do p.level = 60 end'),
  whispers: main("recruit", 'ns.RecruitTab.setView("whispers", "kess") ns.Recruiter.say("kess", "Hi! We start in ten minutes, are you ready to come with flasks and the key?")'),
  known: main("recruit", 'ns.RecruitTab.setView("known", "baluarte")'),
  loot: main("loot"),
  reserves: main("loot", 'ns.LootTab.setView("reserves")'),
  given: main("loot", 'ns.LootTab.setView("given")'),
  messages: main("messages"),
  settings: main("settings"),
  "no-channel": `stub.channels = { { id = 1, name = "General" }, { id = 2, name = "LookingForGroup" } } ns.MainWindow.open("messages") stub.tick(2)`,
  empty: `ns.MainWindow.open("raid") stub.tick(2)`,
  hyjal: main("raid", 'ns.Recruiter.setPlan("raid", "hyjal")'),
  "empty-recruit": `ns.MainWindow.open("recruit") stub.tick(2)`,
  "empty-loot": `ns.MainWindow.open("loot") stub.tick(2)`,
  roll: main("raid", "ns.LootMaster.roll(PugsmithDB.session.drops[2].id) stub.tick(8)"),
  winner: main("raid", "ns.LootMaster.roll(PugsmithDB.session.drops[3].id) stub.tick(40)"),
  import: "ns.LootTab.openImport()",
  council: main("raid", 'ns.Recruiter.setPlan("loot", "council")'),
  msos: main("raid", 'ns.Recruiter.setPlan("loot", "msos")'),
  "council-loot": main("loot", 'ns.Recruiter.setPlan("loot", "council")'),
  give: main("raid", "ns.GiveWindow.open(PugsmithDB.session.drops[2].id)"),
  finder: 'LFGParentFrame = CreateFrame("Frame", nil, UIParent) LFGParentFrame:SetSize(384, 512) LFGParentFrame:SetPoint("CENTER", -200, 0) LFGParentFrame.WhoListingTab = CreateFrame("Frame", nil, LFGParentFrame) LFGParentFrame.WhoListingTab:SetSize(44, 44) LFGParentFrame.WhoListingTab:SetPoint("TOPLEFT", LFGParentFrame, "TOPRIGHT", 0, -200) stub.fire("ADDON_LOADED", "Blizzard_GroupFinder_VanillaStyle") ns.Recruiter.setPlan("hardReserve", "Key to the Kingdom")',
  // Long names, a full raid and a long talk: nothing may overlap.
  stress: main("raid", STRESS),
  "stress-talk": main("recruit", STRESS + ` for i = 1, 14 do ns.Recruiter.heard("Maximiliana Montenegro", i % 3 == 0 and "could you please tell me whether the ring of binding is hard reserved or if everybody may roll for it tonight?" or "mage 80" .. i .. " gs") end ns.RecruitTab.setView("whispers", ns.Names.key("Maximiliana Montenegro"))`),
  plus: main("raid", `ns.Recruiter.setPlan("loot", "msos") ns.Recruiter.setPlan("plusOne", true)
    ns.LootMaster.award(PugsmithDB.session.drops[1].id, "brasa", "MS", 90)
    ns.LootMaster.roll(PugsmithDB.session.drops[3].id)
    for name, roll in pairs({ Brasa = 98, Murallon = 41, Zarpa = 77 }) do ns.LootMaster.rolled(name, roll, 1, 100) end`),
  "stress-give": main("raid", STRESS + ' ns.GiveWindow.open(PugsmithDB.session.drops[2].id)'),
  listed: 'LFGParentFrame = CreateFrame("Frame", nil, UIParent) LFGParentFrame:SetSize(384, 512) LFGParentFrame:SetPoint("CENTER", -200, 0) LFGParentFrame.WhoListingTab = CreateFrame("Frame", nil, LFGParentFrame) LFGParentFrame.WhoListingTab:SetSize(44, 44) LFGParentFrame.WhoListingTab:SetPoint("TOPLEFT", LFGParentFrame, "TOPRIGHT", 0, -200) stub.fire("ADDON_LOADED", "Blizzard_GroupFinder_VanillaStyle") ns.Finder.toggleListing() ns.FinderCard.refresh()',
  toast: "ns.Simulator.start() stub.tick(8)",
};
const WINDOW = { listed: "PugsmithFinderCard", plus: "PugsmithRollWindow", "stress-give": "PugsmithGiveWindow", finder: "PugsmithFinderCard", give: "PugsmithGiveWindow", roll: "PugsmithRollWindow", winner: "PugsmithRollWindow", import: "PugsmithDialog" };

const fonts = {};
const widths = {};
const FONT_FILES = JSON.parse(
  runLua(`local ns = {} ns.Events={subscribe=function() end}
  local t = assert(loadfile("Pugsmith/UI/Theme.lua"))("Pugsmith", ns)
  local out = {}
  for name, file in pairs(t.fonts) do out[#out+1] = string.format("%q:%q", name, file) end
  return "{" .. table.concat(out, ",") .. "}"`),
);
for (const file of Object.values(FONT_FILES).filter((name) => name.includes("Pugsmith"))) {
  const base = file.split("\\").pop();
  const buffer = readFileSync(path.join(ROOT, "Pugsmith/Media/Fonts", base));
  const font = opentype.parse(buffer.buffer.slice(buffer.byteOffset, buffer.byteOffset + buffer.length));
  fonts[file] = { name: base.replace(/\W/g, ""), data: buffer.toString("base64") };
  widths[file] = Array.from({ length: 256 }, (_, code) => font.charToGlyph(String.fromCharCode(code)).advanceWidth / font.unitsPerEm);
}

const DUMP = `
local function js(v)
  local t = type(v)
  if t == "string" then
    return '"' .. v:gsub('[%c"\\\\]', function(c) return string.format("\\\\u%04x", c:byte()) end) .. '"'
  elseif t == "table" then
    if #v > 0 or next(v) == nil then
      local p = {} for i, x in ipairs(v) do p[i] = js(x) end return "[" .. table.concat(p, ",") .. "]"
    end
    local p = {} for k, x in pairs(v) do p[#p+1] = js(tostring(k)) .. ":" .. js(x) end
    return "{" .. table.concat(p, ",") .. "}"
  end
  return tostring(v)
end
local LAYERS = { BACKGROUND = 0, BORDER = 1, ARTWORK = 2, OVERLAY = 3, HIGHLIGHT = 9 }
local out = {}
local function visit(frame, level, alpha, strata, clip)
  if not frame.shown then return end
  alpha = alpha * frame.alpha
  strata = rawget(frame, "strata") or strata
  level = rawget(frame, "level") or level
  if rawget(frame, "clips") then clip = { stub.rect(frame) } end
  local function put(r, extra)
    local l, b, rr, t = stub.rect(r)
    local e = { rect = { l, b, rr, t }, order = { strata, level, LAYERS[r.layer or "OVERLAY"], rawget(r, "sublevel") or 0, r.order }, alpha = alpha * r.alpha, clip = clip }
    for k, v in pairs(extra) do e[k] = v end
    out[#out + 1] = e
  end
  for _, r in ipairs(frame.regions) do
    if r.shown and r.layer ~= "HIGHLIGHT" then
      if r.kind == "Texture" and (rawget(r, "file") or rawget(r, "color")) then
        put(r, { file = tostring(rawget(r, "file") or ""), color = rawget(r, "color"), tint = rawget(r, "tint"), coords = rawget(r, "coords"), rotation = rawget(r, "rotation"), masked = rawget(r, "masked") })
      elseif r.kind == "FontString" and rawget(r, "text") and r.text ~= "" then
        put(r, { text = r.text, font = r.font, size = r.size * r:GetEffectiveScale(), tint = rawget(r, "textColor"), justify = rawget(r, "justify"), wrap = rawget(r, "wrap") ~= false and (rawget(r, "width") or 0) > 0, fixed = (rawget(r, "width") or 0) > 0 or (r.points.LEFT and r.points.RIGHT) ~= nil, spacing = rawget(r, "spacing"), justifyV = rawget(r, "height") ~= nil })
      end
    end
  end
  if frame.kind == "EditBox" and (rawget(frame, "text") or "") ~= "" then
    put(frame, { text = frame.text, font = frame.font, size = frame.size * frame:GetEffectiveScale(), tint = rawget(frame, "textColor"), wrap = rawget(frame, "multiline") or false, fixed = true, justifyV = not rawget(frame, "multiline") })
  end
  for _, child in ipairs(frame.children) do visit(child, level + 1, alpha, strata, clip) end
end
local target = TARGET and _G[TARGET]
visit(target or UIParent, 0, 1, 3)
if not target then for _, f in ipairs(stub.frames) do if f.parent == nil and #f.regions > 0 then visit(f, 0, 1, 3) end end end
local l, b, r, t = 660, 820, 1260, 1000
if target then l, b, r, t = stub.rect(target) end
return js({ box = { l, b, r, t }, items = out })
`;

function dump(name, locale) {
  const luaWidths = Object.entries(widths)
    .map(([file, list]) => `[${JSON.stringify(file)}]={${list.map((w) => w.toFixed(4)).join(",")}}`)
    .join(",");
  const target = name === "toast" ? "nil" : `"${WINDOW[name] ?? "PugsmithMainWindow"}"`;
  return JSON.parse(
    runLua(`
    local real_assert = assert
    require("wowstub") stub = _G.wowstub
    local W = {${luaWidths}}
    stub.measure = function(text, font, size)
      local list, width = W[font] or select(2, next(W)), 0
      -- UTF-8 characters above ASCII count once, as an average letter.
      for char in text:gmatch("[%z\\1-\\127\\194-\\244][\\128-\\191]*") do
        width = width + (#char == 1 and list[char:byte() + 1] or 0.55)
      end
      -- The client rounds every letter's advance up: measured on a screenshot, about 0.7 a letter.
      return width * size + select(2, text:gsub("[%z\\1-\\127\\194-\\244]", "")) * 0.7
    end
    stub.locale = "${locale}"
    math.randomseed(7)
    local ns = require("helpers").loadAddon()
    stub.fire("ADDON_LOADED", "Pugsmith")
    stub.fire("PLAYER_LOGIN")
    do ${SCENES[name]} end
    if ${hovering} then
      -- Every control as if the mouse were on it, to see all the hover states at once.
      local under = {}
      for _, frame in ipairs(stub.frames) do under[#under + 1] = frame end
      for _, frame in ipairs(under) do
        if frame:IsVisible() and frame.scripts.OnEnter then frame.scripts.OnEnter(frame) end
      end
    end
    TARGET = ${target}
    ${DUMP}`),
  );
}

const images = {};
async function image(file) {
  if (images[file] !== undefined) return;
  images[file] = null;
  if (file.startsWith("Interface\\AddOns\\Pugsmith\\Media\\")) {
    const local = path.join(ROOT, file.replace("Interface\\AddOns\\", "").replaceAll("\\", "/") + ".tga");
    if (!existsSync(local)) return console.log(`  missing texture ${file}`);
    const data = readFileSync(local);
    if (data[2] !== 2 || data[16] !== 32) return console.log(`  unexpected TGA ${file}`);
    images[file] = { tga: data.toString("base64") };
    return;
  }
  const icon = file.match(/^Interface\\Icons\\(.+)$/i)?.[1].toLowerCase() ?? (/^\d+$/.test(file) ? "inv_misc_questionmark" : null);
  if (!icon) return console.log(`  not drawn: ${file}`);
  const cached = path.join(CACHE, `${icon}.jpg`);
  if (!existsSync(cached)) {
    const response = await fetch(`https://wow.zamimg.com/images/wow/icons/large/${icon}.jpg`);
    if (!response.ok) return console.log(`  no icon ${icon}`);
    writeFileSync(cached, Buffer.from(await response.arrayBuffer()));
  }
  images[file] = { jpg: readFileSync(cached).toString("base64") };
}

// Runs in the page.
async function paint({ box, items, sources, faces, zoom }) {
  for (const face of faces) {
    const loaded = new FontFace(face.name, Uint8Array.from(atob(face.data), (c) => c.charCodeAt(0)));
    document.fonts.add(await loaded.load());
  }
  const bitmaps = {};
  for (const [file, source] of Object.entries(sources)) {
    if (!source) continue;
    const bytes = Uint8Array.from(atob(source.tga ?? source.jpg), (c) => c.charCodeAt(0));
    if (source.jpg) {
      bitmaps[file] = await createImageBitmap(new Blob([bytes], { type: "image/jpeg" }));
    } else {
      const w = bytes[12] | (bytes[13] << 8);
      const h = bytes[14] | (bytes[15] << 8);
      const topDown = bytes[17] & 0x20;
      const data = new ImageData(w, h);
      for (let y = 0; y < h; y++)
        for (let x = 0; x < w; x++) {
          const from = 18 + bytes[0] + ((topDown ? y : h - 1 - y) * w + x) * 4;
          const to = (y * w + x) * 4;
          data.data.set([bytes[from + 2], bytes[from + 1], bytes[from], bytes[from + 3]], to);
        }
      bitmaps[file] = await createImageBitmap(data, { premultiplyAlpha: "none" });
    }
  }
  const PAD = 24;
  const [left, bottom, right, top] = box;
  const canvas = document.querySelector("canvas");
  canvas.width = (right - left + PAD * 2) * zoom;
  canvas.height = (top - bottom + PAD * 2) * zoom;
  const g = canvas.getContext("2d");
  g.scale(zoom, zoom);
  g.fillStyle = "#26303a";
  g.fillRect(0, 0, canvas.width, canvas.height);
  g.imageSmoothingQuality = "high";
  const X = (x) => x - left + PAD;
  const Y = (y) => top - y + PAD;
  const css = (c, a = 1) => `rgba(${c.slice(0, 3).map((v) => Math.round(v * 255)).join(",")},${(c[3] ?? 1) * a})`;
  items.sort((a, b) => {
    for (let i = 0; i < 5; i++) if (a.order[i] !== b.order[i]) return a.order[i] - b.order[i];
    return 0;
  });
  const scratch = new OffscreenCanvas(1, 1);
  const found = [];
  const light = (c) => {
    const [r, gr, b] = c.map((v) => (v <= 0.03928 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4));
    return 0.2126 * r + 0.7152 * gr + 0.0722 * b;
  };
  // Contrast of a text with what is already painted under it, at its worst.
  const audit = (item, l, t, w, h) => {
    const wide = Math.max(2, Math.min(w, item.ink ?? w));
    const from = item.justify === "RIGHT" ? l + w - wide : l;
    const data = g.getImageData(Math.max(0, X(from) * zoom), Math.max(0, Y(t) * zoom), wide * zoom, Math.max(2, h * zoom)).data;
    let worst = 99;
    const tint = item.tint ?? [1, 1, 1, 1];
    for (let i = 0; i < data.length; i += 4 * 37) {
      const under = [data[i] / 255, data[i + 1] / 255, data[i + 2] / 255];
      const a = (tint[3] ?? 1) * item.alpha;
      const over = under.map((v, k) => v * (1 - a) + tint[k] * a);
      const [hi, lo] = [light(over), light(under)].sort((p, q) => q - p);
      worst = Math.min(worst, (hi + 0.05) / (lo + 0.05));
    }
    found.push({ text: item.text.slice(0, 40), size: item.size, contrast: +worst.toFixed(1), box: [from, t - h, from + wide, t] });
  };
  for (const item of items) {
    const [l, b, r, t] = item.rect;
    const w = r - l;
    const h = t - b;
    g.save();
    if (item.clip) {
      const [cl, cb, cr, ct] = item.clip;
      g.beginPath();
      g.rect(X(cl), Y(ct), cr - cl, ct - cb);
      g.clip();
    }
    g.globalAlpha = item.alpha;
    if (item.text !== undefined) {
      g.font = `${item.size}px ${(faces.find((f) => f.file === item.font) ?? faces[0]).name}`;
      g.letterSpacing = "0.7px";
      item.ink = g.measureText(item.text.replace(/\|c[0-9a-fA-F]{8}|\|r/g, "")).width;
      audit(item, l, t, w, h);
      drawText(item, X(l), Y(t), w, h);
    } else if (item.color) {
      const tint = item.tint ?? [1, 1, 1, 1];
      g.fillStyle = css(item.color.map((v, i) => v * tint[i]));
      g.translate(X(l) + w / 2, Y(t) + h / 2);
      if (item.rotation) g.rotate(-item.rotation);
      g.fillRect(-w / 2, -h / 2, w, h);
    } else if (bitmaps[item.file] && w > 0 && h > 0) {
      const bitmap = bitmaps[item.file];
      const [u1, u2, v1, v2] = item.coords ?? [0, 1, 0, 1];
      const tint = item.tint ?? [1, 1, 1, 1];
      scratch.width = Math.max(1, Math.ceil(w * zoom));
      scratch.height = Math.max(1, Math.ceil(h * zoom));
      const s = scratch.getContext("2d");
      s.imageSmoothingQuality = "high";
      const sx = Math.min(u1, u2) * bitmap.width;
      const sy = Math.min(v1, v2) * bitmap.height;
      s.save();
      s.translate(u1 > u2 ? scratch.width : 0, v1 > v2 ? scratch.height : 0);
      s.scale(u1 > u2 ? -1 : 1, v1 > v2 ? -1 : 1);
      s.drawImage(bitmap, sx, sy, Math.abs(u2 - u1) * bitmap.width, Math.abs(v2 - v1) * bitmap.height, 0, 0, scratch.width, scratch.height);
      s.restore();
      if (tint[0] < 1 || tint[1] < 1 || tint[2] < 1) {
        const mask = await createImageBitmap(scratch);
        s.globalCompositeOperation = "multiply";
        s.fillStyle = css(tint.slice(0, 3));
        s.fillRect(0, 0, scratch.width, scratch.height);
        s.globalCompositeOperation = "destination-in";
        s.drawImage(mask, 0, 0);
        s.globalCompositeOperation = "source-over";
      }
      g.globalAlpha *= tint[3];
      g.translate(X(l) + w / 2, Y(t) + h / 2);
      if (item.rotation) g.rotate(-item.rotation);
      if (item.masked) {
        g.beginPath();
        g.arc(0, 0, w / 2, 0, 7);
        g.clip();
      }
      g.drawImage(scratch, -w / 2, -h / 2, w, h);
    }
    g.restore();
  }
  return found;

  function drawText(item, x, y, w, h) {
    const face = faces.find((f) => f.file === item.font) ?? faces[0];
    // WoW sizes a font by its line, a little smaller than CSS does.
    g.font = `${item.size}px ${face.name}`;
    g.letterSpacing = "0.7px";
    g.textBaseline = "middle";
    const base = item.tint ?? [1, 1, 1, 1];
    // Pieces with their colour.
    const runs = [];
    let color = css(base);
    let text = item.text.replace(/\|H.*?\|h(.*?)\|h/g, "$1");
    const pattern = /\|c([0-9a-fA-F]{8})|\|r|\|\||[^|]+/g;
    for (let m; (m = pattern.exec(text)); ) {
      if (m[1]) color = `#${m[1].slice(2)}`;
      else if (m[0] === "|r") color = css(base);
      else runs.push({ text: m[0] === "||" ? "|" : m[0], color });
    }
    const words = [];
    for (const run of runs)
      for (const part of run.text.split(/(\n| )/)) if (part) words.push({ text: part, color: run.color });
    const lines = [[]];
    let width = 0;
    for (const word of words) {
      if (word.text === "\n") {
        lines.push([]);
        width = 0;
        continue;
      }
      const size = g.measureText(word.text).width;
      if (item.wrap && width + size > w + 0.5 && word.text !== " ") {
        lines.push([]);
        width = 0;
      }
      lines.at(-1).push(word);
      width += size;
    }
    const step = item.size * 1.2 + (item.spacing ?? 0);
    lines.forEach((line, index) => {
      if (!item.wrap && item.fixed) {
        const total = () => line.reduce((sum, p) => sum + g.measureText(p.text).width, 0);
        if (total() > w + 1) {
          line.push({ text: "…", color: line.at(-1).color });
          while (line.length > 1 && total() > w) {
            const last = line.at(-2);
            last.text = last.text.slice(0, -1);
            if (!last.text) line.splice(-2, 1);
          }
        }
      }
      const total = line.reduce((sum, p) => sum + g.measureText(p.text).width, 0);
      let at = item.justify === "RIGHT" ? x + w - total : item.justify === "CENTER" ? x + (w - total) / 2 : x;
      const middle = item.justifyV ? y + h / 2 : y + item.size * 0.6 + index * step;
      for (const part of line) {
        g.fillStyle = part.color;
        g.fillText(part.text, at, middle + item.size * 0.06);
        at += g.measureText(part.text).width;
      }
    });
  }
}

// Texts that are hard to read (WCAG asks for 4.5) and texts on top of each other.
function report(name, texts) {
  for (const one of texts) {
    if (one.contrast < 4.5) console.log(`  ${name}: contrast ${one.contrast} "${one.text}" (${one.size}px)`);
  }
  texts.forEach((a, i) => {
    for (const b of texts.slice(i + 1)) {
      const x = Math.min(a.box[2], b.box[2]) - Math.max(a.box[0], b.box[0]);
      const y = Math.min(a.box[3], b.box[3]) - Math.max(a.box[1], b.box[1]);
      if (x > 2 && y > 4) console.log(`  ${name}: "${a.text}" and "${b.text}" overlap by ${x.toFixed(0)}`);
    }
  });
}

const args = process.argv.slice(2);
const locale = args.includes("--es") ? "esES" : "enUS";
const hovering = args.includes("--hover");
const auditing = args.includes("--audit");
const wanted = args.filter((a) => !a.startsWith("--"));
const browser = await chromium.launch();
const page = await browser.newPage();
await page.setContent("<body style='margin:0'><canvas style='display:block'></canvas>");
for (const name of wanted.length ? wanted : Object.keys(SCENES)) {
  const scene = dump(name, locale);
  for (const item of scene.items) if (item.file) await image(item.file);
  const sources = Object.fromEntries([...new Set(scene.items.map((i) => i.file).filter(Boolean))].map((f) => [f, images[f]]));
  const faces = Object.entries(fonts).map(([file, font]) => ({ file, ...font }));
  const texts = await page.evaluate(paint, { ...scene, sources, faces, zoom: 1.5 });
  const url = await page.evaluate(() => document.querySelector("canvas").toDataURL("image/png"));
  const file = hovering ? `${name}-hover` : name;
  if (auditing) report(file, texts);
  writeFileSync(path.join(OUT, `${file}.png`), Buffer.from(url.split(",")[1], "base64"));
  console.log(path.relative(ROOT, path.join(OUT, `${file}.png`)));
}
await browser.close();
