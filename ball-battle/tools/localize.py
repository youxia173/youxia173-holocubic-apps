"""Rebuild the localized PNGs on Windows with Pillow and the system CJK fonts."""
from pathlib import Path
import json,re,ctypes
from functools import lru_cache
from PIL import Image,ImageFont,ImageDraw
W=Path(__file__).parent
P=W.parent/'代码'
A=P/'assets'
bg='#0c1420'; white='#f1f6fc'; muted='#adbfd0'
acc=['#45cfc0','#ffa04f','#bd92ff']
catalog=json.loads((W/'fighters.json').read_text('utf8'))
portraits=Image.open(W/'portraits.png')
def tw(s):
 b=ctypes.create_unicode_buffer(len(s)*3+8)
 assert ctypes.windll.kernel32.LCMapStringEx('zh-TW',0x04000000,s,-1,b,len(b),None,None,0)
 return b.value.replace('裏','裡')
ui={
'zh':['小球大战','作者 · 游侠173','擂台赛','自由对战','小球图鉴','胜者留场','自选双方','查看技能','左右倾斜选择   ·   上倾进入','左侧角色','右侧角色','左倾换左方   ·   右倾换右方','上倾确认开战','左倾上一页   ·   右倾下一页   ·   下倾返回','胜者留场，下一位挑战者入场','上倾重赛   ·   下倾选角','平局','P1 获胜','P2 获胜','回合','加时'],
'en':['Ball Battle','By 游侠173','Arena','Free Battle','Field Guide','Winner stays','Pick a pair','77 fighters','Tilt left / right to browse  ·  Tilt up to open','Left fighter','Right fighter','Tilt left to change P1  ·  Tilt right to change P2','Tilt up to fight','Left: previous   ·   Right: next   ·   Down: back','Winner stays for the next challenger','Tilt up to replay  ·  Tilt down to pick','Draw','P1 wins','P2 wins','Round','Overtime'],
'ja':['ボールバトル','作者 · 游侠173','勝ち抜き戦','自由対戦','ボール図鑑','勝者が続投','選んで対戦','技を見る','左右に傾けて選択   ·   上で決定','左の選手','右の選手','左に傾けて左を変更   ·   右で右を変更','上に傾けて対戦','左で前へ   ·   右で次へ   ·   下で戻る','勝者が残り、次の挑戦者が登場','上で再戦   ·   下で選手選択','引き分け','P1 の勝利','P2 の勝利','ラウンド','延長']}
ui['tw']=[tw(s) for s in ui['zh']]
ui['tw'][1]='作者 · 游侠173'
@lru_cache(None)
def font(lang,n,bold=False):
 name={'zh':('msyh','msyhbd'),'tw':('msjh','msjhbd'),'en':('msyh','msyhbd'),'ja':('YuGothM','YuGothB')}[lang][int(bold)]
 return ImageFont.truetype('C:/Windows/Fonts/'+name+'.ttc',n)
def line(im,x,y,s,n=14,col=white,w=300,b=False,align='mm'):
 f=font(L,n,b)
 while f.getlength(s)>w and n>8:
  n-=1;f=font(L,n,b)
 assert f.getlength(s)<=w,(s,w)
 d=ImageDraw.Draw(im);box=d.textbbox((x,y),s,font=f,anchor=align)
 assert box[0]>=0 and box[1]>=0 and box[2]<=im.width and box[3]<=im.height,(s,box)
 d.text((x,y),s,font=f,fill=col,anchor=align)
def tile(size,s,n,col=white,background=bg,b=False):
 im=Image.new('RGB',size,background);line(im,size[0]//2,size[1]//2,s,n,col,size[0]-3,b);return im
def wrap(s,f,width):
 parts=re.findall(r'\S+\s*',s) if L=='en' else re.findall(r'[A-Za-z0-9.%]+|.',s)
 out=[];cur=''
 for p in parts:
  if cur and f.getlength((cur+p).rstrip())>width:out.append(cur.rstrip());cur=''
  cur+=p
 if cur:out.append(cur.rstrip())
 return out
for L,u in ui.items():
 D=A if L=='zh' else A/L
 D.mkdir(exist_ok=True)
 def save(im,n):im.save(D/(n+'.png'))
 for key,word in zip(('champ','streak'),{'zh':('擂主','连胜'),'tw':('擂主','連勝'),'ja':('王者','連勝'),'en':('Champ','wins')}[L]):
  badge=tile((50,23),word,17,'#ffda83',b=True)
  save(badge,key)
  raw=bytearray()
  for red,green,blue in badge.getdata():
   raw.extend((((red>>3)<<11)|((green>>2)<<5)|(blue>>3)).to_bytes(2,'little'))
  (D/(key+'.rgb')).write_bytes(raw)
 for i,mode in enumerate(('arena','free','guide')):
  im=Image.open(A/('menu_'+mode+'.png')).convert('RGB')
  d=ImageDraw.Draw(im)
  d.rectangle((0,0,319,55),fill=bg);line(im,160,20,u[0],25,b=True);line(im,160,44,u[1],12,muted)
  for j,(x,x1) in enumerate([(13,107),(113,207),(213,307)]):
   col=im.getpixel((x+5,106));d.rectangle((x+4,108,x1-4,166),fill=col)
   line(im,(x+x1)//2,124,u[2+j],17,w=86,b=True);line(im,(x+x1)//2,151,u[5+j],12,acc[j],85)
  d.rectangle((0,190,319,239),fill=bg);line(im,160,211,u[8],14,muted);save(im,'menu_'+mode)
 if L!='zh':
  im=Image.new('RGB',(320,240),bg);line(im,160,22,u[0],23,b=True)
  for x,i in [(80,9),(239,10)]:line(im,x,46,('P1  ' if i==9 else 'P2  ')+u[i],13,muted,150)
  line(im,160,196,u[11],14);ImageDraw.Draw(im).rounded_rectangle((65,209,255,235),7,fill='#254358')
  line(im,160,222,u[12],16,b=True);save(im,'select')
 for key,idx,sz,n in [('next',14,(226,22),14),('result',15,(226,22),14),('draw',16,(226,22),18),('p1win',17,(226,22),18),('p2win',18,(226,22),18),('round',19,(49,14),11),('ot',20,(58,14),11)]:
  save(tile(sz,u[idx],n,background='#192937' if key in ('draw','p1win','p2win') else bg),key)
 if L=='zh':continue
 for i,entry in enumerate(catalog,1):
  r=entry["zh"]
  if L=='en':item=entry['en'];name,tag,rules=item['name'],item['tagline'],item['rules']
  elif L=='ja':item=entry['ja'];name,tag,rules=item['name'],item['tagline'],[item['description']]
  else:name,tag,rules=tw(r['name']),tw(r['tagline']),[tw(s) for s in r['rules']]
  if L=='tw' and i==1:name='電纜球'
  assert all('undefined' not in s and '{{' not in s for s in rules)
  px=(i-1)%7*117;py=(i-1)//7*54
  art=portraits.crop((px,py,px+117,py+54))
  save(tile((98,20),name,15,b=True),'name'+str(i))
  card=Image.new('RGB',(135,121),bg);d=ImageDraw.Draw(card);d.rounded_rectangle((0,0,134,120),10,fill='#172638',outline='#384c62',width=2)
  card.paste(art,(9,5),art);line(card,67,72,name,18,w=125,b=True)
  for n in range(13,8,-1):
   lines=wrap(tag,font(L,n),124)
   if len(lines)<=2:break
  for j,s in enumerate(lines):line(card,67,96+j*13-(len(lines)-1)*5,s,n,muted,125)
  save(card,'card'+str(i))
  im=Image.new('RGB',(320,240),bg);d=ImageDraw.Draw(im)
  line(im,11,13,u[4],13,muted,160,align='lm');line(im,307,13,f'{i} / 77',13,muted,100,align='rm')
  im.paste(art,(3,23),art);line(im,128,39,name,19,white,180,True,'lm')
  for n in range(14,8,-1):
   tl=wrap(tag,font(L,n),178)
   if len(tl)<=2:break
  for j,s in enumerate(tl):line(im,128,60+j*14,s,n,muted,180,align='lm')
  d.line((12,84,307,84),fill='#354c61')
  for n in range(16,8,-1):
   lines=[s for rule in rules for s in wrap(rule,font(L,n),297)]
   if len(lines)*(n+2)<=125:break
  assert len(lines)*(n+2)<=125,(L,i,lines)
  for j,s in enumerate(lines):line(im,11,94+j*(n+2),s,n,w=300,align='lm')
  line(im,160,226,u[13],13,muted);save(im,'guide'+str(i))
for f in A.rglob('name*.png'):
 im=Image.open(f).convert('RGBA')
 bg=im.getpixel((0,0))
 if bg[3]==0:continue
 im.putalpha(Image.frombytes('L',im.size,bytes(0 if px==bg else 255 for px in im.getdata())))
 im.save(f)

