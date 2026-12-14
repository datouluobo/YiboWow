// 第 4 轮：grok 主体（subj-*.png，品红底）抠底后合成进系列六边形环（复用 round2/ring-only.png，取自 round2 A1）
// 用户要求每个方向先只出一张大图，确认后再导出各尺寸；本脚本只输出 YR-*-1024.png 与总览 showcase.png
// 运行：$env:NODE_PATH='D:\Program\Alma\alma-server\lib\node_modules'; node compose.cjs
const fs = require('fs');
const path = require('path');
const { key, fit, sharp } = require('../../YiboLegacy-Logo/round3/lib.cjs');
const D = __dirname;
const RING = path.join(D, '../round2/ring-only.png');
const AP = 313; // round2 compose.cjs 测得的环内缘内切半径（1024 下）
const LABEL = { R1a: 'R1a 木板 3×2 宝石+锁', R1b: 'R1b 石板 3 行+挂锁', R2a: 'R2a 镐锤首尾成环', R2b: 'R2b 双箭头循环+镐锤', M1: 'M1 板上专业符号+锁', M2: 'M2 板上供料箭头+锁', R1an: 'R1a 无锁', M2n: 'M2 无锁' };
const KEYS = (process.env.KEYS || Object.keys(LABEL).join(',')).split(',').filter((k) => fs.existsSync(path.join(D, `subj-${k}.png`)));

function checker(s = 12) {
  return `<pattern id="ck" width="${s * 2}" height="${s * 2}" patternUnits="userSpaceOnUse"><rect width="${s * 2}" height="${s * 2}" fill="#bfc3c6"/><rect width="${s}" height="${s}" fill="#8e9396"/><rect x="${s}" y="${s}" width="${s}" height="${s}" fill="#8e9396"/></pattern>`;
}

(async () => {
  const ring = fs.readFileSync(RING);
  const masters = {};
  for (const k of KEYS) {
    const { data: kd, info: ki } = await (await key(path.join(D, `subj-${k}.png`))).raw().toBuffer({ resolveWithObject: true });
    for (let i = 3; i < kd.length; i += 4) if (kd[i] < 48) kd[i] = 0; // 压掉品红噪点残留，避免 trim 失效
    const trimmed = await sharp(kd, { raw: { width: ki.width, height: ki.height, channels: 4 } }).png().toBuffer()
      .then((b) => sharp(b).trim({ threshold: 1 }).toBuffer({ resolveWithObject: true }));
    // 主体约占环内 70%：宽 ≤ 1.55·AP，高 ≤ 1.5·AP
    const sub = await sharp(trimmed.data).resize(Math.round(AP * 1.55), Math.round(AP * 1.5), { fit: 'inside', kernel: 'lanczos3' }).png().toBuffer({ resolveWithObject: true });
    const comp = await sharp({ create: { width: 1024, height: 1024, channels: 4, background: { r: 0, g: 0, b: 0, alpha: 0 } } })
      .composite([{ input: sub.data, left: Math.round((1024 - sub.info.width) / 2), top: Math.round((1024 - sub.info.height) / 2) }, { input: ring }]).png().toBuffer();
    fs.writeFileSync(path.join(D, `raw-${k}.png`), comp);
    const m = await fit(sharp(comp), 1024);
    fs.writeFileSync(path.join(D, `YR-${k}-1024.png`), m);
    masters[k] = m;
  }

  // 总览：每方向 深底 + 棋盘格 两格（棋盘格仅为透明预览）
  const cell = 360, per = 3;
  const comp = [];
  let svg = '';
  KEYS.forEach((k, i) => {
    const gx = 20 + (i % per) * (cell * 2 + 20), gy = 50 + Math.floor(i / per) * (cell + 50);
    svg += `<text x="${gx}" y="${gy - 14}" fill="#fff" font-size="22" font-family="Microsoft YaHei, sans-serif">${LABEL[k]}</text><rect x="${gx + cell}" y="${gy}" width="${cell}" height="${cell}" fill="url(#ck)"/>`;
  });
  for (let i = 0; i < KEYS.length; i++) {
    const b = await sharp(masters[KEYS[i]]).resize(cell, cell).png().toBuffer();
    const gx = 20 + (i % per) * (cell * 2 + 20), gy = 50 + Math.floor(i / per) * (cell + 50);
    comp.push({ input: b, left: gx, top: gy }, { input: b, left: gx + cell, top: gy });
  }
  const W = per * (cell * 2 + 20) + 20, H = 50 + Math.ceil(KEYS.length / per) * (cell + 50);
  await sharp(Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}"><defs>${checker()}</defs><rect width="100%" height="100%" fill="#161c1f"/>${svg}</svg>`)).composite(comp).png().toFile(path.join(D, 'showcase.png'));

  const edge = {};
  for (const k of KEYS) {
    const { data } = await sharp(masters[k]).raw().toBuffer({ resolveWithObject: true });
    let e = 0;
    for (let i = 0; i < 1024; i++) for (const [x, y] of [[i, 0], [i, 1023], [0, i], [1023, i]]) e = Math.max(e, data[(y * 1024 + x) * 4 + 3]);
    edge[k] = e;
  }
  console.log('edgeAlphaMax', JSON.stringify(edge));
})();
