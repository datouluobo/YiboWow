// YiboRoster 第二轮：A/C/E 进化各 2 版 + 新方向 G/H/I；用户要求不再生成/预览 24px
// 抠底/居中复用 YiboLegacy-Logo/round3/lib.cjs
// 运行：$env:NODE_PATH='D:\Program\Alma\alma-server\lib\node_modules'; node process.cjs
const fs = require('fs');
const path = require('path');
const { key, fit, sharp } = require('../../YiboLegacy-Logo/round3/lib.cjs');
const D = __dirname;
const ROOT = path.resolve(D, '../../../..');
const KEYS = (process.env.KEYS || 'A1,A2,C1,C2,E1,E2,G,H,I').split(',').filter((k) => fs.existsSync(path.join(D, 'raw-' + k + '.png')));
const LABEL = {
  A1: 'A1 三兵卒V阵', A2: 'A2 骑士领两兵', C1: 'C1 骑士+箭头', C2: 'C2 2×2棋盘',
  E1: 'E1 三盾等大', E2: 'E2 三分盾', G: 'G 三职业武器', H: 'H 三顶头盔', I: 'I 三张角色卡',
};

function checker(s = 8) {
  return `<pattern id="ck" width="${s * 2}" height="${s * 2}" patternUnits="userSpaceOnUse"><rect width="${s * 2}" height="${s * 2}" fill="#bfc3c6"/><rect width="${s}" height="${s}" fill="#8e9396"/><rect x="${s}" y="${s}" width="${s}" height="${s}" fill="#8e9396"/></pattern>`;
}

(async () => {
  const masters = {};
  for (const k of KEYS) {
    const m = await fit(await key(path.join(D, `raw-${k}.png`)), 1024);
    fs.writeFileSync(path.join(D, `YR-${k}-1024.png`), m);
    masters[k] = m;
    for (const n of [32, 64, 128]) fs.writeFileSync(path.join(D, `YR-${k}-${n}.png`), await sharp(m).resize(n, n, { kernel: 'lanczos3' }).png().toBuffer());
  }

  const prev = ['A', 'C', 'E'].map((k) => [`上轮 ${k}`, path.join(D, `../round1/YR-${k}-1024.png`)]);
  const refs = ['YiboBuilds', 'YiboQuestBlocker', 'YiboCrafting', 'YiboNPCInteract'].map((a) => [a, path.join(ROOT, a, 'Media', `${a}Icon-master.png`)]);
  const rows = [...KEYS.map((k) => [LABEL[k] || k, masters[k]]), ...prev, ...refs];
  const cols = [32, 64];
  const rowH = 132;
  const panels = ['#1a2226', '#5a4632', 'url(#ck)'];
  let body = '';
  for (let r = 0; r < rows.length; r++) {
    const y = 70 + r * rowH;
    body += `<text x="20" y="${y + 66}" fill="#e6eef0" font-size="18" font-family="Microsoft YaHei, sans-serif">${rows[r][0]}</text>`;
    let x = 210;
    for (const bg of panels) {
      body += `<rect x="${x - 12}" y="${y}" width="140" height="${rowH - 12}" rx="8" fill="${bg}"/>`;
      let cx = x;
      for (const n of cols) {
        const buf = await sharp(rows[r][1]).resize(n, n, { kernel: 'lanczos3' }).png().toBuffer();
        body += `<image href="data:image/png;base64,${buf.toString('base64')}" x="${cx}" y="${y + (rowH - 12 - n) / 2}" width="${n}" height="${n}"/>`;
        cx += n + 20;
      }
      x += 156;
    }
    const big = await sharp(rows[r][1]).resize(120, 120, { kernel: 'lanczos3' }).png().toBuffer();
    body += `<rect x="${x - 12}" y="${y}" width="140" height="${rowH - 12}" rx="8" fill="#1a2226"/><image href="data:image/png;base64,${big.toString('base64')}" x="${x - 2}" y="${y}" width="120" height="120"/>`;
  }
  const W = 210 + 3 * 156 + 150;
  const H = 70 + rows.length * rowH + 20;
  await sharp(Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}"><defs>${checker()}</defs><rect width="100%" height="100%" fill="#0f1417"/>
  <text x="20" y="42" fill="#fff" font-size="22" font-family="Microsoft YaHei, sans-serif">YiboRoster Logo 第二轮 · 32/64 px（深底 / 暖褐 / 棋盘格=透明预览）+ 大图</text>${body}</svg>`)).png().toFile(path.join(D, 'compare.png'));

  // 大图：3 列网格，深底 + 棋盘格交替行
  const per = 3;
  const cell = 340;
  const comp = [];
  let labels = '';
  const groups = Math.ceil(KEYS.length / per);
  for (let i = 0; i < KEYS.length; i++) {
    const b = await sharp(masters[KEYS[i]]).resize(300, 300).png().toBuffer();
    const gx = 20 + (i % per) * cell * 2;
    const gy = 50 + Math.floor(i / per) * (cell + 40);
    comp.push({ input: b, left: gx, top: gy }, { input: b, left: gx + cell, top: gy });
    labels += `<text x="${gx}" y="${gy - 12}" fill="#fff" font-size="22" font-family="Microsoft YaHei, sans-serif">${LABEL[KEYS[i]] || KEYS[i]}</text>`;
    labels += `<rect x="${gx + cell - 10}" y="${gy - 10}" width="${cell - 20}" height="${cell - 20}" fill="url(#ck)"/>`;
  }
  const BW = per * cell * 2 + 20;
  const BH = 50 + groups * (cell + 40);
  await sharp(Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="${BW}" height="${BH}"><defs>${checker(12)}</defs><rect width="100%" height="100%" fill="#161c1f"/>${labels}</svg>`)).composite(comp).png().toFile(path.join(D, 'showcase.png'));

  const out = {};
  for (const k of KEYS) {
    const { data, info } = await sharp(masters[k]).raw().toBuffer({ resolveWithObject: true });
    const S = info.width;
    let e = 0;
    for (let i = 0; i < S; i++) for (const [x, y] of [[i, 0], [i, S - 1], [0, i], [S - 1, i]]) e = Math.max(e, data[(y * S + x) * 4 + 3]);
    out[k] = e;
  }
  console.log('edgeAlphaMax', JSON.stringify(out));
})();
