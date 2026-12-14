// 第 2 轮 E1/G/H：grok 只生成主体（subj-*.png，品红底，无外框），这里合成到系列六边形环里
// 环：从 YR-I-1024.png（本轮已抠底的卡片方向）沿径向扫描，清掉环内侧之前的所有像素，只保留环
// 运行：$env:NODE_PATH='D:\Program\Alma\alma-server\lib\node_modules'; node compose.cjs
const fs = require('fs');
const path = require('path');
const { key, fit, sharp } = require('../../YiboLegacy-Logo/round3/lib.cjs');
const D = __dirname;
const RING_SRC = path.join(D, process.env.RING || 'YR-I-1024.png');
const KEYS = (process.env.KEYS || 'E1,G,H').split(',').filter((k) => fs.existsSync(path.join(D, `subj-${k}.png`)));

const isTeal = (r, g, b, a) => a > 200 && g > 150 && b > 140 && r < 120 && g - r > 80;

async function ring() {
  const { data, info } = await sharp(RING_SRC).ensureAlpha().raw().toBuffer({ resolveWithObject: true });
  const S = info.width, c = S / 2;
  const out = Buffer.from(data);
  const N = 2048;
  const innerR = new Float32Array(N);
  for (let t = 0; t < N; t++) {
    const ang = (t / N) * Math.PI * 2, dx = Math.cos(ang), dy = Math.sin(ang);
    let hit = c;
    for (let r = 40; r < c; r++) {
      const x = Math.round(c + dx * r), y = Math.round(c + dy * r);
      const i = (y * S + x) * 4;
      // 连续 3 个青绿像素视为环的内缘
      let ok = true;
      for (let s = 0; s < 3; s++) {
        const xx = Math.round(c + dx * (r + s)), yy = Math.round(c + dy * (r + s));
        const j = (yy * S + xx) * 4;
        if (!isTeal(data[j], data[j + 1], data[j + 2], data[j + 3])) { ok = false; break; }
      }
      if (ok) { hit = r; break; }
    }
    innerR[t] = hit;
  }
  // 中值平滑，避免个别角度被主体干扰
  const sm = new Float32Array(N);
  for (let t = 0; t < N; t++) { const w = []; for (let d = -12; d <= 12; d++) w.push(innerR[(t + d + N) % N]); w.sort((a, b) => a - b); sm[t] = w[12]; }
  // 卡片宝石的青蓝辉光会被误判为环内缘：用正六边形（尖顶）拟合，偏离模型 >4% 的角度改用模型值
  // 尖顶六边形的边法线在 0°、60°…（屏幕坐标），r(θ) = a / cos(θ 到最近边法线的夹角)
  const dev = (t) => { const th = (t / N) * Math.PI * 2; const k = Math.round(th / (Math.PI / 3)); return th - k * (Math.PI / 3); };
  const aEst = Array.from(sm, (r, t) => r * Math.cos(dev(t))).sort((a, b) => a - b)[Math.floor(N * 0.6)];
  for (let t = 0; t < N; t++) { const model = aEst / Math.cos(dev(t)); if (Math.abs(sm[t] - model) / model > 0.04) sm[t] = model; }
  const keep = 14; // 保留环内侧深色描边的宽度（1024 下）
  for (let y = 0; y < S; y++) for (let x = 0; x < S; x++) {
    const dx = x - c, dy = y - c, r = Math.hypot(dx, dy);
    let t = Math.round(((Math.atan2(dy, dx) + Math.PI * 2) % (Math.PI * 2)) / (Math.PI * 2) * N) % N;
    if (r < sm[t] - keep) out[(y * S + x) * 4 + 3] = 0;
  }
  const sorted = Array.from(sm).sort((a, b) => a - b);
  const meanInner = sm.reduce((a, b) => a + b, 0) / N;
  // 六边形内切半径 ≈ 径向内缘的低分位（去掉被主体干扰的个别角度）
  return { buf: await sharp(out, { raw: { width: S, height: S, channels: 4 } }).png().toBuffer(), S, minInner: sorted[Math.floor(N * 0.1)], meanInner };
}

(async () => {
  const R = await ring();
  fs.writeFileSync(path.join(D, 'ring-only.png'), R.buf);
  for (const k of KEYS) {
    const keyedImg = await key(path.join(D, `subj-${k}.png`));
    // grok 的品红底有噪点，会残留低 alpha，先压掉再 trim，否则 trim 不到主体
    const { data: kd, info: ki } = await keyedImg.raw().toBuffer({ resolveWithObject: true });
    for (let i = 3; i < kd.length; i += 4) if (kd[i] < 48) kd[i] = 0;
    const keyed = await sharp(kd, { raw: { width: ki.width, height: ki.height, channels: 4 } }).png().toBuffer();
    fs.writeFileSync(path.join(D, `subj-${k}-keyed.png`), keyed);
    const trimmed = await sharp(keyed).trim({ threshold: 1 }).toBuffer({ resolveWithObject: true });
    // 主体放进环内：宽、高分别限制在内切半径的比例内（横向构图可更宽，参考 A1 等主体约占环内 70%）
    const ap = R.minInner;
    const sub = await sharp(trimmed.data).resize(Math.round(ap * 1.62), Math.round(ap * 1.5), { fit: 'inside', kernel: 'lanczos3' }).png().toBuffer({ resolveWithObject: true });
    const left = Math.round((R.S - sub.info.width) / 2), top = Math.round((R.S - sub.info.height) / 2);
    const comp = await sharp({ create: { width: R.S, height: R.S, channels: 4, background: { r: 0, g: 0, b: 0, alpha: 0 } } })
      .composite([{ input: sub.data, left, top }, { input: R.buf }]).png().toBuffer();
    // 写成 raw-*.png（已透明），process.cjs 会按常规抠底/居中流程处理（透明底时保留原 alpha）
    fs.writeFileSync(path.join(D, `raw-${k}.png`), comp);
    console.log('composed', k, sub.info.width, sub.info.height);
  }
  console.log('ring inner radius min/mean', R.minInner.toFixed(0), R.meanInner.toFixed(0));
})();
