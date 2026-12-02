from PIL import Image, ImageDraw, ImageFont
from pathlib import Path
import math
p=Path(__file__).parent
S=12
font='C:/Windows/Fonts/msyh.ttc'
def make(i,size):
 im=Image.new('RGBA',(32*S,32*S)); d=ImageDraw.Draw(im)
 def poly(pts,fill): d.polygon([(round(x*S),round(y*S)) for x,y in pts],fill=fill)
 def line(pts,fill,w): d.line([(round(x*S),round(y*S)) for x,y in pts],fill=fill,width=int(w*S),joint='curve')
 # restrained shared badge
 poly([(16,1),(28.5,7.5),(28.5,24.5),(16,31),(3.5,24.5),(3.5,7.5)],'#8f999c')
 poly([(16,3.3),(26.4,8.9),(26.4,23.1),(16,28.7),(5.6,23.1),(5.6,8.9)],'#22292c')
 # Eight variations use large blocks on a 32px grid.
 variants=[(6,8,20,12,12,13,0),(7,7,24,11,13,12,0),(6,9,23,13,10,13,0),(8,7,24,12,12,12,-10),(6,8,21,12,13,12,10),(7,7,25,12,9,12,0),(7,8,24,13,14,13,0),(6,8,24,12,11,12,0)]
 x1,y1,x2,y2,hx,hy,angle=variants[i]
 if i==7:
  poly([(x1,y1+2),(x1+2,y1),(x2-2,y1),(x2,y1+2),(x2-2,y2),(x1+2,y2)],'#dfe4e3')
 elif i==5:
  poly([(x1,y1),(x2,y1),(x2-2,y2),(x1+2,y2)],'#dfe4e3')
 else: d.rounded_rectangle((x1*S,y1*S,x2*S,y2*S),radius=(2 if i in [1,3,6] else 0)*S,fill='#dfe4e3')
 # hand silhouette in light gray, black border to separate from target
 hand=[(0,4),(0,0),(0.4,-1.2),(1.6,-1.2),(2.2,0),(2.2,5),(3.5,3.8),(4.6,4),(5.5,5),(6.5,5),(8,6),(8.5,8),(8,11),(6.8,13),(2,13),(0.5,11),(-2,8),(-2,6),(-1,5)]
 # hand tip always contacts target bottom edge
 theta=math.radians(angle); cs=math.cos(theta); sn=math.sin(theta)
 pts=[(hx+x*cs-y*sn,hy+x*sn+y*cs) for x,y in hand]
 line(pts+[pts[0]],'#141a1c',1.6); poly(pts,'#b9c2c2')
 return im.resize((size,size),Image.Resampling.LANCZOS)
labels=['A  居中接触','B  宽选项 · 居中','C  左侧点选','D  斜向接触','E  反斜点选','F  宽选项 · 左侧','G  右侧点选','H  切角选项']
sheet=Image.new('RGB',(1200,830),'#11171b'); d=ImageDraw.Draw(sheet)
ft=ImageFont.truetype(font,27); fb=ImageFont.truetype(font,19); fs=ImageFont.truetype(font,13)
d.text((28,20),'YiboNPCInteract · 手形指针轮廓 A–H',font=ft,fill='#eff4f4')
d.text((28,64),'阶段 2 · 待确认  |  灰度大形状  |  框 / 选项 / 手形 = 3 个视觉块',font=fs,fill='#abb9b9')
for i,label in enumerate(labels):
 x=28+(i%4)*291; y=104+(i//4)*344
 d.rounded_rectangle((x,y,x+275,y+326),radius=9,fill='#1b2428',outline='#3c494b')
 d.text((x+14,y+12),label,font=fb,fill='#edf2f0')
 im=make(i,160); sheet.paste(im,(x+57,y+52),im)
 d.line((x+14,y+227,x+261,y+227),fill='#455153')
 for size,dx in [(32,16),(24,146)]:
  icon=make(i,size); icon.save(p/f'stage2-{chr(65+i)}-{size}-draft.png')
  d.text((x+dx,y+250),f'{size}px',font=fs,fill='#bbc8c8'); sheet.paste(icon,(x+dx+45,y+242),icon)
 d.text((x+14,y+292),'识别点：手指接触选项',font=fs,fill='#aab9b9')
d.text((28,803),'实尺寸为独立 24/32px 栅格化；放大图仅用于比较构图，尚非骨架或正式资源。',font=fs,fill='#aab9b9')
sheet.save(p/'stage2-preview.png')
