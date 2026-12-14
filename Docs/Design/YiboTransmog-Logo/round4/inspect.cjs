// 第 4 轮诊断：把 S 的 32/64px 与系列中小图清楚的图标并排，按整数倍最近邻放大，便于逐像素看问题
// 运行：$env:NODE_PATH='D:\Program\Alma\alma-server\lib\node_modules'; node inspect.cjs
const fs = require('fs');
const path = require('path');
const sharp = require('sharp');
const D = __dirname;
const ROOT = path.resolve(D, '../../../..');
const rows = [
  ['YT S', (n) => path.join(D, `../round3/YT-C1-S-${n}.png`)],
  ['Legendary', (n) => path.join(ROOT, `YiboLegendary/Media/YiboLegendaryIcon-${n}.png`)],
  ['Roster', (n) => path.join(ROOT, `YiboRoster/Media/YiboRosterIcon-${n}.png`)],
  ['AltoBoss', (n) => path.join(ROOT, `YiboAltoBoss/Media/YiboAltoBossIcon-${n}.png`)],
];
(async () => {
  const comp = []; let svg = '';
  for (let r = 0; r < rows.length; r++) {
    const y = 40 + r * 300;
    svg += `<text x="10" y="${y + 20}" fill="#fff" font-size="18" font-family="Arial">${rows[r][0]}</text>`;
    let x = 130;
    for (const [n, k] of [[32, 8], [64, 4]]) {
      const f = rows[r][1](n);
      if (!fs.existsSync(f)) continue;
      const big = await sharp(f).resize(n * k, n * k, { kernel: 'nearest' }).png().toBuffer();
      comp.push({ input: big, left: x, top: y });
      const nat = await sharp(f).png().toBuffer();
      comp.push({ input: nat, left: x + n * k + 10, top: y });
      x += n * k + 90;
    }
  }
  const W = 900, H = 40 + rows.length * 300;
  await sharp(Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}"><rect width="100%" height="100%" fill="#1a2226"/>${svg}</svg>`)).composite(comp).png().toFile(path.join(D, 'inspect.png'));
  // 主体占比与平均亮度对比（环内六边形区域）
  for (const [name, f] of rows) {
    const { data } = await sharp(f(64)).raw().toBuffer({ resolveWithObject: true });
    let op = 0, lum = 0;
    for (let i = 0; i < data.length; i += 4) if (data[i + 3] > 128) { op++; lum += 0.299 * data[i] + 0.587 * data[i + 1] + 0.114 * data[i + 2]; }
    console.log(name, 'opaque', op, 'meanLum', (lum / op).toFixed(0));
  }
})();
