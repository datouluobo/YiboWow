const sharp=require('sharp'),path=require('path');
(async()=>{for(const n of [24,32,64]) await sharp(path.join(__dirname,'stage3-B-full-draft.svg'),{density:288}).resize(n,n).png().toFile(path.join(__dirname,`stage4-B-${n}-preview.png`));})();
