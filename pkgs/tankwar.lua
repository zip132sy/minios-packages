-- tankwar 1.5 (minified to save space)
local realG=fd("gpu")
if not realG then return end
local W0,H0=realG.getResolution()
local g
local qm=false
local function TR(en,zh,...)
local s=LANG=="zh"and zh or en
if select("#",...)>0 then return string.format(s,...)end
return s
end
local function cut(s,n)
if CUTW then return CUTW(s,n)end
return tostring(s or""):sub(1,n)
end
local function qbe(s)
if STRW then return STRW(s)end
return#tostring(s or"")
end
local function clr()
if UI and UI.clear then UI.clear()else L()end
end
local function bg(c)if g and g.setBackground then g.setBackground(c)end end
local function fg(c)if g and g.setForeground then g.setForeground(c)end end
local function chof(c)
if c and c>=32 and c<127 then return string.char(c):lower()end
return""
end
local qdn={
[0x1E]=97,[0x30]=98,[0x2E]=99,[0x20]=100,[0x12]=101,[0x21]=102,[0x22]=103,[0x23]=104,
[0x17]=105,[0x24]=106,[0x25]=107,[0x26]=108,[0x32]=109,[0x31]=110,[0x18]=111,[0x19]=112,
[0x10]=113,[0x13]=114,[0x1F]=115,[0x14]=116,[0x16]=117,[0x2F]=118,[0x11]=119,[0x2D]=120,
[0x15]=121,[0x2C]=122,
[0x02]=49,[0x03]=50,[0x04]=51,[0x05]=52,[0x06]=53,[0x07]=54,[0x08]=55,[0x09]=56,[0x0A]=57,[0x0B]=48,
[0x39]=32,
}
local function pk(t)
local ev,_,c,k=computer.pullSignal(t)
while ev and ev~="key_down"do ev,_,c,k=computer.pullSignal(t)end
if(not c or c==0)and k then c=qdn[k]or c end
return c,k
end
local qak=0.05
local qai=0.10
local qbf=0.28
local qbb={0,0,-1,1}
local qbc={-1,1,0,0}
local DIR_CH={"^","v","<",">"}
local REV={2,1,4,3}
local qcg={
scout={tag="s",move=0.17,shoot=1.25,hp=1,score=100,target="random",
col={0xE67E22,0x1A0E03}},
hunter={tag="h",move=0.22,shoot=1.05,hp=1,score=200,target="player",
col={0xE74C3C,0xFFFFFF}},
sniper={tag="n",move=0.24,shoot=0.75,hp=1,score=250,target="player",
col={0x3498DB,0xFFFFFF}},
heavy={tag="H",move=0.30,shoot=1.45,hp=2,score=300,target="base",
col={0x9B59B6,0xFFFFFF}},
}
local qaw={
{total=6,maxActive=3,spawnEvery=2.2},
{total=8,maxActive=3,spawnEvery=1.9},
{total=10,maxActive=3,spawnEvery=1.6},
}
local qi={"easy","normal","hard"}
local qci={
easy={en="Easy",zh="简单"},
normal={en="Normal",zh="普通"},
hard={en="Hard",zh="困难"},
}
local qg={"campaign","endless","defense","blitz"}
local qct={
campaign={en="Campaign",zh="战役",
descEn="3 levels: destroy all enemy tanks and protect HQ",descZh="3 关闯关：消灭全部敌人并守护基地",
diffs={
easy={lives=4,totals={5,7,9},speed=0.90,shoot=1.25,maxActive=3,wall=4,spawn=1.10},
normal={lives=3,totals={6,8,10},speed=1.00,shoot=1.00,maxActive=3,wall=3,spawn=1.00},
hard={lives=2,totals={8,10,12},speed=1.08,shoot=0.80,maxActive=4,wall=2,spawn=0.90},
}},
endless={en="Endless",zh="无尽",
descEn="Endless waves: survive as long as you can for high score",descZh="无尽波次：尽可能存活，挑战最高分",
diffs={
easy={lives=4,base=4,inc=2,speed=0.88,shoot=1.25,maxActive=3,wall=4,spawn=1.10},
normal={lives=3,base=5,inc=2,speed=1.00,shoot=1.00,maxActive=4,wall=3,spawn=1.00},
hard={lives=2,base=6,inc=2,speed=1.12,shoot=0.75,maxActive=5,wall=2,spawn=0.85},
}},
defense={en="Defense",zh="守卫",
descEn="Hold the HQ for several waves: enemies ignore you and rush the base",descZh="守护基地数波：敌人无视玩家直扑基地",
diffs={
easy={lives=3,waves=4,base=4,inc=2,speed=0.90,shoot=1.20,maxActive=2,wall=4,spawn=1.15},
normal={lives=2,waves=5,base=5,inc=2,speed=1.00,shoot=1.00,maxActive=3,wall=3,spawn=1.00},
hard={lives=2,waves=6,base=6,inc=2,speed=1.10,shoot=0.78,maxActive=4,wall=2,spawn=0.85},
}},
blitz={en="Blitz",zh="限时",
descEn="3 levels with countdown: wipe out enemies before time runs out",descZh="3 关倒计时：在时间耗尽前清光敌人",
diffs={
easy={lives=3,totals={5,7,9},time={45,45,50},speed=1.05,shoot=1.00,maxActive=3,wall=3,spawn=0.80},
normal={lives=2,totals={6,8,10},time={35,35,40},speed=1.18,shoot=0.82,maxActive=4,wall=2,spawn=0.68},
hard={lives=1,totals={7,9,11},time={28,28,32},speed=1.28,shoot=0.62,maxActive=5,wall=1,spawn=0.58},
}},
}
local qbd={"shield","life","bomb","freeze","repair","power"}
local qcf={shield="()",life="++",bomb="!!",freeze="ZZ",repair="WW",power="^^"}
local qb={
shield={"shield","护盾"},life={"life","生命"},bomb={"bomb","炸弹"},
freeze={"freeze","冰冻"},repair={"repair","修墙"},power={"power","火力"},
}
local qch={{-1,0},{1,0},{0,-1},{-1,-1},{1,-1}}
local qaf,qw,ox,oy,qcn,qbo,qde,qcp,qcq,qco,qy,qdo
local map,bhp,hqX,hqY,qz,qax,qs
local qa,qd,qf,qj,qc
local qt,qan,qbi,qam,qad,qq,msg,qdd
local qaa,qbh,qcm
local qao="campaign"
local qr="normal"
local qe=false
local qx=0
local ql
local qo={over=false,win=false,reason=""}
local qdf
local qdg=0
local qn
local function now()
if computer and computer.uptime then return computer.uptime()end
qdg=qdg+qak
return qdg
end
local function qk(s,t)
msg=s or""
qdd=t or 2.0
end
local function qh(x,y)
return x>=1 and x<=qaf and y>=1 and y<=qw
end
local function qbm(x,y,hp)
if qh(x,y)then
map[y][x]=1
bhp[y][x]=hp or 2
end
end
local function qbz()
return qct[qao]or qct.campaign
end
local function cur()
local m=qbz()
return(m.diffs or{})[qr]or m.diffs.normal
end
local function qcw()
local d=qbz()
return LANG=="zh"and d.zh or d.en
end
local function qcx()
local d=qci[qr]or qci.normal
return LANG=="zh"and d.zh or d.en
end
local function qab()return qao=="endless"or qao=="defense"end
local function qp()return qao=="defense"end
local function qbg()return qao=="blitz"end
local function qdi()
local ok,d=pcall(R,"/tankwar.cfg")
if not ok or type(d)~="string"then return end
local ff=d:match("friendly_fire%s*=%s*(%d)")
if ff then qe=(ff=="1")end
local m=d:match("mode%s*=%s*([%w_]+)")
if m and qct[m]then qao=m end
local df=d:match("difficulty%s*=%s*([%w_]+)")
if df and qci[df]then qr=df end
end
local function qcs()
pcall(V,"/tankwar.cfg","friendly_fire="..(qe and"1"or"0")..
"\nmode="..tostring(qao).."\ndifficulty="..tostring(qr).."\n")
end
local function qbl(n)
qan=qan+n
if qan>qbi then qbi=qan end
end
local function qdc()
qbi=qbi or 0
local ok,d=pcall(R,"/tankwar.hs")
if ok and type(d)=="string"then
local n=tonumber((d:match("^%s*(%-?%d+)")or""))
if n and n>0 then qbi=math.floor(n)end
end
end
local function qaq()
pcall(V,"/tankwar.hs",tostring(qbi or 0).."\n")
end
local function qdl()
qy=(W0>=76)and 15 or 0
local maxInner=W0-2-(qy>0 and(qy+1)or 0)
qaf=math.min(31,math.max(11,math.floor(maxInner/2)))
qw=math.min(19,math.max(8,H0-5))
if W0<40 or H0<14 then return false end
qcn=qaf*2+2
local groupW=qcn+(qy>0 and(qy+1)or 0)
ox=math.max(1,math.floor((W0-groupW)/2)+1)
local twoHints=(qw+6<=H0)
local totalH=qw+(twoHints and 6 or 5)
local topY=math.max(1,math.floor((H0-totalH)/2)+1)
qdo=topY
qbo=topY+1
oy=topY+2
qde=oy+qw+1
qcp=qde+1
qcq=twoHints and(qde+2)or nil
if qy>0 then
qco=ox+qcn+1
if qco+qy-1>W0 then qy=0 end
end
qdf={}
for y=1,qw do
qdf[y]={}
for x=1,qaf do qdf[y][x]={"  ",0,0xFFFFFF}end
end
return true
end
local function qdm(lv)
map,bhp={},{}
for y=1,qw do
map[y],bhp[y]={},{}
for x=1,qaf do map[y][x],bhp[y][x]=0,0 end
end
hqX=math.floor((qaf+1)/2)
hqY=qw
qz=math.max(2,hqX-4)
qax=qw
qs={
{x=3,y=1},
{x=hqX,y=1},
{x=math.max(4,qaf-2),y=1},
}
local qv={}
local function reserve(cx,cy,r)
for yy=cy-r,cy+r do
if yy>=1 and yy<=qw then
qv[yy]=qv[yy]or{}
for xx=cx-r,cx+r do
if xx>=1 and xx<=qaf then qv[yy][xx]=true end
end
end
end
end
reserve(hqX,hqY,2)
reserve(qz,qax,1)
for _,sp in ipairs(qs)do reserve(sp.x,1,1)end
for by=2,qw-1,3 do
for bx=2,qaf-1,3 do
if math.random()<0.78 then
local w=math.random(1,2)
local h=math.random(1,2)
local water=(lv>=2)and math.random()<(0.12+(lv-2)*0.04)
for yy=by,math.min(qw-1,by+h-1)do
for xx=bx,math.min(qaf-1,bx+w-1)do
if not(qv[yy]and qv[yy][xx])then
if water then
map[yy][xx]=4
bhp[yy][xx]=0
else
qbm(xx,yy,2)
end
end
end
end
if not water and math.random()<0.14+(lv-1)*0.04 then
local sx,sy=bx,by
if not(qv[sy]and qv[sy][sx])then map[sy][sx]=2 end
end
end
end
end
for dx=-1,1 do
if qh(qz+dx,qw)then map[qw][qz+dx]=0 end
for _,sp in ipairs(qs)do
if qh(sp.x+dx,1)then map[1][sp.x+dx]=0 end
end
end
if qh(qz,qw-1)then map[qw-1][qz]=0 end
for _,sp in ipairs(qs)do
if qh(sp.x,2)then map[2][sp.x]=0 end
end
map[hqY][hqX]=3
local qcr=cur().wall or 3
for _,d in ipairs(qch)do
qbm(hqX+d[1],hqY+d[2],qcr)
end
end
local function qca(x,y,ignore)
if qa and qa.alive and qa~=ignore and qa.x==x and qa.y==y then
return qa
end
for _,e in ipairs(qd or{})do
if e~=ignore and e.x==x and e.y==y then return e end
end
return nil
end
local function qu(x,y,tank)
if not qh(x,y)then return false end
if map[y][x]~=0 then return false end
if qca(x,y,tank)then return false end
return true
end
local function qar(owner)
local n=0
for _,b in ipairs(qf or{})do
if b.owner==owner then n=n+1 end
end
return n
end
local function qbn(tank,owner)
if not qf then qf={}end
local power=(owner=="p")and(qa.power or 0)or 0
qf[#qf+1]={
x=tank.x,y=tank.y,dir=tank.dir,owner=owner,
power=power,speed=(owner=="p"and power>=1)and 2 or 1,
}
end
local function qas(reason)
if qo.over or qo.win then return end
qo.over=true
qo.reason=reason
qaa=false
qaq()
end
local function qae(lv)
qt=lv
qdm(lv)
qd={}
qf={}
qj={}
qc={}
qx=0
local dc=cur()
if qab()then
qad=(dc.base or 4)+(lv-1)*(dc.inc or 2)
else
qad=dc.totals and dc.totals[lv]or(qaw[lv]and qaw[lv].total or 8)
end
ql=qbg()and(dc.time and dc.time[lv]or 35)or nil
qq=0.35
qa={
x=qz,y=qax,dir=1,alive=true,power=0,shield=0,
invuln=1.4,moveCd=0,shootCd=0,queued=false,respawnT=0,
}
if qp()then
qk(TR("Wave %d/%d - defend the HQ!","第 %d/%d 波 - 守住基地!",lv,dc.waves or 5),2.5)
elseif qab()then
qk(TR("Wave %d - survive!","第 %d 波 - 活下去!",lv),2.5)
else
qk(TR("Level %d - clear all enemy tanks!","第 %d 关 - 消灭所有敌人!",lv))
end
end
local function qbw()
qan=0
qam=cur().lives
qo.over,qo.win,qo.reason=false,false,""
qaa=false
qae(1)
end
local function qav()
if map[qax][qz]~=0 or qca(qz,qax,qa)then
qa.respawnT=0.2
return
end
qa.x,qa.y=qz,qax
qa.dir=1
qa.alive=true
qa.invuln=1.6
qa.moveCd,qa.shootCd,qa.queued=0,0,false
qk(TR("Respawned!","已重生!"))
end
local function qcv()
if not qa.alive or qa.invuln>0 or(qa.shield or 0)>0 then return end
qn(qa.x,qa.y,true)
qam=qam-1
qa.alive=false
if qam<=0 then
qas(TR("Your tank was destroyed!","你的坦克被摧毁了!"))
else
qa.respawnT=1.2
qk(TR("Tank destroyed! Respawning...","坦克被击毁! 正在重生..."))
end
end
local function qcc(e)
for i=1,#qd do
if qd[i]==e then
table.remove(qd,i)
return
end
end
end
local function qdh(x,y)
for _,e in ipairs(qd)do
if e.x==x and e.y==y then return e end
end
return nil
end
function qn(x,y,big)
if not qc then qc={}end
qc[#qc+1]={x=x,y=y,t=big and 0.30 or 0.20}
if#qc>16 then table.remove(qc,1)end
end
local function qck()
if qj and#qj>0 then return false end
local qbp=qbd[math.random(#qbd)]
for _=1,80 do
local x,y=math.random(1,qaf),math.random(1,qw)
if map[y][x]==0 and not qca(x,y,nil)then
qj=qj or{}
qj[#qj+1]={x=x,y=y,kind=qbp,ttl=14}
return true
end
end
return false
end
local function qcj(qbp)
if qbp=="shield"then
qa.shield=8
qk(TR("Shield +8s!","护盾 +8秒!"))
elseif qbp=="life"then
qam=math.min(9,qam+1)
qk(TR("Extra life +1!","生命 +1!"))
elseif qbp=="bomb"then
if#qd>0 then
for _,e in ipairs(qd)do
qn(e.x,e.y,true)
qbl(e.type.score)
end
qd={}
qk(TR("Bomb! All enemies destroyed","炸弹! 全部敌人已消灭"))
else
qk(TR("Bomb! No enemies","炸弹! 场上没有敌人"))
end
elseif qbp=="freeze"then
qx=4
qk(TR("Enemies frozen 4s!","敌人冰冻 4秒!"))
elseif qbp=="repair"then
local qcr=cur().wall or 3
map[hqY][hqX]=3
for _,d in ipairs(qch)do
local x,y=hqX+d[1],hqY+d[2]
if not qca(x,y,nil)then qbm(x,y,qcr)end
end
qk(TR("HQ walls repaired!","基地围墙已修复!"))
elseif qbp=="power"then
qa.power=math.min(2,(qa.power or 0)+1)
qk(TR("Firepower Lv%d!","火力升级到 Lv%d!",qa.power))
end
qn(qa.x,qa.y,false)
end
local function qcb(e)
e.hp=e.hp-1
if e.hp<=0 then
qcc(e)
qn(e.x,e.y,true)
qbl(e.type.score)
local gotBonus=qck()
if gotBonus then
qk(TR("Enemy destroyed! +%d  Bonus!","击毁敌方坦克! +%d  出现奖励!",e.type.score))
else
qk(TR("Enemy destroyed! +%d","击毁敌方坦克! +%d",e.type.score))
end
else
qk(TR("Heavy tank armor hit!","重装坦克装甲受损!"))
end
end
local function qat(b)
local nx,ny=b.x+qbb[b.dir],b.y+qbc[b.dir]
if not qh(nx,ny)then return true end
b.x,b.y=nx,ny
local cell=map[ny][nx]
if cell==1 then
bhp[ny][nx]=(bhp[ny][nx]or 1)-1
if bhp[ny][nx]<=0 then
map[ny][nx]=0
bhp[ny][nx]=0
end
return true
elseif cell==2 then
if b.owner=="p"and(b.power or 0)>=2 then
map[ny][nx]=0
bhp[ny][nx]=0
end
return true
elseif cell==3 then
if b.owner=="p"and not qe then
qk(TR("Friendly fire is off: HQ is safe!","友伤已关闭: 基地安全!"),0.9)
return true
end
if b.owner=="p"then
qas(TR("HQ destroyed by friendly fire!","基地被自己的炮火摧毁了!"))
else
qas(TR("HQ destroyed!","基地被摧毁!"))
end
return true
end
if b.owner=="p"then
local e=qdh(nx,ny)
if e then
if(e.invuln or 0)<=0 then
qcb(e)
end
return true
end
elseif qa.alive and qa.x==nx and qa.y==ny then
if qa.invuln<=0 and(qa.shield or 0)<=0 then qcv()end
return true
end
return false
end
local function qbq()
local dead={}
for i=1,#qf do
local b=qf[i]
local steps=math.max(1,b.speed or 1)
local gone=false
for _=1,steps do
if qat(b)then
gone=true
break
end
if qo.over then
gone=true
break
end
end
if gone then dead[i]=true end
end
for i=1,#qf do
if not dead[i]then
for j=i+1,#qf do
if not dead[j]then
local a,b=qf[i],qf[j]
if a.owner~=b.owner and a.x==b.x and a.y==b.y then
dead[i],dead[j]=true,true
end
end
end
end
end
local keep={}
for i=1,#qf do
if not dead[i]then keep[#keep+1]=qf[i]end
end
qf=keep
end
local function qbs(lv)
local r=math.random()
if lv==1 then
if r<0.42 then return"scout"elseif r<0.75 then return"hunter"elseif r<0.88 then return"sniper"else return"heavy"end
elseif lv==2 then
if r<0.30 then return"scout"elseif r<0.62 then return"hunter"elseif r<0.80 then return"sniper"else return"heavy"end
end
if r<0.20 then return"scout"elseif r<0.50 then return"hunter"elseif r<0.72 then return"sniper"else return"heavy"end
end
local function qbr()
local order={1,2,3}
for i=#order,2,-1 do
local j=math.random(i)
order[i],order[j]=order[j],order[i]
end
for _,idx in ipairs(order)do
local sp=qs[idx]
if sp and qu(sp.x,sp.y,nil)then
local qbp=qbs(qt)
local qay=qcg[qbp]
qd[#qd+1]={
kind=qbp,type=qay,x=sp.x,y=sp.y,dir=2,
hp=qay.hp,maxhp=qay.hp,invuln=0.6,
moveT=math.random()*0.15,shootCd=0.7+math.random()*1.2,
}
return true
end
end
return false
end
local function qcd()
if qad<=0 then return end
local mc=cur()
local maxActive=math.min(mc.maxActive or 3,5)
if qaf<24 then maxActive=math.min(maxActive,2)end
if#qd>=maxActive then return end
qq=qq-qak
if qq>0 then return end
local every
if qab()then
every=math.max(0.75,2.0-(qt-1)*0.10)
else
every=(qaw[qt]and qaw[qt].spawnEvery)or 1.6
end
if qbr()then
qad=qad-1
qq=every*(mc.spawn or 1)
else
qq=0.3
end
end
local function qal(e,force)
if e.shootCd>0 then return false end
local qay=e.type
local tgt=qp()and"base"or qay.target
local want=force and true or false
if not want then
local tx,ty
if tgt=="player"and qa.alive then
tx,ty=qa.x,qa.y
elseif tgt=="base"or tgt=="player"then
tx,ty=hqX,hqY
end
if tx then
if tx==e.x and((ty>e.y and e.dir==2)or(ty<e.y and e.dir==1))then
want=true
elseif ty==e.y and((tx>e.x and e.dir==4)or(tx<e.x and e.dir==3))then
want=true
end
end
if not want then
local nx,ny=e.x+qbb[e.dir],e.y+qbc[e.dir]
local ahead=qh(nx,ny)and map[ny][nx]or 0
if ahead==3 then want=true
elseif ahead==1 then want=math.random()<0.055
else want=math.random()<0.015 end
end
end
if want and qar("e")<6 then
qbn(e,"e")
e.shootCd=qay.shoot*cur().shoot*(0.8+math.random()*0.4)
return true
end
return false
end
local function qce(e)
local qay=e.type
local tgt=qp()and"base"or qay.target
if e.invuln and e.invuln>0 then e.invuln=e.invuln-qak end
if e.shootCd>0 then e.shootCd=e.shootCd-qak end
if e.moveT>0 then e.moveT=e.moveT-qak end
if e.moveT<=0 then
local levelSpeed=1-math.min(qt-1,8)*0.07
e.moveT=math.max(0.07,qay.move*levelSpeed*(0.85+math.random()*0.3)/cur().speed)
local function passable(d)
return qu(e.x+qbb[d],e.y+qbc[d],e)
end
if passable(e.dir)and math.random()>(tgt=="random"and 0.38 or 0.18)then
e.x,e.y=e.x+qbb[e.dir],e.y+qbc[e.dir]
else
local pref
local tx,ty
if tgt=="player"and qa.alive then
tx,ty=qa.x,qa.y
elseif tgt=="base"or tgt=="player"then
tx,ty=hqX,hqY
end
if tx then
local dx,dy=tx-e.x,ty-e.y
local qag={}
if math.abs(dx)>=math.abs(dy)then
if dx>0 then qag[#qag+1]=4 elseif dx<0 then qag[#qag+1]=3 end
if dy>0 then qag[#qag+1]=2 elseif dy<0 then qag[#qag+1]=1 end
else
if dy>0 then qag[#qag+1]=2 elseif dy<0 then qag[#qag+1]=1 end
if dx>0 then qag[#qag+1]=4 elseif dx<0 then qag[#qag+1]=3 end
end
for _,d in ipairs(qag)do
if d~=REV[e.dir]and passable(d)then pref=d break end
end
end
local dirs={1,2,3,4}
for i=#dirs,2,-1 do
local j=math.random(i)
dirs[i],dirs[j]=dirs[j],dirs[i]
end
local qac=pref
if not qac then
for _,d in ipairs(dirs)do
if passable(d)then qac=d break end
end
end
if qac then
e.dir=qac
e.x,e.y=e.x+qbb[qac],e.y+qbc[qac]
else
local aheadX,aheadY=e.x+qbb[e.dir],e.y+qbc[e.dir]
if qh(aheadX,aheadY)and map[aheadY][aheadX]==1 then
qal(e,true)
end
e.dir=dirs[1]
e.moveT=0.12
end
end
end
qal(e)
end
local function qcl()
if qo.over or qo.win then return end
if qbg()and ql then
qbl(math.floor(ql)*10)
end
if qab()then
qae(qt+1)
elseif qp()then
if qt>=(cur().waves or 5)then
qo.win=true
qaa=false
qaq()
else
qae(qt+1)
end
elseif qt>=#qaw then
qo.win=true
qaa=false
qaq()
else
qae(qt+1)
end
end
local function qbt()
if not qj then return end
for i=#qj,1,-1 do
local bo=qj[i]
bo.ttl=bo.ttl-qak
if bo.ttl<=0 then
table.remove(qj,i)
elseif qa.alive and qa.x==bo.x and qa.y==bo.y then
qcj(bo.kind)
table.remove(qj,i)
end
end
end
local function qau()
if not qc then return end
for i=#qc,1,-1 do
local ex=qc[i]
ex.t=ex.t-qak
if ex.t<=0 then table.remove(qc,i)end
end
end
local function tick()
qau()
if ql and not qo.over and not qo.win then
ql=ql-qak
if ql<=0 then
ql=0
qas(TR("Time up!","时间到!"))
return
end
end
if qx>0 then qx=qx-qak end
if qa.alive then
if qa.invuln>0 then qa.invuln=qa.invuln-qak end
if(qa.shield or 0)>0 then qa.shield=qa.shield-qak end
if qa.shootCd>0 then qa.shootCd=qa.shootCd-qak end
if qa.moveCd>0 then qa.moveCd=qa.moveCd-qak end
if qa.queued and qa.moveCd<=0 then
qa.queued=false
local nx,ny=qa.x+qbb[qa.dir],qa.y+qbc[qa.dir]
if qu(nx,ny,qa)then
qa.x,qa.y=nx,ny
qa.moveCd=qai
end
end
else
if qa.respawnT>0 then
qa.respawnT=qa.respawnT-qak
if qa.respawnT<=0 then qav()end
end
end
qbt()
if qo.over then return end
qbq()
if qo.over then return end
qcd()
if qx<=0 then
for i=#qd,1,-1 do
local e=qd[i]
if e then qce(e)end
end
end
if qo.over then return end
if qdd>0 then qdd=qdd-qak end
if qad==0 and#qd==0 then qcl()end
end
local function qbj()
if qp()then return TR("Defend the HQ for all waves!","守住基地直到击退所有波次!")end
if qab()then return TR("Survive as long as possible!","尽可能存活更久!")end
if qbg()then return TR("Clear all enemies before time runs out!","在时间耗尽前消灭所有敌人!")end
return TR("Destroy all enemy tanks and protect HQ!","消灭所有敌方坦克并保护基地!")
end
local function qap(b,f)
if qm then return 0,0xFFFFFF end
return b,f
end
local function qaj(x,y,txt,b,f)
local c=qdf[y][x]
c[1],c[2],c[3]=txt,b,f
end
local function qah(lines)
local bw=qaf*2
local cy=oy+math.floor(qw/2)-math.floor((#lines-1)/2)
for i,line in ipairs(lines)do
local txt=cut(line,math.max(1,bw-4))
local pad=bw-qbe(txt)-4
if pad<0 then pad=0 end
local left=math.floor(pad/2)
local body=string.rep(" ",2+left)..txt..string.rep(" ",pad-left+2)
bg(0xFFFFFF)fg(0)
g.set(ox+1,cy+i-1,cut(body,bw))
end
bg(0)fg(0xFFFFFF)
end
local function draw(nowT)
bg(0)fg(0xFFFFFF)
g.fill(1,1,W0,H0," ")
local qba=qad+#qd
local wl=qcw()
local mdl=qcx()
local qdj=qp()and(cur().waves or 5)or#qaw
local qcu
if qao=="endless"then
qcu=TR("WAVE %d","波%d",qt)
else
qcu=TR("LV %d/%d","关%d/%d",qt,qdj)
end
local qdk=(qbg()and ql)and TR("  TIME %ds","  时间 %ds",math.ceil(ql))or""
local hud
if W0>=76 then
hud=TR(" TANK WAR [%s/%s]  %s  LIVES %d  ENEMIES %d  SCORE %d  BEST %d%s",
" 坦克大战 [%s/%s]  %s  命%d  敌%d  分%d  最高%d%s",
wl,mdl,qcu,math.max(0,qam),qba,qan,qbi,qdk)
else
hud=TR(" TANK [%s/%s] %s L%d E%d S%d B%d%s",
" 坦克 [%s/%s] %s 命%d 敌%d 分%d 高%d%s",
wl,mdl,qcu,math.max(0,qam),qba,qan,qbi,qdk)
end
bg(0)
fg(qm and 0xFFFFFF or 0xFFD166)
g.set(ox,qdo,cut(hud,math.max(1,W0-ox+1)))
if qy>0 then
local qaz
if qao=="endless"then
qaz=TR("Wave %d %s","波 %d %s",qt,wl)
else
qaz=TR("Lv %d/%d %s","关%d/%d %s",qt,qdj,wl)
end
local lines={
TR("== STATUS ==","== 状态 =="),
qaz,
TR("Lives %d","命 %d",math.max(0,qam)),
TR("Enemy %d","敌 %d",qba),
TR("Score %d","分 %d",qan),
TR("== LEGEND ==","== 图例 =="),
"@^   "..TR("you","玩家"),
"s^   "..TR("scout","侦察"),
"h^   "..TR("hunter","猎手"),
"n^   "..TR("sniper","狙击"),
"H^   "..TR("heavy","重装"),
"*    "..TR("shot","子弹"),
"##   "..TR("brick","砖墙"),
"[]   "..TR("steel","钢墙"),
"~~   "..TR("water","水"),
"HQ   "..TR("base","基地"),
"()   "..TR(qb.shield[1],qb.shield[2]),
"++   "..TR(qb.life[1],qb.life[2]),
"!!   "..TR(qb.bomb[1],qb.bomb[2]),
"ZZ   "..TR(qb.freeze[1],qb.freeze[2]),
"WW   "..TR(qb.repair[1],qb.repair[2]),
"^^   "..TR(qb.power[1],qb.power[2]),
}
bg(0)fg(qm and 0xFFFFFF or 0x9CDCFE)
for i=1,#lines do
local y=qbo+i-1
if y<=qde then g.set(qco,y,cut(lines[i],qy))end
end
end
local lineColor=qm and 0xFFFFFF or 0x5C9CFF
bg(0)fg(lineColor)
local hline="+"..string.rep("-",qaf*2).."+"
g.set(ox,qbo,hline)
g.set(ox,oy+qw,hline)
for y=oy,oy+qw-1 do
g.set(ox,y,"|")
g.set(ox+qaf*2+1,y,"|")
end
for y=1,qw do
for x=1,qaf do
local c=map[y][x]
local txt,b,f
if c==1 then
txt=((bhp[y][x]or 1)<=1)and"#."or"##"
b,f=qap(0x7A3B1E,0xF2C18B)
elseif c==2 then
txt="[]"
b,f=qap(0x6E7781,0xF0F4F8)
elseif c==3 then
txt="HQ"
b,f=qap(0xC9A227,0x1B1400)
elseif c==4 then
txt="~~"
b,f=qap(0x1B4F72,0x85C1E9)
else
txt="  "
b,f=qap(0x0E1620,0x0E1620)
end
qaj(x,y,txt,b,f)
end
end
if qa.alive and not(qa.invuln>0 and math.floor(nowT*12)%2==0)then
local b,f=qap(0x2ECC71,0x06130B)
local tag=((qa.shield or 0)>0)and"S"or"@"
qaj(qa.x,qa.y,tag..DIR_CH[qa.dir],b,f)
end
for _,e in ipairs(qd)do
if not((e.invuln or 0)>0 and math.floor(nowT*14)%2==0)then
local b,f=qap(e.type.col[1],e.type.col[2])
qaj(e.x,e.y,e.type.tag..DIR_CH[e.dir],b,f)
end
end
for _,bo in ipairs(qj or{})do
if bo.ttl>0 and qh(bo.x,bo.y)then
local bb,bf
if qm then bb,bf=0xFFFFFF,0 else bb,bf=0xFFD166,0x1A1406 end
qaj(bo.x,bo.y,qcf[bo.kind]or"??",bb,bf)
end
end
for _,b in ipairs(qf)do
if qh(b.x,b.y)then
local bb,bf
if b.owner=="p"then
bb,bf=qap(0x0E1620,0x7FE7C4)
else
bb,bf=qap(0x0E1620,0xFF6B6B)
end
qaj(b.x,b.y," *",bb,bf)
end
end
for _,ex in ipairs(qc or{})do
if qh(ex.x,ex.y)then
local bb,bf
if qm then bb,bf=0xFFFFFF,0 else bb,bf=0xFF8C42,0x1A0E03 end
local glyph=ex.t>0.13 and"**"or"()"
qaj(ex.x,ex.y,glyph,bb,bf)
end
end
for y=1,qw do
local sy=oy+y-1
for x=1,qaf do
local c=qdf[y][x]
bg(c[2])fg(c[3])
g.set(ox+1+(x-1)*2,sy,c[1])
end
end
bg(0)fg(0xFFFFFF)
local function statusText()
local parts={}
if qa and qa.alive then
if(qa.shield or 0)>0 then
parts[#parts+1]=TR("Shield %ds","护盾 %ds",math.ceil(qa.shield))
end
if(qa.power or 0)>0 then
parts[#parts+1]=TR("Power Lv%d","火力 Lv%d",qa.power)
end
end
if qx>0 then
parts[#parts+1]=TR("Freeze %ds","冰冻 %ds",math.ceil(qx))
end
if#parts>0 then return table.concat(parts,"  ")end
return nil
end
local msgText=(qdd>0 and msg~="")and msg or statusText()or qbj()
bg(0)fg(qm and 0xFFFFFF or 0xE6EDF3)
g.set(ox,qde,cut(msgText,math.max(1,W0-ox+1)))
local hintFg=qm and 0xFFFFFF or 0x9CA3AF
bg(0)fg(hintFg)
if qcq then
g.set(ox,qcp,cut(TR("Arrows/WASD move   Space/J fire   P pause   R restart   Q quit",
"方向键/WASD 移动   空格/J 开火   P 暂停   R 重开   Q 退出"),math.max(1,W0-ox+1)))
g.set(ox,qcq,cut(qbj(),math.max(1,W0-ox+1)))
else
g.set(ox,qcp,cut(TR("Arrows/WASD move  Space/J fire  P pause  R restart  Q quit",
"方向/WASD 移动 空格/J 开火 P 暂停 R 重开 Q 退出"),math.max(1,W0-ox+1)))
end
if qo.over then
qah({
TR(" GAME OVER ","  游戏结束 "),
qo.reason,
TR("R restart  M menu  Q quit","R 重开  M 菜单  Q 退出"),
})
elseif qo.win then
local winSub=qp()and TR("All waves defended!","成功守住全部波次!")
or TR("All 3 levels cleared!","已通关全部 3 关!")
qah({
TR(" VICTORY! ","  胜利! "),
winSub,
TR("R restart  M menu  Q quit","R 重开  M 菜单  Q 退出"),
})
elseif qaa then
qah({
TR("  PAUSED  ","  已暂停  "),
TR("P resume  R restart  M menu  Q quit","P 继续  R 重开  M 菜单  Q 退出"),
})
end
bg(0)fg(0xFFFFFF)
g.flush()
end
local function qbu()
if not qa.alive then return false end
local nx,ny=qa.x+qbb[qa.dir],qa.y+qbc[qa.dir]
if qu(nx,ny,qa)then
qa.x,qa.y=nx,ny
return true
end
return false
end
local function qbk()
if not qa.alive or qa.shootCd>0 then return end
if qar("p")>=2 then return end
qbn(qa,"p")
qa.shootCd=math.max(0.16,qbf-(qa.power or 0)*0.04)
end
local function qbv(c,k)
local ch=chof(c)
if k==1 or c==1 or c==27 or ch=="q"then
qbh=false
return
end
if ch=="r"then
qbw()
draw(now())
return
end
if ch=="m"and(qaa or qo.over or qo.win)then
qbh=false
qcm=true
return
end
if ch=="p"then
if not qo.over and not qo.win then
qaa=not qaa
draw(now())
end
return
end
if qaa or qo.over or qo.win then return end
local dir
if k==200 or c==200 or ch=="w"then dir=1
elseif k==208 or c==208 or ch=="s"then dir=2
elseif k==203 or c==203 or ch=="a"then dir=3
elseif k==205 or c==205 or ch=="d"then dir=4
end
if dir then
if qa.alive then
qa.dir=dir
if qa.moveCd<=0 then
if qbu()then qa.moveCd=qai end
else
qa.queued=true
end
end
elseif ch==" "or c==32 or k==57 or ch=="j"then
qbk()
end
end
local function qcy(sel)
local bgc=qm and 0 or 0x0B1220
local function mc(c)if qm then return 0xFFFFFF end return c end
bg(bgc)fg(mc(0xFFFFFF))
g.fill(1,1,W0,H0," ")
local top=math.max(1,math.floor((H0-16)/2)+1)
local title=TR(" TANK WAR "," 像素坦克大战 ")
local tb=qm and 0xFFFFFF or 0xFFD166
local tf=qm and 0 or 0x0B1220
local tx=math.max(1,math.floor((W0-qbe(title))/2)+1)
bg(tb)fg(tf)
g.set(tx,top,title)
bg(bgc)
fg(mc(0x9CDCFE))
local sub=TR("Choose a game mode, then pick its difficulty",
"选择游戏模式，再为该模式选择难度")
g.set(math.max(1,math.floor((W0-qbe(sub))/2)+1),top+1,cut(sub,W0))
for i,key in ipairs(qg)do
local m=qct[key]
local name=LANG=="zh"and m.zh or m.en
local line=TR("%d. %-8s %s","%d. %-4s  %s",i,name,TR(m.descEn,m.descZh))
local y=top+3+(i-1)
local txt=cut("  "..(i==sel and"> "or"  ")..line,W0-1)
if i==sel then
local hb=qm and 0xFFFFFF or 0xFFD166
local hf=qm and 0 or 0x0B1220
bg(hb)fg(hf)
g.set(1,y,cut(txt..string.rep(" ",W0),W0))
bg(bgc)
else
fg(mc(0xE6EDF3))
g.set(1,y,txt)
end
end
fg(mc(0xFFD166))
g.set(2,top+8,cut(TR("BEST SCORE: %d","最高分: %d",qbi or 0),W0-2))
fg(mc(0x9CA3AF))
local ffText=qe and TR("ON","开启")or TR("OFF","关闭")
local qay={
TR("Settings (O): friendly fire on own HQ is %s","设置 (O): 自家基地友伤 %s",ffText),
TR("Controls: arrows/WASD move, space/J fire, P pause, R restart, Q quit",
"操作: 方向键/WASD 移动, 空格/J 开火, P 暂停, R 重开, Q 退出"),
TR("Tanks: @ you (S shield), s scout, h hunter, n sniper, H heavy",
"坦克: @ 玩家(S 护盾), s 侦察, h 猎手, n 狙击, H 重装"),
TR("Terrain: ## brick, [] steel, ~~ water, HQ base",
"地形: ## 砖墙, [] 钢墙, ~~ 水域, HQ 基地"),
TR("Pickups: () shield, ++ life, !! bomb, ZZ freeze, WW repair, ^^ power",
"道具: () 护盾, ++ 生命, !! 炸弹, ZZ 冰冻, WW 修墙, ^^ 火力"),
}
local infoStart=math.max(top+10,H0-8)
for i,l in ipairs(qay)do
local y=infoStart+i-1
if y<=H0-2 then g.set(2,y,cut(l,W0-2))end
end
fg(mc(0xFFFFFF))
local hint=TR("Up/Down select   Enter/Space/1-4 choose mode   O settings   Q quit",
"上下选择   回车/空格/1-4 选择模式   O 设置   Q 退出")
if not qm then bg(0x1F2937)else bg(0)end
local hx=math.max(1,math.floor((W0-qbe(hint))/2)+1)
g.set(1,H0,cut(string.rep(" ",hx-1)..hint,W0))
bg(bgc)fg(0xFFFFFF)
g.flush()
end
local function qbx()
local bgc=qm and 0 or 0x0B1220
local function mc(c)if qm then return 0xFFFFFF end return c end
bg(bgc)fg(mc(0xFFFFFF))
g.fill(1,1,W0,H0," ")
local top=math.max(1,math.floor((H0-12)/2)+1)
local title=TR(" SETTINGS "," 设置 ")
local tb=qm and 0xFFFFFF or 0xFFD166
local tf=qm and 0 or 0x0B1220
local tx=math.max(1,math.floor((W0-qbe(title))/2)+1)
bg(tb)fg(tf)
g.set(tx,top,title)
bg(bgc)fg(mc(0x9CDCFE))
local sub=TR("Tank War options (saved to /tankwar.cfg)","坦克大战选项 (保存到 /tankwar.cfg)")
g.set(math.max(1,math.floor((W0-qbe(sub))/2)+1),top+1,cut(sub,W0))
local label=TR("Friendly fire on own HQ","自家基地友伤")
local state=qe and TR("ON","开启")or TR("OFF","关闭")
local row=TR("%s:  < %s >","%s:  < %s >",label,state)
local ry=top+4
local hb=qm and 0xFFFFFF or 0xFFD166
local hf=qm and 0 or 0x0B1220
local pad=math.max(0,math.floor((W0-qbe(row))/2))
bg(hb)fg(hf)
g.set(1,ry,cut(string.rep(" ",pad)..row..string.rep(" ",W0),W0))
bg(bgc)fg(mc(0xE6EDF3))
local lines={
TR("OFF (default): your bullets cannot destroy your own HQ.",
"关闭 (默认): 你的子弹不会摧毁自家基地。"),
TR("ON: your own bullets can destroy your HQ by mistake.",
"开启: 你的子弹可能误伤并摧毁自家基地。"),
}
for i,l in ipairs(lines)do
local y=ry+2+(i-1)
if y<H0 then
local px=math.max(1,math.floor((W0-qbe(l))/2)+1)
g.set(px,y,cut(l,W0))
end
end
fg(mc(0xFFFFFF))
local hint=TR("Left/Right/Enter/Space toggle   O/Esc back","左右/回车/空格 切换   O/Esc 返回")
if not qm then bg(0x1F2937)else bg(0)end
local hx=math.max(1,math.floor((W0-qbe(hint))/2)+1)
g.set(1,H0,cut(string.rep(" ",hx-1)..hint,W0))
bg(bgc)fg(0xFFFFFF)
g.flush()
end
local function qby()
while true do
qbx()
local c,k=pk(0.1)
if c or k then
local ch=chof(c)
if k==1 or c==1 or c==27 or ch=="o"or ch=="q"then return end
if ch=="a"or k==203 or c==203 or ch=="d"or k==205 or c==205
or ch==" "or c==32 or k==57 or k==28 or k==156 or c==13 or c==28 then
qe=not qe
qcs()
end
end
end
end
local function qcz(sel)
local bgc=qm and 0 or 0x0B1220
local function mc(c)if qm then return 0xFFFFFF end return c end
bg(bgc)fg(mc(0xFFFFFF))
g.fill(1,1,W0,H0," ")
local top=math.max(1,math.floor((H0-14)/2)+1)
local m=qbz()
local mname=LANG=="zh"and m.zh or m.en
local title=TR(" %s - SELECT DIFFICULTY "," %s - 选择难度 ",mname)
local tb=qm and 0xFFFFFF or 0xFFD166
local tf=qm and 0 or 0x0B1220
local tx=math.max(1,math.floor((W0-qbe(title))/2)+1)
bg(tb)fg(tf)
g.set(tx,top,title)
bg(bgc)fg(mc(0x9CDCFE))
local sub=TR(m.descEn,m.descZh)
g.set(math.max(1,math.floor((W0-qbe(sub))/2)+1),top+1,cut(sub,W0))
for i,key in ipairs(qi)do
local d=m.diffs[key]
local name=LANG=="zh"and qci[key].zh or qci[key].en
local stats
if qao=="endless"then
stats=TR("%d lives  Start %d (+%d/wave)  AI x%.2f  Active %d",
"%d 条命  起始 %d (+%d/波)  AI x%.2f  同屏 %d",
d.lives,d.base or 4,d.inc or 2,d.speed,d.maxActive)
elseif qao=="defense"then
stats=TR("%d lives  %d waves  AI x%.2f  Active %d",
"%d 条命  %d 波  AI x%.2f  同屏 %d",
d.lives,d.waves or 5,d.speed,d.maxActive)
elseif qao=="blitz"then
stats=TR("%d lives  Time %d/%d/%ds  AI x%.2f",
"%d 条命  限时 %d/%d/%d秒  AI x%.2f",
d.lives,d.time[1],d.time[2],d.time[3],d.speed)
else
stats=TR("%d lives  Enemies %d/%d/%d  AI x%.2f  Active %d",
"%d 条命  敌人 %d/%d/%d  AI x%.2f  同屏 %d",
d.lives,d.totals[1],d.totals[2],d.totals[3],d.speed,d.maxActive)
end
local line=TR("%d. %-6s %s","%d. %-4s  %s",i,name,stats)
local y=top+3+(i-1)
local txt=cut("  "..(i==sel and"> "or"  ")..line,W0-1)
if i==sel then
local hb=qm and 0xFFFFFF or 0xFFD166
local hf=qm and 0 or 0x0B1220
bg(hb)fg(hf)
g.set(1,y,cut(txt..string.rep(" ",W0),W0))
bg(bgc)
else
fg(mc(0xE6EDF3))
g.set(1,y,txt)
end
end
fg(mc(0xFFD166))
g.set(2,top+7,cut(TR("BEST SCORE: %d","最高分: %d",qbi or 0),W0-2))
fg(mc(0x9CA3AF))
local ffText=qe and TR("ON","开启")or TR("OFF","关闭")
local qay={
TR("Goal: %s","目标: %s",qbj()),
TR("Friendly fire on own HQ: %s (O settings in main menu)",
"自家基地友伤: %s (主菜单 O 设置)",ffText),
TR("Controls: arrows/WASD move, space/J fire, P pause, R restart, Q quit",
"操作: 方向键/WASD 移动, 空格/J 开火, P 暂停, R 重开, Q 退出"),
}
local infoStart=math.max(top+9,H0-6)
for i,l in ipairs(qay)do
local y=infoStart+i-1
if y<=H0-2 then g.set(2,y,cut(l,W0-2))end
end
fg(mc(0xFFFFFF))
local hint=TR("Up/Down select   Enter/Space/1-3 start   Esc back   Q quit",
"上下选择   回车/空格/1-3 开始   Esc 返回   Q 退出")
if not qm then bg(0x1F2937)else bg(0)end
local hx=math.max(1,math.floor((W0-qbe(hint))/2)+1)
g.set(1,H0,cut(string.rep(" ",hx-1)..hint,W0))
bg(bgc)fg(0xFFFFFF)
g.flush()
end
local function qda()
local sel=1
for i,key in ipairs(qi)do
if key==qr then sel=i end
end
while true do
qcz(sel)
local c,k=pk(0.1)
if c or k then
local ch=chof(c)
if k==1 or c==1 or c==27 or ch=="q"then return nil end
if k==200 or c==200 or ch=="w"or k==203 or c==203 or ch=="a"then
sel=sel>1 and sel-1 or#qi
elseif k==208 or c==208 or ch=="s"or k==205 or c==205 or ch=="d"then
sel=sel<#qi and sel+1 or 1
elseif ch=="1"then return qi[1]
elseif ch=="2"then return qi[2]
elseif ch=="3"then return qi[3]
elseif k==28 or k==156 or c==13 or c==28 or c==32 or k==57 or ch==" "then
return qi[sel]
end
end
end
end
local function qdb()
local sel=1
for i,key in ipairs(qg)do
if key==qao then sel=i end
end
while true do
qcy(sel)
local c,k=pk(0.1)
if c or k then
local ch=chof(c)
if k==1 or c==1 or c==27 or ch=="q"then return nil end
if ch=="o"then
qby()
elseif k==200 or c==200 or ch=="w"or k==203 or c==203 or ch=="a"then
sel=sel>1 and sel-1 or#qg
elseif k==208 or c==208 or ch=="s"or k==205 or c==205 or ch=="d"then
sel=sel<#qg and sel+1 or 1
elseif ch=="1"then return qg[1]
elseif ch=="2"then return qg[2]
elseif ch=="3"then return qg[3]
elseif ch=="4"then return qg[4]
elseif k==28 or k==156 or c==13 or c==28 or c==32 or k==57 or ch==" "then
return qg[sel]
end
end
end
end
D.tankwar=function()
if not qdl()then
W(TR("screen too small (need 40x14)\n","屏幕太小 (需要 40x14)\n"))
return
end
g=UI.canvas()
qm=(UI and UI.mono and UI.mono())or false
qdc()
qdi()
while true do
local qac=qdb()
if not qac then break end
qao=qac
local df=qda()
if df then
qr=df
qcs()
qbw()
draw(now())
qbh=true
qcm=false
local nextTick=now()
while qbh do
if qaa or qo.over or qo.win then
local c,k=pk(0.1)
if c or k then qbv(c,k)end
else
local t=now()
if t>=nextTick then
tick()
draw(t)
nextTick=t+qak
end
local wt=nextTick-now()
if wt<0 then wt=0 end
local c,k=pk(wt)
if c or k then qbv(c,k)end
end
end
qaq()
if not qcm then break end
end
end
bg(0)fg(0xFFFFFF)
clr()
W(TR("tankwar: closed","tankwar: 已关闭")..TR("  level ","  关卡 ")..tostring(qt or 1)..
TR("  score ","  分数 ")..tostring(qan or 0)..TR("  best ","  最高 ")..tostring(qbi or 0).."\n")
end
