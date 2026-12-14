// 第四轮：回到 C2 原图，主图不改，只比较小尺寸导出处理方式
const fs = require('fs');
const path = require('path');
const { key, fit, sharp } = require('../round3/lib.cjs');
const D = __dirname;
const ROOT = path.resolve(D, '../../../..');
const SRC = path.join(D, '../round2/raw-C2.png');

function clearEdges(data, W, lo = 24, hi = 220) {
  for (let i = 3; i < data.length; i += 4) data[i] = data[i] < lo ? 0 : data[i] > hi ? 255 : data[i];
  for (let x = 0; x < W; x++) for (const y of [0, W - 1]) { data[(y * W + x) * 4 + 3] = 0; data[(x * W + y) * 4 + 3] = 0; }
}
async function finish(buf) {
  const { data, info } = await sharp(buf).raw().toBuffer({ resolveWithObject: true });
  clearEdges(data, info.width);
  return sharp(data, { raw: { width: info.width, height: info.height, channels: 4 } }).png().toBuffer();
}

const MODES = {
  // P0 直接缩小（对照）
  P0: async (m, n) => sharp(m).resize(n, n, { kernel: 'lanczos3' }).png().toBuffer(),
  // P1 两段缩小 + 轻锐化 + 清边（上一轮的"小图优化"）
  P1: async (m, n) => {
    const mid = await sharp(m).resize(n * 4, n * 4, { kernel: 'lanczos3' }).png().toBuffer();
    return finish(await sharp(mid).resize(n, n, { kernel: 'lanczos3' }).modulate({ saturation: 1.18 }).sharpen({ sigma: n <= 32 ? 0.6 : 0.4 }).png().toBuffer());
  },
  // P2 在 P1 基础上加对比度、加强锐化，让银手套和肤色拉开
  P2: async (m, n) => {
    const mid = await sharp(m).resize(n * 4, n * 4, { kernel: 'lanczos3' }).linear(1.12, -10).png().toBuffer();
    return finish(await sharp(mid).resize(n, n, { kernel: 'lanczos3' }).modulate({ saturation: 1.25 }).sharpen({ sigma: n <= 32 ? 0.9 : 0.5, m1: 1.2, m2: 2.5 }).png().toBuffer());
  },
  // P3 在 P2 基础上用 mitchell 缩小（边缘更硬），alpha 阈值更狠，主体轮廓更实
  P3: async (m, n) => {
    const mid = await sharp(m).resize(n * 4, n * 4, { kernel: 'lanczos3' }).linear(1.12, -10).png().toBuffer();
    const b = await sharp(mid).resize(n, n, { kernel: 'mitchell' }).modulate({ saturation: 1.25 }).sharpen({ sigma: n <= 32 ? 0.9 : 0.5, m1: 1.2, m2: 2.5 }).png().toBuffer();
    const { data, info } = await sharp(b).raw().toBuffer({ resolveWithObject: true });
    clearEdges(data, info.width, 48, 180);
    return sharp(data, { raw: { width: info.width, height: info.height, channels: 4 } }).png().toBuffer();
  },
};
const LABEL = { P0: '直接缩小', P1: '两段缩小+轻锐化', P2: '+对比度/强锐化', P3: '+硬边/实轮廓' };

(async () => {
  const m = await fit(await key(SRC), 1024);
  fs.writeFileSync(path.join(D, 'YL-C2-1024.png'), m);
  for (const k of Object.keys(MODES)) for (const n of [16, 24, 32, 64, 128]) fs.writeFileSync(path.join(D, `YL-C2-${k}-${n}.png`), await MODES[k](m, n));

  // 实际大小对比
  const cols = [16, 24, 32, 64];
  const rowH = 110;
  let body = '';
  const keys = Object.keys(MODES);
  const refs = [['YiboMail', 'YiboMail/Media/YiboMailIcon-master.png'], ['YiboNPCInteract', 'YiboNPCInteract/Media/YiboNPCInteractIcon-master.png']];
  const rows = [...keys.map((k) => [`${k} ${LABEL[k]}`, k]), ...refs.map(([a, p]) => [a, path.join(ROOT, p)])];
  for (let r = 0; r < rows.length; r++) {
    const y = 70 + r * rowH;
    body += `<text x="20" y="${y + 56}" fill="#e6eef0" font-size="18" font-family="Microsoft YaHei, sans-serif">${rows[r][0]}</text>`;
    let x = 260;
    for (const bg of ['#1a2226', '#5a4632', '#8a8f93']) {
      body += `<rect x="${x - 10}" y="${y}" width="250" height="${rowH - 12}" rx="8" fill="${bg}"/>`;
      let cx = x;
      for (const n of cols) {
        const k = rows[r][1];
        const buf = MODES[k] ? await MODES[k](m, n) : await sharp(k).resize(n, n, { kernel: 'lanczos3' }).png().toBuffer();
        body += `<image href="data:image/png;base64,${buf.toString('base64')}" x="${cx}" y="${y + (rowH - 12 - n) / 2}" width="${n}" height="${n}"/>`;
        cx += n + 18;
      }
      x += 268;
    }
  }
  await sharp(Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="1080" height="${70 + rows.length * rowH + 20}"><rect width="100%" height="100%" fill="#0f1417"/>
  <text x="20" y="42" fill="#fff" font-size="24" font-family="Microsoft YaHei, sans-serif">C2 原图 · 小尺寸导出方式对比（16/24/32/64 px，深底/暖褐/浅灰）</text>${body}</svg>`)).png().toFile(path.join(D, 'compare.png'));

  // 8 倍像素图
  const tiles = [];
  let x = 20;
  let labels = '';
  for (const k of keys) {
    labels += `<text x="${x}" y="40" fill="#fff" font-size="20" font-family="Microsoft YaHei, sans-serif">${k} ${LABEL[k]}</text>`;
    for (const n of [24, 32]) {
      const flat = await sharp({ create: { width: n, height: n, channels: 4, background: '#1a2226' } }).composite([{ input: await MODES[k](m, n) }]).png().toBuffer();
      tiles.push({ input: await sharp(flat).resize(n * 8, n * 8, { kernel: 'nearest' }).png().toBuffer(), left: x, top: 60 + (256 - n * 8) / 2 });
      x += n * 8 + 14;
    }
    x += 26;
  }
  await sharp(Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="${x}" height="340"><rect width="100%" height="100%" fill="#0f1417"/>${labels}</svg>`)).composite(tiles).png().toFile(path.join(D, 'pixels.png'));
  console.log('ok');
})();
