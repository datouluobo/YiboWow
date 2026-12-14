// 第三轮：C2 小尺寸优化。每个候选出「直接缩小」和「小图优化」两套，并出 8 倍像素放大图
const fs = require('fs');
const path = require('path');
const { key, fit, sharp } = require('./lib.cjs');
const D = __dirname;
const ROOT = path.resolve(D, '../../../..');
const SRC = { C2: path.join(D, '../round2/raw-C2.png') };
for (const k of ['C2a', 'C2b', 'C2c']) if (fs.existsSync(path.join(D, `raw-${k}.png`))) SRC[k] = path.join(D, `raw-${k}.png`);
const KEYS = Object.keys(SRC);
const SIZES = [16, 24, 32, 64, 128];

// 小图优化：先到 4 倍尺寸，再 lanczos 缩到目标尺寸；轻度提饱和、锐化，最后把 alpha 压实（去掉半透明毛边）
async function small(master, n) {
  const mid = await sharp(master).resize(n * 4, n * 4, { kernel: 'lanczos3' }).png().toBuffer();
  const sigma = n <= 32 ? 0.6 : 0.4;
  let buf = await sharp(mid).resize(n, n, { kernel: 'lanczos3' }).modulate({ saturation: 1.18 }).sharpen({ sigma }).png().toBuffer();
  const { data, info } = await sharp(buf).raw().toBuffer({ resolveWithObject: true });
  for (let i = 3; i < data.length; i += 4) data[i] = data[i] < 24 ? 0 : data[i] > 220 ? 255 : data[i];
  // 四边强制全透明
  const W = info.width;
  for (let x = 0; x < W; x++) for (const y of [0, W - 1]) { data[(y * W + x) * 4 + 3] = 0; data[(x * W + y) * 4 + 3] = 0; }
  return sharp(data, { raw: { width: W, height: W, channels: 4 } }).png().toBuffer();
}

(async () => {
  const masters = {};
  for (const k of KEYS) {
    const m = await fit(await key(SRC[k]), 1024);
    fs.writeFileSync(path.join(D, `YL-${k}-1024.png`), m);
    masters[k] = m;
    for (const n of SIZES) {
      fs.writeFileSync(path.join(D, `YL-${k}-${n}.png`), await sharp(m).resize(n, n, { kernel: 'lanczos3' }).png().toBuffer());
      fs.writeFileSync(path.join(D, `YL-${k}-${n}-opt.png`), await small(m, n));
    }
  }

  // 对比表：每个候选两行（直接缩小 / 小图优化），深底 + 浅底
  const rows = [];
  for (const k of KEYS) { rows.push([`${k} 直接缩小`, k, false]); rows.push([`${k} 小图优化`, k, true]); }
  const refs = [['YiboCore', 'YiboCore/Media/YiboCoreIcon-master.png'], ['YiboMail', 'YiboMail/Media/YiboMailIcon-master.png'], ['YiboTaskHub', 'YiboTaskHub/Media/YiboTaskHubIcon-master.png'], ['YiboNPCInteract', 'YiboNPCInteract/Media/YiboNPCInteractIcon-master.png']];
  const cols = [16, 24, 32, 64, 128];
  const rowH = 150;
  let body = '';
  const all = [...rows, ...refs.map(([n, p]) => [n, path.join(ROOT, p), null])];
  for (let r = 0; r < all.length; r++) {
    const y = 70 + r * rowH;
    const [label, k, opt] = all[r];
    body += `<text x="20" y="${y + 74}" fill="#e6eef0" font-size="19" font-family="Microsoft YaHei, sans-serif">${label}</text>`;
    let x = 230;
    for (const bg of ['#1a2226', '#8a8f93']) {
      body += `<rect x="${x - 12}" y="${y}" width="440" height="${rowH - 14}" rx="8" fill="${bg}"/>`;
      let cx = x;
      for (const n of cols) {
        const buf = opt === null ? await sharp(k).resize(n, n, { kernel: 'lanczos3' }).png().toBuffer() : opt ? await small(masters[k], n) : await sharp(masters[k]).resize(n, n, { kernel: 'lanczos3' }).png().toBuffer();
        body += `<image href="data:image/png;base64,${buf.toString('base64')}" x="${cx}" y="${y + (rowH - 14 - n) / 2}" width="${n}" height="${n}"/>`;
        cx += n + 22;
      }
      x += 460;
    }
  }
  const H = 70 + all.length * rowH + 20;
  await sharp(Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="1160" height="${H}"><rect width="100%" height="100%" fill="#0f1417"/>
  <text x="20" y="42" fill="#fff" font-size="26" font-family="Microsoft YaHei, sans-serif">YiboLegacy C2 小尺寸优化 · 16 / 24 / 32 / 64 / 128 px</text>${body}</svg>`)).png().toFile(path.join(D, 'compare.png'));

  // 8 倍像素放大：24 与 32 的优化版，深底
  const tiles = [];
  let x = 20;
  for (const k of KEYS) {
    for (const n of [24, 32]) {
      const b = await small(masters[k], n);
      const flat = await sharp({ create: { width: n, height: n, channels: 4, background: '#1a2226' } }).composite([{ input: b }]).png().toBuffer();
      tiles.push({ input: await sharp(flat).resize(n * 8, n * 8, { kernel: 'nearest' }).png().toBuffer(), left: x, top: 60 + (256 - n * 8) / 2 });
      x += n * 8 + 16;
    }
    x += 24;
  }
  const PW = x;
  let labels = '';
  let lx = 20;
  for (const k of KEYS) { labels += `<text x="${lx}" y="40" fill="#fff" font-size="22" font-family="Microsoft YaHei, sans-serif">${k}（24 / 32，8 倍）</text>`; lx += 24 * 8 + 16 + 32 * 8 + 16 + 24; }
  await sharp(Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="${PW}" height="340"><rect width="100%" height="100%" fill="#0f1417"/>${labels}</svg>`)).composite(tiles).png().toFile(path.join(D, 'pixels.png'));

  // 大图
  const big = await Promise.all(KEYS.map((k) => sharp(masters[k]).resize(380, 380).png().toBuffer()));
  const BW = KEYS.length * 400 + 20;
  const comp = [];
  big.forEach((b, i) => { comp.push({ input: b, left: 20 + i * 400, top: 20 }); comp.push({ input: b, left: 20 + i * 400, top: 420 }); });
  await sharp(Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="${BW}" height="820"><rect width="${BW}" height="410" fill="#161c1f"/><rect y="410" width="${BW}" height="410" fill="#d9dcde"/></svg>`)).composite(comp).png().toFile(path.join(D, 'showcase.png'));
  console.log('ok', KEYS.join(','));
})();
