// Builds the rounded-corner textures in Pugilist/Media/Textures (uncompressed 32-bit TGA,
// white with antialiased alpha). WoW draws only rectangles: panels, buttons and bars are made of
// nine slices of these. Run: node scripts/make-textures.mjs
import { writeFileSync } from "node:fs";

const OUT = new URL("../Pugilist/Media/Textures/", import.meta.url);
const SAMPLES = 4;

// Signed distance from a point to a rounded rectangle of size w×h with radius r (negative inside).
function roundRectDistance(x, y, w, h, r) {
  const qx = Math.abs(x - w / 2) - (w / 2 - r);
  const qy = Math.abs(y - h / 2) - (h / 2 - r);
  const outside = Math.hypot(Math.max(qx, 0), Math.max(qy, 0));
  return outside + Math.min(Math.max(qx, qy), 0) - r;
}

function coverage(size, test) {
  const alpha = new Uint8Array(size * size);
  for (let py = 0; py < size; py++) {
    for (let px = 0; px < size; px++) {
      let hits = 0;
      for (let sy = 0; sy < SAMPLES; sy++) {
        for (let sx = 0; sx < SAMPLES; sx++) {
          const x = px + (sx + 0.5) / SAMPLES;
          const y = py + (sy + 0.5) / SAMPLES;
          if (test(x, y)) hits++;
        }
      }
      alpha[py * size + px] = Math.round((hits / (SAMPLES * SAMPLES)) * 255);
    }
  }
  return alpha;
}

function tga(size, alpha) {
  const header = Buffer.alloc(18);
  header[2] = 2; // uncompressed true colour
  header.writeUInt16LE(size, 12);
  header.writeUInt16LE(size, 14);
  header[16] = 32;
  header[17] = 0x28; // 8 alpha bits, top-left origin
  const pixels = Buffer.alloc(size * size * 4);
  for (let i = 0; i < size * size; i++) {
    pixels[i * 4] = 255;
    pixels[i * 4 + 1] = 255;
    pixels[i * 4 + 2] = 255;
    pixels[i * 4 + 3] = alpha[i];
  }
  return Buffer.concat([header, pixels]);
}

// size: texture side (power of two); radius: corner radius in texture pixels.
for (const [size, radius] of [
  [32, 12],
  [16, 6],
]) {
  const fill = coverage(size, (x, y) => roundRectDistance(x, y, size, size, radius) <= 0);
  const edge = coverage(size, (x, y) => {
    const d = roundRectDistance(x, y, size, size, radius);
    return d <= 0 && d > -1;
  });
  writeFileSync(new URL(`Round${radius}.tga`, OUT), tga(size, fill));
  writeFileSync(new URL(`RoundEdge${radius}.tga`, OUT), tga(size, edge));
}
// A mask for item icons: a rounded square drawn at 44 px with ~7 px corners. A mask texture is
// stretched over the whole icon, so it is one shape, not nine slices.
{
  const size = 64;
  const radius = 10;
  const mask = coverage(size, (x, y) => roundRectDistance(x, y, size, size, radius) <= 0);
  writeFileSync(new URL("IconMask.tga", OUT), tga(size, mask));
}
console.log("textures written");
