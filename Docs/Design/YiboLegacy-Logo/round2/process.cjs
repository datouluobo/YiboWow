// 抠掉品红底 → 裁到主体 → 按系列母版比例居中 → 导出尺寸 + 对比板
const sharp = require('sharp');
const fs = require('fs');
const path = require('path');
const D = __dirname;
const ROOT = path.resolve(D, '../../../..');
const KEYS = (process.env.KEYS || 'B1,B2,B3,C1,C2,C3').split(',').filter((k) => fs.existsSync(path.join(D, 'raw-' + k + '.png')));

async function key(file) {
  const { data, info } = await sharp(file).ensureAlpha().raw().toBuffer({ resolveWithObject: true });
  const { width: W, height: H } = info;
  // 用四角 + 四边中点采样估计背景色
  const samples = [];
  const pick = (x, y) => { const i = (y * W + x) * 4; samples.push([data[i], data[i + 1], data[i + 2]]); };
  for (const [x, y] of [[8, 8], [W - 9, 8], [8, H - 9], [W - 9, H - 9], [W >> 1, 8], [W >> 1, H - 9], [8, H >> 1], [W - 9, H >> 1]]) pick(x, y);
  const bg = [0, 1, 2].map((c) => samples.reduce((s, v) => s + v[c], 0) / samples.length);
  const out = Buffer.alloc(W * H * 4);
  for (let p = 0; p < W * H; p++) {
    const i = p * 4;
    let [r, g, b] = [data[i], data[i + 1], data[i + 2]];
    // 品红特征：R、B 高，G 低。用"品红度"+与背景距离共同判断
    const mag = Math.min(r, b) - g; // 品红度
    const dist = Math.hypot(r - bg[0], g - bg[1], b - bg[2]);
    let a;
    if (dist < 60 && mag > 70) a = 0;
    else if (mag > 40 && dist < 150) a = Math.min(1, Math.max(0, (dist - 60) / 90));
    else a = 1;
    if (a > 0 && a < 1 || (a === 1 && mag > 30)) {
      // 去溢色：把多余的品红压回去
      const lim = g + 25;
      if (r > lim && b > lim) { r = Math.min(r, Math.max(g, (r + g) / 2 + 10)); b = Math.min(b, Math.max(g, (b + g) / 2 + 10)); }
    }
    // 生图模型已直接输出透明底时，保留原 alpha
    a = Math.min(a, data[i + 3] / 255);
    out[i] = r; out[i + 1] = g; out[i + 2] = b; out[i + 3] = Math.round(a * 255);
  }
  return sharp(out, { raw: { width: W, height: H, channels: 4 } });
}

async function fit(img, size) {
  // 裁到不透明主体，再按母版比例（主体占 ~88%）放进正方形
  const trimmed = await img.png().toBuffer().then((b) => sharp(b).trim({ threshold: 1 }).toBuffer({ resolveWithObject: true }));
  const { width: w, height: h } = trimmed.info;
  const S = Math.round(Math.max(w, h) / 0.88);
  return sharp({ create: { width: S, height: S, channels: 4, background: { r: 0, g: 0, b: 0, alpha: 0 } } })
    .composite([{ input: trimmed.data, left: Math.round((S - w) / 2), top: Math.round((S - h) / 2) }])
    .png().toBuffer().then((b) => sharp(b).resize(size, size, { kernel: 'lanczos3' }).png().toBuffer());
}

(async () => {
  const masters = {};
  for (const k of KEYS) {
    const keyed = await key(path.join(D, `raw-${k}.png`));
    const m = await fit(keyed, 1024);
    fs.writeFileSync(path.join(D, `YL-${k}-1024.png`), m);
    masters[k] = m;
    for (const n of [24, 32, 64, 128]) fs.writeFileSync(path.join(D, `YL-${k}-${n}.png`), await sharp(m).resize(n, n, { kernel: 'lanczos3' }).png().toBuffer());
  }

  const rows = [
    ...KEYS.map((k) => [`YL-${k}`, masters[k]]),
    ['上轮 B', path.join(D, '../round1/YL-B-1024.png')],
    ['上轮 C', path.join(D, '../round1/YL-C-1024.png')],
    ['YiboCore', path.join(ROOT, 'YiboCore/Media/YiboCoreIcon-master.png')],
    ['YiboMail', path.join(ROOT, 'YiboMail/Media/YiboMailIcon-master.png')],
    ['YiboTaskHub', path.join(ROOT, 'YiboTaskHub/Media/YiboTaskHubIcon-master.png')],
    ['YiboNPCInteract', path.join(ROOT, 'YiboNPCInteract/Media/YiboNPCInteractIcon-master.png')],
  ];
  const cols = [24, 32, 64, 128];
  const rowH = 150;
  let body = '';
  for (let r = 0; r < rows.length; r++) {
    const y = 70 + r * rowH;
    body += `<text x="24" y="${y + 74}" fill="#e6eef0" font-size="20" font-family="Microsoft YaHei, sans-serif">${rows[r][0]}</text>`;
    let x = 200;
    for (const bg of ['#1a2226', '#8a8f93']) {
      body += `<rect x="${x - 12}" y="${y}" width="420" height="${rowH - 14}" rx="8" fill="${bg}"/>`;
      let cx = x;
      for (const n of cols) {
        const buf = await sharp(rows[r][1]).resize(n, n, { kernel: 'lanczos3' }).png().toBuffer();
        body += `<image href="data:image/png;base64,${buf.toString('base64')}" x="${cx}" y="${y + (rowH - 14 - n) / 2}" width="${n}" height="${n}"/>`;
        cx += n + 26;
      }
      x += 440;
    }
  }
  const H = 70 + rows.length * rowH + 20;
  await sharp(Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="1100" height="${H}"><rect width="100%" height="100%" fill="#0f1417"/>
  <text x="24" y="42" fill="#fff" font-size="26" font-family="Microsoft YaHei, sans-serif">YiboLegacy Logo 第二轮对比 · 24 / 32 / 64 / 128 px</text>${body}</svg>`)).png().toFile(path.join(D, 'compare.png'));

  // 大图：深底 + 浅底各一排，便于检查抠图边缘
  const big = await Promise.all(KEYS.map((k) => sharp(masters[k]).resize(380, 380).png().toBuffer()));
  const comp = [];
  big.forEach((b, i) => { comp.push({ input: b, left: 20 + i * 400, top: 20 }); comp.push({ input: b, left: 20 + i * 400, top: 420 }); });
  const BW = KEYS.length * 400 + 20;
  const bgSvg = `<svg xmlns="http://www.w3.org/2000/svg" width="${BW}" height="820"><rect width="${BW}" height="410" fill="#161c1f"/><rect y="410" width="${BW}" height="410" fill="#d9dcde"/></svg>`;
  await sharp(Buffer.from(bgSvg)).composite(comp).png().toFile(path.join(D, 'showcase.png'));
  console.log('ok');
})();
