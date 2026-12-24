// Builds Media/Art from the raids' artwork: a wide banner faded into the glass for each window, and
// a small card for the raid picker. WoW reads TGA with power-of-two sides, so each crop is
// squeezed into one and drawn back at its real shape.
//   node scripts/make-art.mjs <folder with the source images>
import { writeFileSync } from "node:fs";
import path from "node:path";
import sharp from "sharp";
import { encodeTga } from "./tga.mjs";

const source = process.argv[2];
if (!source) throw new Error("Usage: node scripts/make-art.mjs <folder with the source images>");
const OUT = new URL("../Pugilist/Media/Art/", import.meta.url);

// raid, file, vertical focus (0 top … 1 bottom)
const RAIDS = [
  ["Hyjal", "hyjal-summit-forever.webp", 0.32],
  ["Barrow", "barrow-deeps-forever.webp", 0.5],
  ["Onyxia", "onyxia-s-lair-classic.webp", 0.36],
];
// kind: drawn size on screen, texture size, corner radius, how it is treated
const KINDS = {
  Main: { draw: [1120, 260], texture: [1024, 256], radius: 12, fade: 1.15, dark: 0.62, alpha: 0.95 },
  Roll: { draw: [440, 150], texture: [512, 256], radius: 12, fade: 1.25, dark: 0.55, alpha: 0.9 },
  Card: { draw: [104, 64], texture: [256, 128], radius: 6, fade: 0, dark: 0.85, alpha: 1 },
};

for (const [raid, file, focus] of RAIDS) {
  const image = path.join(source, file);
  const { width, height } = await sharp(image).metadata();
  for (const [kind, spec] of Object.entries(KINDS)) {
    const [drawW, drawH] = spec.draw;
    const [texW, texH] = spec.texture;
    let cropW = width;
    let cropH = Math.round((width * drawH) / drawW);
    if (cropH > height) {
      cropH = height;
      cropW = Math.round((height * drawW) / drawH);
    }
    const top = Math.max(0, Math.min(height - cropH, Math.round(height * focus - cropH / 2)));
    const { data } = await sharp(image)
      .extract({ left: Math.round((width - cropW) / 2), top, width: cropW, height: cropH })
      .resize(texW, texH, { fit: "fill" })
      .modulate({ saturation: 0.85 })
      .ensureAlpha()
      .raw()
      .toBuffer({ resolveWithObject: true });
    for (let y = 0; y < texH; y++) {
      const t = y / (texH - 1);
      const fade = spec.fade ? Math.pow(1 - t, spec.fade) : 1;
      for (let x = 0; x < texW; x++) {
        const i = (y * texW + x) * 4;
        const px = ((x + 0.5) * drawW) / texW;
        const py = ((y + 0.5) * drawH) / texH;
        // Rounded corners: the top two of a banner, all four of a card.
        const cx = Math.max(spec.radius, Math.min(drawW - spec.radius, px));
        const cy = Math.max(spec.radius, spec.fade ? py : Math.min(drawH - spec.radius, py));
        const distance = Math.hypot(px - cx, py - cy);
        const corner = Math.max(0, Math.min(1, spec.radius - distance + 0.5));
        // A card is darker at the bottom, where its name goes; a banner on the left, for the title.
        const shade = spec.fade ? 0.45 + 0.55 * Math.min(1, x / texW / 0.6) : 1 - 0.75 * t * t;
        for (let k = 0; k < 3; k++) data[i + k] = Math.round(data[i + k] * spec.dark * shade);
        data[i + 3] = Math.round(255 * spec.alpha * fade * corner);
      }
    }
    writeFileSync(new URL(`${raid}${kind}.tga`, OUT), encodeTga(texW, texH, data));
  }
}
