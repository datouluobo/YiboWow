const sharp = require('sharp');
const path = require('path');
const dir = __dirname;
(async () => { for (const n of [24,32,320]) await sharp(path.join(dir,'stage3-B-centered-draft.svg'), {density: 288}).resize(n,n).png().toFile(path.join(dir,`stage3-B-centered-${n}-draft.png`)); })();

