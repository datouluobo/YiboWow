// YiboLegacy 定稿图标导出：C2（银色护手 + 手 交接火炬），小尺寸用 round4 的 P2 处理
// 输入：round4/YL-C2-1024.png（已抠底、居中的 1024 母版）
// 输出：YiboLegacy/Media/ 下稳定文件名的 PNG/TGA，规则同 YiboNPCInteract-Logo/export-final.cjs
const sharp = require('sharp');
const fs = require('fs');
const path = require('path');

const ROOT = path.resolve(__dirname, '../../..');
const SRC = path.join(__dirname, 'round4', 'YL-C2-1024.png');
const ADDON = 'YiboLegacy';
const MEDIA = path.join(ROOT, ADDON, 'Media');
const STEM = `${ADDON}Icon`;
const PNG_SIZES = [16, 24, 32, 64, 128, 512, 1024];
const TGA_SIZES = [16, 32, 64, 128, 512, 1024];
const P2_MAX = 128; // ≤128 用 P2（两段缩小 + 对比度 + 锐化），更大尺寸直接 lanczos

function tga(rgba, size) {
  const head = Buffer.alloc(18);
  head[2] = 2;
  head.writeUInt16LE(size, 12);
  head.writeUInt16LE(size, 14);
  head[16] = 32;
  head[17] = 0x08;
  const body = Buffer.alloc(size * size * 4);
  for (let y = 0; y < size; y++) {
    const srcRow = (size - 1 - y) * size * 4;
    const dstRow = y * size * 4;
    for (let x = 0; x < size; x++) {
      const s = srcRow + x * 4, d = dstRow + x * 4;
      body[d] = rgba[s + 2]; body[d + 1] = rgba[s + 1]; body[d + 2] = rgba[s]; body[d + 3] = rgba[s + 3];
    }
  }
  const foot = Buffer.concat([Buffer.alloc(8), Buffer.from('TRUEVISION-XFILE.\0', 'ascii')]);
  return Buffer.concat([head, body, foot]);
}

async function render(size) {
  let img;
  if (size <= P2_MAX) {
    const mid = await sharp(SRC).ensureAlpha().resize(size * 4, size * 4, { kernel: 'lanczos3' }).linear(1.12, -10).png().toBuffer();
    img = sharp(mid).resize(size, size, { kernel: 'lanczos3' }).modulate({ saturation: 1.25 }).sharpen({ sigma: size <= 32 ? 0.9 : 0.5, m1: 1.2, m2: 2.5 });
  } else {
    img = sharp(SRC).ensureAlpha().resize(size, size, { kernel: 'lanczos3' });
  }
  const { data } = await img.ensureAlpha().raw().toBuffer({ resolveWithObject: true });
  // 小尺寸压实 alpha（同 round4 P2）；大尺寸按系列规则只清 ≤8 残留
  for (let i = 3; i < data.length; i += 4) {
    if (size <= P2_MAX) data[i] = data[i] < 24 ? 0 : data[i] > 220 ? 255 : data[i];
    else if (data[i] <= 8) data[i] = 0;
  }
  for (let k = 0; k < size; k++) for (const [x, y] of [[k, 0], [k, size - 1], [0, k], [size - 1, k]]) data[(y * size + x) * 4 + 3] = 0;
  return data;
}

const png = (rgba, size) => sharp(rgba, { raw: { width: size, height: size, channels: 4 } }).png().toBuffer();

(async () => {
  fs.mkdirSync(MEDIA, { recursive: true });
  const report = { source: path.relative(ROOT, SRC).replace(/\\/g, '/'), files: [] };
  const out = async (name, buf) => { fs.writeFileSync(path.join(MEDIA, name), buf); report.files.push(name); };
  for (const size of PNG_SIZES) {
    const rgba = await render(size);
    await out(`${STEM}-${size}.png`, await png(rgba, size));
    if (TGA_SIZES.includes(size)) await out(`${STEM}-${size}.tga`, tga(rgba, size));
  }
  await out(`${STEM}-master.png`, await png(await render(312), 312));
  fs.copyFileSync(path.join(MEDIA, `${STEM}-128.png`), path.join(MEDIA, `${STEM}.png`)); report.files.push(`${STEM}.png`);
  fs.copyFileSync(path.join(MEDIA, `${STEM}-64.tga`), path.join(MEDIA, `${STEM}.tga`)); report.files.push(`${STEM}.tga`);
  fs.copyFileSync(path.join(MEDIA, `${STEM}-1024.png`), path.join(MEDIA, `${ADDON}Logo.png`)); report.files.push(`${ADDON}Logo.png`);
  fs.copyFileSync(path.join(MEDIA, `${STEM}-512.tga`), path.join(MEDIA, `${ADDON}Logo.tga`)); report.files.push(`${ADDON}Logo.tga`);

  const checks = [];
  for (const size of PNG_SIZES) {
    const { data, info } = await sharp(path.join(MEDIA, `${STEM}-${size}.png`)).raw().toBuffer({ resolveWithObject: true });
    let edge = 0, min = 255, max = 0;
    for (let i = 3; i < data.length; i += 4) { min = Math.min(min, data[i]); max = Math.max(max, data[i]); }
    for (let k = 0; k < size; k++) for (const [x, y] of [[k, 0], [k, size - 1], [0, k], [size - 1, k]]) edge = Math.max(edge, data[(y * size + x) * 4 + 3]);
    checks.push({ size, w: info.width, h: info.height, channels: info.channels, edgeAlphaMax: edge, alpha: [min, max] });
  }
  for (const size of TGA_SIZES) {
    const b = fs.readFileSync(path.join(MEDIA, `${STEM}-${size}.tga`));
    checks.push({ tga: size, bytes: b.length, ok: b.length === 18 + size * size * 4 + 26 && b.readUInt16LE(12) === size && b.readUInt16LE(14) === size });
  }
  report.checks = checks;
  fs.writeFileSync(path.join(__dirname, 'final-checks.json'), JSON.stringify(report, null, 2));
  console.log(JSON.stringify(checks));
})();
