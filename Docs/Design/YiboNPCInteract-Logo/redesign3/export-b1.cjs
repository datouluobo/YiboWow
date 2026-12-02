// 导出米白 B1 选定稿的各尺寸草案 + 实尺寸/放大预览（草案，未接入插件）
const s = require('sharp');
const path = require('path');
const D = __dirname;
const F = path.join(D, 'final');
const src = path.join(D, 'YNI-B1-1024.png');
const f = (n) => path.join(F, `YiboNPCInteractIcon-${n}.png`);

(async () => {
  for (const n of [16, 24, 32, 64, 128, 512, 1024]) await s(src).resize(n, n, { kernel: 'lanczos3' }).png().toFile(f(n));
  await s(src).resize(312, 312, { kernel: 'lanczos3' }).png().toFile(path.join(F, 'YiboNPCInteractIcon-master.png'));

  for (const n of [24, 32, 64]) {
    const { data, info } = await s(f(n)).raw().toBuffer({ resolveWithObject: true });
    const W = info.width, c = info.channels;
    let mx = 0;
    for (let i = 0; i < W; i++) for (const [x, y] of [[i, 0], [i, W - 1], [0, i], [W - 1, i]]) mx = Math.max(mx, data[(y * W + x) * c + 3]);
    console.log(n, 'edgeAlphaMax', mx);
  }

  // 实尺寸：深色 UI / 暖褐 UI / 浅色
  const bgs = ['#1a2226', '#3b2f22', '#d9dcde'];
  const groupW = 24 + 32 + 64 + 30 * 3 + 20;
  const W = 10 + bgs.length * (groupW + 10), H = 200;
  let svg = `<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}"><rect width="100%" height="100%" fill="#0f1417"/>`;
  const comp = [];
  bgs.forEach((bg, gi) => {
    const gx = 10 + gi * (groupW + 10);
    svg += `<rect x="${gx}" y="10" width="${groupW}" height="180" rx="8" fill="${bg}"/>`;
    let x = gx + 20;
    for (const n of [24, 32, 64]) { comp.push({ input: f(n), left: x, top: Math.round(100 - n / 2) }); x += n + 30; }
  });
  svg += '</svg>';
  await s(Buffer.from(svg)).composite(comp).png().toFile(path.join(F, 'native-preview.png'));

  // 24/32 放大 8 倍看像素
  const z = await Promise.all([24, 32].map((n) => s(f(n)).resize(n * 8, n * 8, { kernel: 'nearest' }).toBuffer()));
  await s({ create: { width: 24 * 8 + 32 * 8 + 60, height: 32 * 8 + 40, channels: 4, background: '#1a2226' } })
    .composite([{ input: z[0], left: 20, top: 20 + 32 * 4 - 24 * 4 }, { input: z[1], left: 24 * 8 + 40, top: 20 }])
    .png().toFile(path.join(F, 'zoom-preview.png'));
  console.log('ok');
})();
