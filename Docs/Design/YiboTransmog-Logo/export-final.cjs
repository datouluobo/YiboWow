// YiboTransmog 定稿图标导出（2026-12-10 用户确认）
// 设计：C1 配色 S —— 一件胸甲，左半蓝灰旧铁、右半银金史诗板甲，中缝紫光；系列六边形环。
// 两套同构图母版（工作流：小图不由大图直接缩小定稿）：
//   ≤128px 与 312 master：round4/YT-S-P1-1024.png（重绘简化版，大块面、粗描边、无纹理）
//   512/1024 与 Logo：round3/YT-C1-S-1024.png（完整材质版）
// 规则与 YiboRoster-Logo/export-final.cjs 相同：
//   ≤128px 用 P2（先缩到 4 倍、linear(1.12,-10)、再缩、饱和度 ×1.25、锐化、alpha <24→0 >220→255）
//   512/1024 直接 lanczos，清除 ≤8 残留 alpha；所有尺寸最外 1px 全透明
//   TGA：未压缩 32 位、左下原点、TGA 2.0 footer
// 运行：$env:NODE_PATH='D:\Program\Alma\alma-server\lib\node_modules'; node export-final.cjs
const sharp = require('sharp');
const fs = require('fs');
const path = require('path');

const ROOT = path.resolve(__dirname, '../../..');
const SRC_SMALL = path.join(__dirname, 'round4', 'YT-S-P1-1024.png');
const SRC_LARGE = path.join(__dirname, 'round3', 'YT-C1-S-1024.png');
const ADDON = 'YiboTransmog';
const MEDIA = path.join(ROOT, ADDON, 'Media');
const STEM = `${ADDON}Icon`;
const PNG_SIZES = [16, 24, 32, 64, 128, 512, 1024];
const TGA_SIZES = [16, 32, 64, 128, 512, 1024];
const P2_MAX = 128;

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
    const mid = await sharp(SRC_SMALL).ensureAlpha().resize(size * 4, size * 4, { kernel: 'lanczos3' }).linear(1.12, -10).png().toBuffer();
    img = sharp(mid).resize(size, size, { kernel: 'lanczos3' }).modulate({ saturation: 1.25 }).sharpen({ sigma: size <= 32 ? 0.9 : 0.5, m1: 1.2, m2: 2.5 });
  } else {
    // 312 master 属于小图体系（Export-YiboIcons 的 master 概念），取 SRC_SMALL；512/1024 取完整材质版
    img = sharp(size === 312 ? SRC_SMALL : SRC_LARGE).ensureAlpha().resize(size, size, { kernel: 'lanczos3' });
  }
  const { data } = await img.ensureAlpha().raw().toBuffer({ resolveWithObject: true });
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
  const report = { sources: { small: path.relative(ROOT, SRC_SMALL).replace(/\\/g, '/'), large: path.relative(ROOT, SRC_LARGE).replace(/\\/g, '/') }, files: [] };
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
  for (const name of [...PNG_SIZES.map((s) => `${STEM}-${s}.png`), `${STEM}-master.png`, `${STEM}.png`, `${ADDON}Logo.png`]) {
    const { data, info } = await sharp(path.join(MEDIA, name)).raw().toBuffer({ resolveWithObject: true });
    const size = info.width;
    let edge = 0, min = 255, max = 0;
    for (let i = 3; i < data.length; i += 4) { min = Math.min(min, data[i]); max = Math.max(max, data[i]); }
    for (let k = 0; k < size; k++) for (const [x, y] of [[k, 0], [k, size - 1], [0, k], [size - 1, k]]) edge = Math.max(edge, data[(y * size + x) * 4 + 3]);
    checks.push({ file: name, w: info.width, h: info.height, channels: info.channels, edgeAlphaMax: edge, alpha: [min, max] });
  }
  for (const name of [...TGA_SIZES.map((s) => `${STEM}-${s}.tga`), `${STEM}.tga`, `${ADDON}Logo.tga`]) {
    const b = fs.readFileSync(path.join(MEDIA, name));
    const size = b.readUInt16LE(12);
    let edge = 0;
    for (let k = 0; k < size; k++) for (const [x, y] of [[k, 0], [k, size - 1], [0, k], [size - 1, k]]) edge = Math.max(edge, b[18 + (y * size + x) * 4 + 3]);
    checks.push({ tga: name, size, bytes: b.length, ok: b[2] === 2 && b[16] === 32 && b[17] === 0x08 && b.length === 18 + size * size * 4 + 26 && b.readUInt16LE(14) === size && b.toString('ascii', b.length - 18, b.length - 1) === 'TRUEVISION-XFILE.', edgeAlphaMax: edge });
  }
  report.checks = checks;
  fs.writeFileSync(path.join(__dirname, 'final-checks.json'), JSON.stringify(report, null, 2));

  // 实际尺寸预览（16/24/32/64/128，深底 / 暖褐 / 浅灰），对照 Roster、Legendary；仅供记录，不进入资源
  const rows = [['YiboTransmog', path.join(MEDIA, STEM)], ['YiboRoster', path.join(ROOT, 'YiboRoster/Media/YiboRosterIcon')], ['YiboLegendary', path.join(ROOT, 'YiboLegendary/Media/YiboLegendaryIcon')]];
  let body = '';
  for (let r = 0; r < rows.length; r++) {
    const y = 60 + r * 150;
    body += `<text x="20" y="${y + 74}" fill="#e6eef0" font-size="18" font-family="Microsoft YaHei, sans-serif">${rows[r][0]}</text>`;
    let x = 170;
    for (const bg of ['#1a2226', '#5a4632', '#8a8f93']) {
      body += `<rect x="${x - 10}" y="${y}" width="330" height="138" rx="8" fill="${bg}"/>`;
      let cx = x;
      for (const n of [16, 24, 32, 64, 128].filter((n) => n < 128 || bg === '#1a2226')) {
        const f = `${rows[r][1]}-${n}.png`;
        if (!fs.existsSync(f)) continue;
        if (n === 128) continue; // 128 单独放在右侧大图区
        body += `<image href="data:image/png;base64,${fs.readFileSync(f).toString('base64')}" x="${cx}" y="${y + (138 - n) / 2}" width="${n}" height="${n}"/>`;
        cx += n + 14;
      }
      x += 344;
    }
    const f128 = `${rows[r][1]}-128.png`;
    if (fs.existsSync(f128)) body += `<image href="data:image/png;base64,${fs.readFileSync(f128).toString('base64')}" x="${x + 10}" y="${y + 5}" width="128" height="128"/>`;
  }
  await sharp(Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="1360" height="${60 + rows.length * 150 + 10}"><rect width="100%" height="100%" fill="#0f1417"/>
  <text x="20" y="38" fill="#fff" font-size="22" font-family="Microsoft YaHei, sans-serif">YiboTransmog 定稿 C1-S · 实际尺寸 16/24/32/64 + 128（Media 导出结果）</text>${body}</svg>`)).png().toFile(path.join(__dirname, 'final-preview.png'));
  console.log(JSON.stringify(checks.map((c) => [c.file || c.tga, c.edgeAlphaMax, c.alpha || c.ok])));
})();
