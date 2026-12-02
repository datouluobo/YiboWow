// YNI 重设计对比稿：按现有 Yibo 系列图标风格（青绿斜面六边形 + WoW 物品质感）手绘矢量
const sharp = require('sharp');
const fs = require('fs');
const path = require('path');
const OUT = __dirname;
const ROOT = path.resolve(__dirname, '../../../..');

const C = 128;
const hex = (R, cx = C, cy = C) =>
  Array.from({ length: 6 }, (_, i) => {
    const a = ((-90 + 60 * i) * Math.PI) / 180;
    return [cx + R * Math.cos(a), cy + R * Math.sin(a)];
  });
const pts = (p) => p.map(([x, y]) => `${x.toFixed(2)},${y.toFixed(2)}`).join(' ');
const mix = (a, b, t) => {
  const h = (s) => [1, 3, 5].map((i) => parseInt(s.slice(i, i + 2), 16));
  const [A, B] = [h(a), h(b)];
  return '#' + A.map((v, i) => Math.round(v + (B[i] - v) * t).toString(16).padStart(2, '0')).join('');
};

function frame() {
  const o = hex(118), i = hex(104);
  const L = [-0.55, -0.83];
  let facets = '';
  for (let k = 0; k < 6; k++) {
    const n = k === 5 ? 0 : k + 1;
    const ang = ((-60 + 60 * k) * Math.PI) / 180;
    const d = Math.cos(ang) * L[0] + Math.sin(ang) * L[1]; // -1..1
    const t = (d + 1) / 2;
    const col = t > 0.5 ? mix('#22e0d6', '#b8fffa', (t - 0.5) * 2) : mix('#0a8f93', '#22e0d6', t * 2);
    facets += `<polygon points="${pts([o[k], o[n], i[n], i[k]])}" fill="${col}"/>`;
  }
  return `
  <polygon points="${pts(hex(124))}" fill="#041417"/>
  ${facets}
  <polygon points="${pts(hex(118))}" fill="none" stroke="#041417" stroke-width="3" stroke-linejoin="round"/>
  <polygon points="${pts(hex(104))}" fill="#041a1e"/>
  <polygon points="${pts(hex(100))}" fill="url(#plate)"/>
  <polygon points="${pts([hex(118)[5], hex(118)[0], hex(112)[0], hex(112)[5]])}" fill="#ffffff" opacity=".35"/>`;
}

const defs = `
<defs>
  <radialGradient id="plate" cx="0.42" cy="0.36" r="0.75">
    <stop offset="0" stop-color="#2c8f90"/><stop offset=".55" stop-color="#11505a"/><stop offset="1" stop-color="#072b31"/>
  </radialGradient>
  <linearGradient id="steel" x1="0" y1="0" x2="1" y2="0.35">
    <stop offset="0" stop-color="#f6fcff"/><stop offset=".45" stop-color="#b6c6d0"/><stop offset="1" stop-color="#5d707d"/>
  </linearGradient>
  <linearGradient id="gold" x1="0" y1="0" x2="0.4" y2="1">
    <stop offset="0" stop-color="#fff5c8"/><stop offset=".45" stop-color="#f3c04b"/><stop offset="1" stop-color="#9a5b12"/>
  </linearGradient>
  <linearGradient id="goldH" x1="0" y1="0" x2="1" y2="0.5">
    <stop offset="0" stop-color="#fff3c0"/><stop offset=".5" stop-color="#f0b93e"/><stop offset="1" stop-color="#93540f"/>
  </linearGradient>
  <linearGradient id="parch" x1="0" y1="0" x2="0.5" y2="1">
    <stop offset="0" stop-color="#fff8e2"/><stop offset=".6" stop-color="#ecd4a0"/><stop offset="1" stop-color="#bf9150"/>
  </linearGradient>
  <linearGradient id="roll" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="#f6dca2"/><stop offset=".5" stop-color="#c9954c"/><stop offset="1" stop-color="#7a4c1c"/>
  </linearGradient>
  <linearGradient id="teal" x1="0" y1="0" x2="0.3" y2="1">
    <stop offset="0" stop-color="#d4fffb"/><stop offset=".5" stop-color="#3fe3d8"/><stop offset="1" stop-color="#0b8c8c"/>
  </linearGradient>
  <radialGradient id="glow"><stop offset="0" stop-color="#9ffff6" stop-opacity=".95"/><stop offset=".45" stop-color="#3fe3d8" stop-opacity=".55"/><stop offset="1" stop-color="#3fe3d8" stop-opacity="0"/></radialGradient>
</defs>`;

// 手形：食指向上（局部坐标）
function hand(fill, ink, trim) {
  const shapes = [
    `<rect x="84" y="134" width="26" height="48" rx="13" transform="rotate(-22 97 158)"/>`,
    `<rect x="94" y="132" width="82" height="60" rx="20"/>`,
    `<rect x="113" y="74" width="30" height="86" rx="15"/>`,
    `<rect x="138" y="134" width="44" height="20" rx="10"/>`,
    `<rect x="140" y="153" width="42" height="20" rx="10"/>`,
    `<rect x="137" y="172" width="40" height="19" rx="9.5"/>`,
  ];
  const cuff = `<path d="M102 186 L170 186 L174 214 L98 214 Z"/>`;
  return `
  <g fill="${ink}" stroke="${ink}" stroke-width="12" stroke-linejoin="round">${shapes.join('')}${cuff}</g>
  <g fill="${trim}">${cuff}</g>
  <path d="M100 196 L172 196" stroke="${ink}" stroke-width="3"/>
  <g fill="${fill}">${shapes.join('')}</g>
  <g fill="none" stroke="${ink}" stroke-width="3.5" stroke-linecap="round">
    <path d="M115 104 L141 104"/><path d="M115 128 L141 128"/>
    <path d="M140 153 L176 153"/><path d="M141 172 L174 172"/>
    <path d="M106 140 Q112 150 113 160"/>
  </g>
  <rect x="118" y="80" width="8" height="70" rx="4" fill="#fff" opacity=".6"/>
  <rect x="100" y="140" width="9" height="40" rx="4.5" fill="#fff" opacity=".35"/>
  <rect x="145" y="137" width="22" height="5" rx="2.5" fill="#fff" opacity=".5"/>
  <rect x="106" y="189" width="40" height="4" rx="2" fill="#fff" opacity=".55"/>`;
}

const variants = {
  // A：钢铁护手点按金色选项（延续已确认语义）
  A: () => `
  <ellipse cx="128" cy="106" rx="40" ry="20" fill="url(#glow)"/>
  <rect x="68" y="72" width="120" height="36" rx="18" fill="#2b1503" stroke="#2b1503" stroke-width="10"/>
  <rect x="68" y="72" width="120" height="36" rx="18" fill="url(#gold)"/>
  <rect x="78" y="77" width="100" height="9" rx="4.5" fill="#fff" opacity=".55"/>
  <circle cx="86" cy="90" r="6.5" fill="url(#teal)" stroke="#2b1503" stroke-width="3"/>
  <g transform="translate(126 148) scale(.8) translate(-136 -150)">${hand('url(#steel)', '#0f171c', 'url(#goldH)')}</g>`,

  // B：WoW 经典金色护手光标 + 点击波纹（斜向构图）
  B: () => `
  <g fill="none" stroke-linecap="round">
    <path d="M58 92 A30 30 0 0 1 92 58" stroke="#041a1e" stroke-width="12"/>
    <path d="M58 92 A30 30 0 0 1 92 58" stroke="#5ff0e4" stroke-width="6"/>
    <path d="M70 92 A18 18 0 0 1 92 70" stroke="#041a1e" stroke-width="10"/>
    <path d="M70 92 A18 18 0 0 1 92 70" stroke="#b8fff8" stroke-width="5"/>
  </g>
  <circle cx="90" cy="90" r="16" fill="url(#glow)"/>
  <g transform="translate(136 136) rotate(-38) scale(.72) translate(-136 -146)">${hand('url(#gold)', '#2b1503', 'url(#teal)')}</g>`,

  // C：对话卷轴，青绿箭头选中高亮选项
  C: () => `
  <g stroke="#3a2208" stroke-width="10" stroke-linejoin="round" fill="#3a2208">
    <rect x="80" y="74" width="96" height="112" rx="4"/>
    <rect x="72" y="64" width="112" height="22" rx="11"/><rect x="72" y="174" width="112" height="22" rx="11"/>
  </g>
  <rect x="80" y="74" width="96" height="112" fill="url(#parch)"/>
  <rect x="72" y="64" width="112" height="22" rx="11" fill="url(#roll)"/>
  <rect x="72" y="174" width="112" height="22" rx="11" fill="url(#roll)"/>
  <rect x="80" y="68" width="80" height="5" rx="2.5" fill="#fff" opacity=".55"/>
  <rect x="80" y="178" width="80" height="5" rx="2.5" fill="#fff" opacity=".45"/>
  <rect x="104" y="96" width="58" height="10" rx="5" fill="#8a5a2b"/>
  <circle cx="94" cy="101" r="5" fill="#8a5a2b"/>
  <rect x="104" y="157" width="50" height="9" rx="4.5" fill="#8a5a2b" opacity=".75"/>
  <circle cx="94" cy="161.5" r="4.5" fill="#8a5a2b" opacity=".75"/>
  <rect x="58" y="116" width="140" height="32" rx="10" fill="url(#glow)"/>
  <rect x="86" y="120" width="96" height="24" rx="12" fill="#2b1503"/>
  <rect x="89" y="123" width="90" height="18" rx="9" fill="url(#gold)"/>
  <rect x="96" y="125" width="70" height="5" rx="2.5" fill="#fff" opacity=".6"/>
  <path d="M56 112 L88 132 L56 152 Z" fill="#041a1e" stroke="#041a1e" stroke-width="9" stroke-linejoin="round"/>
  <path d="M56 112 L88 132 L56 152 Z" fill="url(#teal)"/>
  <path d="M60 119 L76 129" stroke="#fff" stroke-width="3" stroke-linecap="round" opacity=".7"/>`,
};

const svgOf = (k) =>
  `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 256" width="256" height="256">${defs}${frame()}${variants[k]()}</svg>`;

(async () => {
  const sizes = [24, 32, 64, 128, 512];
  const pngs = {};
  for (const k of Object.keys(variants)) {
    const svg = svgOf(k);
    fs.writeFileSync(path.join(OUT, `YNI-${k}.svg`), svg);
    for (const n of sizes) {
      const buf = await sharp(Buffer.from(svg), { density: 72 * (n / 256) * 4 }).resize(n, n).png().toBuffer();
      fs.writeFileSync(path.join(OUT, `YNI-${k}-${n}.png`), buf);
      pngs[`${k}-${n}`] = buf;
    }
  }

  // 对比板：新方案 + 现有系列图标 + 旧骨架
  const ref = [
    ['YiboCore', 'YiboCore/Media/YiboCoreIcon-master.png'],
    ['YiboMail', 'YiboMail/Media/YiboMailIcon-master.png'],
    ['YiboTaskHub', 'YiboTaskHub/Media/YiboTaskHubIcon-master.png'],
    ['旧 YQB 图标', 'YiboNPCInteract/Media/YiboQuestBlockerIcon-master.png'],
  ];
  const rows = [
    ...Object.keys(variants).map((k) => [`新 YNI-${k}`, null, k]),
    ['阶段4 骨架', 'Docs/Design/YiboNPCInteract-Logo/stage3-B-full-draft.svg'],
    ...ref,
  ];
  const cols = [24, 32, 64, 128];
  const rowH = 150, W = 1100;
  const b64 = async (row, n) => {
    let buf;
    if (row[2]) buf = row[2] && (await sharp(Buffer.from(svgOf(row[2])), { density: 300 }).resize(n, n).png().toBuffer());
    else buf = await sharp(path.join(ROOT, row[1]), { density: 300 }).resize(n, n).png().toBuffer();
    return 'data:image/png;base64,' + buf.toString('base64');
  };
  let body = '';
  for (let r = 0; r < rows.length; r++) {
    const y = 70 + r * rowH;
    body += `<text x="24" y="${y + 70}" fill="#e6eef0" font-size="20" font-family="Microsoft YaHei, sans-serif">${rows[r][0]}</text>`;
    let x = 200;
    for (const bg of ['#1a2226', '#8a8f93']) {
      body += `<rect x="${x - 12}" y="${y}" width="420" height="${rowH - 14}" rx="8" fill="${bg}"/>`;
      let cx = x;
      for (const n of cols) {
        body += `<image href="${await b64(rows[r], n)}" x="${cx}" y="${y + (rowH - 14 - n) / 2}" width="${n}" height="${n}"/>`;
        cx += n + 26;
      }
      x += 440;
    }
  }
  const H = 70 + rows.length * rowH + 20;
  const sheet = `<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}"><rect width="100%" height="100%" fill="#0f1417"/>
  <text x="24" y="42" fill="#fff" font-size="26" font-family="Microsoft YaHei, sans-serif">YNI 新 Logo 对比 · 24 / 32 / 64 / 128 px（深底 | 灰底）</text>${body}</svg>`;
  await sharp(Buffer.from(sheet)).png().toFile(path.join(OUT, 'compare.png'));

  // 大图并排
  const big = await Promise.all(Object.keys(variants).map((k) => sharp(Buffer.from(svgOf(k)), { density: 144 }).resize(400, 400).png().toBuffer()));
  await sharp({ create: { width: 1260, height: 440, channels: 4, background: '#5b6064' } })
    .composite(big.map((input, i) => ({ input, left: 20 + i * 420, top: 20 })))
    .png().toFile(path.join(OUT, 'showcase.png'));
  console.log('ok');
})();
