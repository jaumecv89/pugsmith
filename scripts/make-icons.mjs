// Draws the addon's own icons: the logo and the white line icons the UI tints.
//   npm run icons
import { readFileSync, writeFileSync } from "node:fs";
import sharp from "sharp";
import { encodeTga } from "./tga.mjs";

const MEDIA = new URL("../Pugsmith/Media/", import.meta.url);

// A smith's hammer made of the five places of a group, one still to fill.
const LOGO = readFileSync(new URL("../docs/logo.svg", import.meta.url), "utf8");

const line = (body) => `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none"
  stroke="#fff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">${body}</svg>`;

const SWORD = line('<path d="M19.500 4.500l-10 10M19.500 4.500h-4.300l-8 8 4.300 4.300 8-8zM5.200 13.200l5.600 5.600M7.600 16.400L4 20" fill="#fff" fill-opacity=".25"/>');

const ICONS = {
  TANK: line('<path d="M12 3l7.500 2.600v5.600c0 4.700-3.200 8.100-7.500 9.800-4.300-1.700-7.500-5.100-7.500-9.800V5.600z" fill="#fff" fill-opacity=".25"/>'),
  HEALER: line('<path d="M9.200 4h5.600v5.200H20v5.600h-5.200V20H9.200v-5.200H4V9.200h5.200z" fill="#fff" fill-opacity=".25"/>'),
  DAMAGER: SWORD,
  MELEE: SWORD,
  RANGED: line('<path d="M7 3.500c8 .5 13 5.500 13.500 13.500z" fill="#fff" fill-opacity=".25"/><path d="M3.500 20.500L19 5M14.500 4.500h5v5M3.500 16.500v4h4"/>'),
  Chat: line('<path d="M4 6.500a2 2 0 012-2h12a2 2 0 012 2v8a2 2 0 01-2 2h-7l-4.500 3.500V16.500H6a2 2 0 01-2-2z" fill="#fff" fill-opacity=".25"/><path d="M8.500 9h7M8.500 12.200h4.500"/>'),
  Loot: line('<path d="M4 11V9a4 4 0 014-4h8a4 4 0 014 4v2M4 11h16v8H4zM10 11v3h4v-3" fill="#fff" fill-opacity=".25"/>'),
  Search: line('<circle cx="10.500" cy="10.500" r="6"/><path d="M15 15l5 5"/>'),
  Post: line('<path d="M4 10v4h3l8 4.500v-13L7 10zM18.500 9.500a4 4 0 010 5"/>'),
};

async function save(svg, size, file) {
  const { data } = await sharp(Buffer.from(svg), { density: 600 })
    .resize(size, size)
    .ensureAlpha()
    .raw()
    .toBuffer({ resolveWithObject: true });
  writeFileSync(new URL(file, MEDIA), encodeTga(size, size, data));
}

await save(LOGO, 64, "Logo.tga");
for (const [name, svg] of Object.entries(ICONS)) await save(svg, 64, `Icons/${name}.tga`);
await sharp(Buffer.from(LOGO), { density: 600 }).resize(512, 512).png().toFile("docs/logo.png");
