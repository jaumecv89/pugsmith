// Draws the addon's own icons: the logo and the white line icons the UI tints.
//   npm run icons
import { writeFileSync } from "node:fs";
import sharp from "sharp";
import { encodeTga } from "./tga.mjs";

const MEDIA = new URL("../Pugilist/Media/", import.meta.url);

// A raised fist, for a pugilist, on the dark tile the windows are made of.
const LOGO = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">
  <rect x="2" y="2" width="60" height="60" rx="16" fill="#0b0d10" stroke="#eef1f5" stroke-width="2.5"/>
  <g fill="#ff8a7d">
    <rect x="16" y="15" width="8.6" height="18" rx="4.3"/>
    <rect x="25.4" y="12.5" width="8.6" height="20" rx="4.3"/>
    <rect x="34.8" y="13.5" width="8.6" height="19" rx="4.3"/>
    <rect x="44.2" y="17" width="7.4" height="16" rx="3.7"/>
  </g>
  <path d="M16 31h35.6v5.5c0 5-2.600 8.200-6 10.500V53H22.500v-6c-4-2.800-6.500-6.500-6.500-11.500z" fill="#ffc9c1"/>
  <path d="M14.500 28.500c0-2.300 1.800-4 4.200-4h13.600c2.700 0 4.700 1.900 4.700 4.400s-2 4.400-4.700 4.400H24" fill="#ffc9c1" stroke="#0b0d10" stroke-width="2"/>
</svg>`;

const line = (body) => `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none"
  stroke="#fff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">${body}</svg>`;

const ICONS = {
  TANK: line('<path d="M12 3l7.500 2.600v5.600c0 4.700-3.200 8.100-7.500 9.800-4.300-1.700-7.500-5.100-7.500-9.800V5.600z" fill="#fff" fill-opacity=".25"/>'),
  HEALER: line('<path d="M9.200 4h5.600v5.200H20v5.600h-5.200V20H9.200v-5.200H4V9.200h5.200z" fill="#fff" fill-opacity=".25"/>'),
  DAMAGER: line('<path d="M19.500 4.500l-10 10M19.500 4.500h-4.300l-8 8 4.300 4.300 8-8zM5.200 13.200l5.600 5.600M7.600 16.400L4 20" fill="#fff" fill-opacity=".25"/>'),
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
await sharp(Buffer.from(LOGO), { density: 600 }).resize(256, 256).png().toFile("docs/logo.png");
