// YiboRoster 第一轮：抠掉品红底 → 裁到主体 → 按系列母版比例（主体约 88%）居中 → 导出尺寸 + 对比板
// 抠底/居中逻辑复用 YiboLegacy-Logo/round3/lib.cjs（与 Legacy round1/round2 process.cjs 相同）
// 运行：$env:NODE_PATH='D:\Program\Alma\alma-server\lib\node_modules'; node process.cjs
const fs = require('fs');
const path = require('path');
const { key, fit, sharp } = require('../../YiboLegacy-Logo/round3/lib.cjs');
const D = __dirname;
const ROOT = path.resolve(D, '../../../..');
const KEYS = (process.env.KEYS || 'A,B,C,D,E,F').split(',').filter((k) => fs.existsSync(path.join(D, 'raw-' + k + '.png')));
const LABEL = { A: 'A 棋子编队', B: 'B 三色阵型战旗', C: 'C 战术棋盘', D: 'D 拼图分工', E: 'E 定位三盾', F: 'F 未出棋子(锤+扳手)' };

// 棋盘格仅用于预览透明区，不进入任何导出资源
function checker(w, h, s = 8) {
  return `<pattern id="ck" width="${s * 2}" height="${s * 2}" patternUnits="userSpaceOnUse"><rect width="${s * 2}" height="${s * 2}" fill="#bfc3c6"/><rect width="${s}" height="${s}" fill="#8e9396"/><rect x="${s}" y="${s}" width="${s}" height="${s}" fill="#8e9396"/></pattern>`;
}

(async () => {
  const masters = {};
  for (const k of KEYS) {
    const m = await fit(await key(path.join(D, `raw-${k}.png`)), 1024);
    fs.writeFileSync(path.join(D, `YR-${k}-1024.png`), m);
    masters[k] = m;
    for (const n of [24, 32, 64, 128]) fs.writeFileSync(path.join(D, `YR-${k}-${n}.png`), await sharp(m).resize(n, n, { kernel: 'lanczos3' }).png().toBuffer());
  }

  const refs = ['YiboCore', 'YiboBuilds', 'YiboCrafting', 'YiboTodo', 'YiboLegacy', 'YiboNPCInteract'];
  const rows = [
    ...KEYS.map((k) => [LABEL[k] || k, masters[k]]),
    ...refs.map((a) => [a, path.join(ROOT, a, 'Media', `${a}Icon-master.png`)]),
  ];
  const cols = [24, 32, 64];
  const rowH = 100;
  const panels = ['#1a2226', '#5a4632', 'url(#ck)'];
  let body = '';
  for (let r = 0; r < rows.length; r++) {
    const y = 70 + r * rowH;
    body += `<text x="20" y="${y + 52}" fill="#e6eef0" font-size="18" font-family="Microsoft YaHei, sans-serif">${rows[r][0]}</text>`;
    let x = 220;
    for (const bg of panels) {
      body += `<rect x="${x - 10}" y="${y}" width="200" height="${rowH - 12}" rx="8" fill="${bg}"/>`;
      let cx = x;
      for (const n of cols) {
        const buf = await sharp(rows[r][1]).resize(n, n, { kernel: 'lanczos3' }).png().toBuffer();
        body += `<image href="data:image/png;base64,${buf.toString('base64')}" x="${cx}" y="${y + (rowH - 12 - n) / 2}" width="${n}" height="${n}"/>`;
        cx += n + 18;
      }
      x += 214;
    }
    // 大图（128）放在右侧深底上
    const big = await sharp(rows[r][1]).resize(88, 88, { kernel: 'lanczos3' }).png().toBuffer();
    body += `<rect x="${x - 10}" y="${y}" width="108" height="${rowH - 12}" rx="8" fill="#1a2226"/><image href="data:image/png;base64,${big.toString('base64')}" x="${x}" y="${y}" width="88" height="88"/>`;
  }
  const W = 220 + 3 * 214 + 120;
  const H = 70 + rows.length * rowH + 20;
  await sharp(Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}"><defs>${checker()}</defs><rect width="100%" height="100%" fill="#0f1417"/>
  <text x="20" y="42" fill="#fff" font-size="24" font-family="Microsoft YaHei, sans-serif">YiboRoster Logo 第一轮 · 24/32/64 px（深底 / 暖褐 / 棋盘格=透明预览）+ 大图</text>${body}</svg>`)).png().toFile(path.join(D, 'compare.png'));

  // 大图：深底 + 棋盘格各一排，便于检查抠图边缘
  const bigs = await Promise.all(KEYS.map((k) => sharp(masters[k]).resize(380, 380).png().toBuffer()));
  const comp = [];
  let labels = '';
  bigs.forEach((b, i) => {
    comp.push({ input: b, left: 20 + i * 400, top: 50 });
    comp.push({ input: b, left: 20 + i * 400, top: 450 });
    labels += `<text x="${30 + i * 400}" y="34" fill="#fff" font-size="22" font-family="Microsoft YaHei, sans-serif">${LABEL[KEYS[i]] || KEYS[i]}</text>`;
  });
  const BW = KEYS.length * 400 + 20;
  const bgSvg = `<svg xmlns="http://www.w3.org/2000/svg" width="${BW}" height="850"><defs>${checker(0, 0, 12)}</defs><rect width="${BW}" height="440" fill="#161c1f"/><rect y="440" width="${BW}" height="410" fill="url(#ck)"/>${labels}</svg>`;
  await sharp(Buffer.from(bgSvg)).composite(comp).png().toFile(path.join(D, 'showcase.png'));

  // 透明边检查（母版四边 alpha）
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
