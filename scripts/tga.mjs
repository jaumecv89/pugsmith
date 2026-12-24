// Reading and writing the uncompressed 32-bit TGA files the game loads.
import { readFileSync } from "node:fs";

export function encodeTga(width, height, rgba) {
  const header = Buffer.alloc(18);
  header[2] = 2;
  header.writeUInt16LE(width, 12);
  header.writeUInt16LE(height, 14);
  header[16] = 32;
  header[17] = 0x28; // 8 alpha bits, top-left origin
  const pixels = Buffer.alloc(width * height * 4);
  for (let i = 0; i < pixels.length; i += 4) {
    pixels[i] = rgba[i + 2];
    pixels[i + 1] = rgba[i + 1];
    pixels[i + 2] = rgba[i];
    pixels[i + 3] = rgba[i + 3];
  }
  return Buffer.concat([header, pixels]);
}

export function readTga(file) {
  const data = readFileSync(file);
  const width = data.readUInt16LE(12);
  const height = data.readUInt16LE(14);
  const rgba = Buffer.alloc(width * height * 4);
  for (let i = 0; i < rgba.length; i += 4) {
    rgba[i] = data[18 + i + 2];
    rgba[i + 1] = data[18 + i + 1];
    rgba[i + 2] = data[18 + i];
    rgba[i + 3] = data[18 + i + 3];
  }
  return { width, height, rgba };
}
