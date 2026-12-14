// YiboTransmog 第 1 轮：主体（subj-*.png，品红底）抠底后合成进系列六边形环（复用 YiboRoster round2/ring-only.png）
// 输出 YT-*-1024.png（大图母版候选）与 showcase.png（每方向：深底大图 + 棋盘格 + 32/64px 实尺寸三种底）
// 运行：$env:NODE_PATH='D:\Program\Alma\alma-server\lib\node_modules'; node compose.cjs
const fs = require('fs');
const path = require('path');
const { key, fit, sharp } = require('../../YiboLegacy-Logo/round3/lib.cjs');
const D = __dirname;
const RING = path.join(D, '../../YiboRoster-Logo/round2/ring-only.png');
const AP = 313; // 环内缘内切半径（1024 下），YiboRoster round2 测得
const LABEL = {
  A: 'A 衣架上的胸甲', B: 'B 幻化魔镜', C: 'C 半板半布胸甲', D: 'D 肩甲 + 魔法漩涡', E: 'E 打开的衣柜', F: 'F 头盔 + 魔杖',
};
const KEYS = (process.env.KEYS || Object.keys(LABEL).join(',')).split(',').filter((k) => fs.existsSync(path.join(D, `subj-${k}.png`)));

function checker(s = 10) {
  return `<pattern id="ck" width="${s * 2}" height="${s * 2}" patternUnits="userSpaceOnUse"><rect width="${s * 2}" height="${s * 2}" fill="#bfc3c6"/><rect width="${s}" height="${s}" fill="#8e9396"/><rect x="${s}" y="${s}" width="${s}" height="${s}" fill="#8e9396"/></pattern>`;
}

(async () => {
  const ring = fs.readFileSync(RING);
  const masters = {};
  for (const k of KEYS) {
    // 先转成干净 PNG（去掉 C2PA 等附加块）再抠底
    const clean = await sharp(path.join(D, `subj-${k}.png`)).png().toBuffer();
    const tmp = path.join(D, `.clean-${k}.png`); fs.writeFileSync(tmp, clean);
    const { data: kd, info: ki } = await (await key(tmp)).raw().toBuffer({ resolveWithObject: true });
    fs.unlinkSync(tmp);
    for (let i = 3; i < kd.length; i += 4) if (kd[i] < 48) kd[i] = 0;
    const keyed = await sharp(kd, { raw: { width: ki.width, height: ki.height, channels: 4 } }).png().toBuffer();
    const trimmed = await sharp(keyed).trim({ threshold: 1 }).toBuffer({ resolveWithObject: true });
    const sub = await sharp(trimmed.data).resize(Math.round(AP * 1.55), Math.round(AP * 1.5), { fit: 'inside', kernel: 'lanczos3' }).png().toBuffer({ resolveWithObject: true });
    const comp = await sharp({ create: { width: 1024, height: 1024, channels: 4, background: { r: 0, g: 0, b: 0, alpha: 0 } } })
      .composite([{ input: sub.data, left: Math.round((1024 - sub.info.width) / 2), top: Math.round((1024 - sub.info.height) / 2) }, { input: ring }]).png().toBuffer();
    const m = await fit(sharp(comp), 1024);
    fs.writeFileSync(path.join(D, `YT-${k}-1024.png`), m);
    masters[k] = m;
  }

  // 总览：每方向一行 = 深底大图 280 + 棋盘格 280 + 三种底上的 32/64 实尺寸
  const big = 280, rowH = big + 50;
  const bgs = ['#1a2226', '#5a4632', '#8a8f93'];
  const comp = [];
  let svg = '';
  const per = 2, colW = big * 2 + 3 * 130 + 60;
  for (let i = 0; i < KEYS.length; i++) {
    const k = KEYS[i];
    const gx = 20 + (i % per) * colW, gy = 60 + Math.floor(i / per) * rowH;
    svg += `<text x="${gx}" y="${gy - 14}" fill="#fff" font-size="22" font-family="Microsoft YaHei, sans-serif">${LABEL[k]}</text>`;
    svg += `<rect x="${gx + big}" y="${gy}" width="${big}" height="${big}" fill="url(#ck)"/>`;
    const b = await sharp(masters[k]).resize(big, big).png().toBuffer();
    comp.push({ input: b, left: gx, top: gy }, { input: b, left: gx + big, top: gy });
    for (let j = 0; j < bgs.length; j++) {
      const bx = gx + big * 2 + 20 + j * 130;
      svg += `<rect x="${bx}" y="${gy}" width="120" height="${big}" rx="6" fill="${bgs[j]}"/>`;
      for (const [n, y] of [[32, gy + 40], [64, gy + 140]]) {
        // 预览按 export-final 规则近似：≤128 用 P2（4 倍中间图 + 对比 + 饱和 + 锐化）
        const mid = await sharp(masters[k]).resize(n * 4, n * 4, { kernel: 'lanczos3' }).linear(1.12, -10).png().toBuffer();
        const s = await sharp(mid).resize(n, n, { kernel: 'lanczos3' }).modulate({ saturation: 1.25 }).sharpen({ sigma: n <= 32 ? 0.9 : 0.5, m1: 1.2, m2: 2.5 }).png().toBuffer();
        comp.push({ input: s, left: bx + Math.round((120 - n) / 2), top: y });
      }
    }
  }
  const W = per * colW + 20, H = 60 + Math.ceil(KEYS.length / per) * rowH;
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
