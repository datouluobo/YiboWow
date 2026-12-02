from PIL import Image, ImageDraw, ImageFont
from pathlib import Path
p=Path(__file__).parent
font='C:/Windows/Fonts/msyh.ttc'
out=Image.new('RGB',(900,490),'#11181b'); d=ImageDraw.Draw(out)
def t(pos,s,n=18,c='#dce7e5'): d.text(pos,s,font=ImageFont.truetype(font,n),fill=c)
t((28,22),'YNI · B 方向居中骨架（返工）',27)
t((29,64),'阶段 3 · 待确认  |  灰度结构  |  透明外围',15,'#a5b6b4')
im=Image.open(p/'stage3-B-centered-320-draft.png').convert('RGBA'); out.paste(im,(55,110),im)
for i,(s,y) in enumerate([(32,160),(24,260)]):
 t((480,y-31),f'{s} × {s} px  实际尺寸',18)
 for x,bg in [(480,'#20282c'),(650,'#e0e5e3')]:
  d.rounded_rectangle((x-15,y-10,x+120,y+60),radius=6,fill=bg)
  icon=Image.open(p/f'stage3-B-centered-{s}-draft.png').convert('RGBA'); out.paste(icon,(x,y),icon)
t((28,450),'放大图用于查看形状；右侧为实际像素预览。尚未添加材质或接入游戏。',14,'#a5b6b4')
out.save(p/'stage3-centered-preview.png')
for n in [24,32]:
 im=Image.open(p/f'stage3-B-centered-{n}-draft.png').convert('RGBA'); a=im.getchannel('A'); print(n, 'bbox',a.getbbox(),'edge maxima',*[max(a.crop(box).getdata()) for box in [(0,0,n,1),(0,n-1,n,n),(0,0,1,n),(n-1,0,n,n)]])

