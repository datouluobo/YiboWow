from PIL import Image,ImageDraw,ImageFont,ImageChops
from pathlib import Path
p=Path(__file__).parent
out=Image.new('RGB',(1000,650),'#10171a'); d=ImageDraw.Draw(out)
f='C:/Windows/Fonts/msyh.ttc'
def text(x,y,s,n=16,c='#d9e3e0'): d.text((x,y),s,font=ImageFont.truetype(f,n),fill=c)
def icon(n,x,y):
 im=Image.open(p/f'stage4-B-{n}-preview.png').convert('RGBA'); out.paste(im,(x,y),im)
text(28,20,'YNI · B 方向实尺寸预览',27)
text(28,63,'阶段 4 · 待确认  |  以下界面为示意，不是游戏截图',15,'#a5b4b0')
for i,(n,x) in enumerate([(24,55),(32,250),(64,465)]):
 text(x,110,f'{n} × {n} px',17)
 d.rounded_rectangle((x,145,x+155,235),radius=7,fill='#242c2f',outline='#4a5555')
 icon(n,x+16,158)

text(28,268,'界面模拟：原尺寸摆放',20)
# broker strip
d.rounded_rectangle((28,310,492,362),radius=5,fill='#282a27',outline='#6d6551')
icon(24,42,324); text(78,326,'NPC交互',15); text(365,326,'Broker 行',13,'#adb7ac')
# compact list
d.rounded_rectangle((28,382,492,433),radius=5,fill='#20292b',outline='#576360')
icon(24,42,395); text(78,397,'NPC交互',15); text(354,397,'紧凑列表',13,'#adb7ac')
# minimap mock
d.ellipse((600,306,820,526),fill='#253b34',outline='#857857',width=7)
d.ellipse((609,315,811,517),outline='#111b1b',width=4)
d.line((660,360,720,398,772,360),fill='#58735d',width=4); d.line((640,457,710,420,772,465),fill='#4b6858',width=5)
d.ellipse((774,326,820,372),fill='#202728',outline='#b9a46d',width=3)
icon(32,781,333)
text(603,550,'小地图按钮 · 32px',15)
text(28,587,'24/32/64px 分别由同一 SVG 渲染；颜色仅为骨架灰度，尚未风格化。',14,'#a5b4b0')
out.save(p/'stage4-preview.png')
for n in (24,32,64):
 im=Image.open(p/f'stage4-B-{n}-preview.png').convert('RGBA'); a=im.getchannel('A');
 edges=[a.crop(box).getextrema()[1] for box in [(0,0,n,1),(0,n-1,n,n),(0,0,1,n),(n-1,0,n,n)]]
 print(n,'bbox',a.getbbox(),'edge max',edges)
 if n in (24,32):
  old=Image.open(p/f'stage3-B-full-{n}-draft.png').convert('RGBA'); print('matches stage 3:',ImageChops.difference(im,old).getbbox() is None)

