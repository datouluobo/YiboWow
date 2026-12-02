from PIL import Image,ImageDraw,ImageFont
from pathlib import Path
p=Path(__file__).parent
src=Image.open(p/'stage5-style-source-draft.png').convert('RGBA')
print('source',src.size,'alpha extrema',src.getchannel('A').getextrema())
font='C:/Windows/Fonts/msyh.ttc'
out=Image.new('RGB',(1000,630),'#10171a'); d=ImageDraw.Draw(out)
def t(x,y,s,n=16,c='#d9e3e0'): d.text((x,y),s,font=ImageFont.truetype(font,n),fill=c)
def icon(n,x,y):
 im=src.resize((n,n),Image.Resampling.LANCZOS); im.save(p/f'stage5-style-{n}-draft.png'); out.paste(im,(x,y),im)
 a=im.getchannel('A'); print(n,'bbox',a.getbbox(),'edge max',[a.crop(box).getextrema()[1] for box in [(0,0,n,1),(0,n-1,n,n),(0,0,1,n),(n-1,0,n,n)]])
t(28,20,'YNI · WoW 材质草案',27);t(28,63,'阶段 5 · 待确认  |  材质方向与实尺寸  |  界面仅为示意',15,'#a5b4b0')
for n,x in [(24,55),(32,250),(64,465)]:
 t(x,110,f'{n} × {n} px',17);d.rounded_rectangle((x,145,x+155,235),radius=7,fill='#242c2f',outline='#4a5555');icon(n,x+16,158)
t(28,268,'界面模拟：原尺寸摆放',20)
d.rounded_rectangle((28,310,492,362),radius=5,fill='#282a27',outline='#6d6551');icon(24,42,324);t(78,326,'NPC交互',15);t(365,326,'Broker 行',13,'#adb7ac')
d.rounded_rectangle((28,382,492,433),radius=5,fill='#20292b',outline='#576360');icon(24,42,395);t(78,397,'NPC交互',15);t(354,397,'紧凑列表',13,'#adb7ac')
d.ellipse((600,306,820,526),fill='#253b34',outline='#857857',width=7);d.ellipse((609,315,811,517),outline='#111b1b',width=4);d.line((660,360,720,398,772,360),fill='#58735d',width=4);d.line((640,457,710,420,772,465),fill='#4b6858',width=5);d.ellipse((774,326,820,372),fill='#202728',outline='#b9a46d',width=3);icon(32,781,333);t(603,550,'小地图按钮 · 32px',15)
t(28,587,'生成位图按尺寸缩览，尚未做像素级修整或客户端验收。',14,'#a5b4b0');out.save(p/'stage5-preview.png')
