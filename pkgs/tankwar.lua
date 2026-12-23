-- tankwar 1.6 (minified to save space)
local realG=fd("gpu")
if not realG then return end
local W0,H0=realG.getResolution()
local g
local qk=false
local function TR(en,zh,...)
local s=LANG=="zh"and zh or en
if select("#",...)>0 then return string.format(s,...)end
return s
end
local function cut(s,n)
if CUTW then return CUTW(s,n)end
return tostring(s or""):sub(1,n)
end
local function qaq(s)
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
local qdh={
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
if(not c or c==0)and k then c=qdh[k]or c end
return c,k
end
local qap=0.05
local qat=0.10
local qbu=0.28
local qay={0,0,-1,1}
local qaz={-1,1,0,0}
local DIR_CH={"^","v","<",">"}
local REV={2,1,4,3}
local qcy={
scout={tag="s",move=0.17,shoot=1.25,hp=1,score=100,target="random",
col={0xE67E22,0x1A0E03}},
hunter={tag="h",move=0.22,shoot=1.05,hp=1,score=200,target="player",
col={0xE74C3C,0xFFFFFF}},
sniper={tag="n",move=0.24,shoot=0.75,hp=1,score=250,target="player",
col={0x3498DB,0xFFFFFF}},
heavy={tag="H",move=0.30,shoot=1.45,hp=2,score=300,target="base",
col={0x9B59B6,0xFFFFFF}},
}
local qbc={
{total=6,maxActive=3,spawnEvery=2.2},
{total=8,maxActive=3,spawnEvery=1.9},
{total=10,maxActive=3,spawnEvery=1.6},
}
local qp={"easy","normal","hard"}
local qda={
easy={en="Easy",zh="简单"},
normal={en="Normal",zh="普通"},
hard={en="Hard",zh="困难"},
}
local qe={"campaign","basewar","raid","growth","endless","link"}
local qec={
campaign={en="Campaign",zh="战役",
descEn="3 levels: wipe out all enemies and protect HQ",descZh="3 关闯关：消灭全部敌人并守护基地",
diffs={
easy={lives=4,totals={5,7,9},speed=0.90,shoot=1.25,maxActive=3,wall=4,spawn=1.10},
normal={lives=3,totals={6,8,10},speed=1.00,shoot=1.00,maxActive=3,wall=3,spawn=1.00},
hard={lives=2,totals={8,10,12},speed=1.08,shoot=0.80,maxActive=4,wall=2,spawn=0.90},
}},
basewar={en="Base War",zh="攻防战",
descEn="Two bases: destroy enemy EH while protecting your HQ",descZh="双基地攻防：摧毁敌方基地 EH 并守住己方基地",
diffs={
easy={lives=4,speed=0.88,shoot=1.25,maxActive=2,wall=4,spawn=1.15},
normal={lives=3,speed=1.00,shoot=1.00,maxActive=3,wall=3,spawn=1.00},
hard={lives=2,speed=1.12,shoot=0.78,maxActive=4,wall=2,spawn=0.85},
}},
raid={en="Lightning Raid",zh="闪击突袭",
descEn="Random role: attacker destroys the enemy base, defender holds out",descZh="随机阵营突袭：进攻方摧毁敌基地，防守方坚守到时间结束",
diffs={
easy={lives=3,time=55,speed=0.90,shoot=1.20,maxActive=3,wall=4,spawn=1.10},
normal={lives=2,time=45,speed=1.00,shoot=1.00,maxActive=3,wall=3,spawn=1.00},
hard={lives=2,time=35,speed=1.10,shoot=0.80,maxActive=4,wall=2,spawn=0.85},
}},
growth={en="Growth",zh="养成",
descEn="Eat pickups to grow stronger: speed, fire rate, firepower, lives",descZh="吃道具养成：提升移速、射速、火力与生命",
diffs={
easy={lives=4,base=4,inc=2,speed=0.88,shoot=1.25,maxActive=3,wall=4,spawn=1.10},
normal={lives=3,base=5,inc=2,speed=1.00,shoot=1.00,maxActive=4,wall=3,spawn=1.00},
hard={lives=2,base=6,inc=2,speed=1.12,shoot=0.75,maxActive=5,wall=2,spawn=0.85},
}},
endless={en="Endless",zh="无尽",
descEn="Endless waves: survive as long as possible for high score",descZh="无尽波次：尽可能存活并刷新最高分",
diffs={
easy={lives=4,base=4,inc=2,speed=0.88,shoot=1.25,maxActive=3,wall=4,spawn=1.10},
normal={lives=3,base=5,inc=2,speed=1.00,shoot=1.00,maxActive=4,wall=3,spawn=1.00},
hard={lives=2,base=6,inc=2,speed=1.12,shoot=0.75,maxActive=5,wall=2,spawn=0.85},
}},
link={en="Link Duel",zh="联机对战",
descEn="1v1 duel vs another computer: online or offline link",descZh="与另一台电脑 1v1 对战：在线匹配或离线直连",
links={
{id="online",en="Online match",zh="在线联机",descEn="Auto-connect over wireless network card",descZh="使用网卡在网络中自动匹配对手"},
{id="offline",en="Offline cable",zh="离线直连",descEn="Two computers linked by network card or cable",descZh="两台电脑用连接卡或线缆直连"},
}},
}
local qbr={"shield","life","bomb","freeze","repair","power"}
local qcx={shield="()",life="++",bomb="!!",freeze="ZZ",repair="WW",power="^^"}
local qf={
shield={"shield","护盾"},life={"life","生命"},bomb={"bomb","炸弹"},
freeze={"freeze","冰冻"},repair={"repair","修墙"},power={"power","火力"},
}
local qcz={{-1,0},{1,0},{0,-1},{-1,-1},{1,-1}}
local qdv={{-1,0},{1,0},{0,1},{-1,1},{1,1},{0,-1}}
local qu=4721
local qae,qv,ox,oy,qdj,qbh,qds,qdl,qdm,qdk,qak,qes
local map,bhp,hqX,hqY,qef,qeg,qz,qbn,qo
local qa,qj,qd,qq,qc
local qab,qax,qbt,qar,qai,qx,msg,qed
local qad,qbw,qdi
local qi="campaign"
local qy="normal"
local ql=false
local qah=0
local qr
local qh=false
local qcc,qbj,qav,qbx=0,1,1,2
local qbi="online"
local qw={over=false,win=false,reason=""}
local qdt
local qee=0
local qm
local function now()
if computer and computer.uptime then return computer.uptime()end
qee=qee+qap
return qee
end
local function qn(s,t)
msg=s or""
qed=t or 2.0
end
local function qg(x,y)
return x>=1 and x<=qae and y>=1 and y<=qv
end
local function qbe(x,y,hp)
if qg(x,y)then
map[y][x]=1
bhp[y][x]=hp or 2
end
end
local function qbv()
return qec[qi]or qec.campaign
end
local function cur()
local m=qbv()
return(m.diffs or{})[qy]or(m.diffs and m.diffs.normal)or{}
end
local function qdq()
local d=qbv()
return LANG=="zh"and d.zh or d.en
end
local function qdr()
local d=qda[qy]or qda.normal
return LANG=="zh"and d.zh or d.en
end
local function qal()return qi=="endless"or qi=="growth"end
local function qen()return qal()or qi=="basewar"or qi=="raid"end
local function qbp()return qi=="basewar"or qi=="raid"end
local function qdu(key)
for _,k in ipairs(qe)do if k==key then return true end end
return false
end
local function qem()
local ok,d=pcall(R,"/tankwar.cfg")
if not ok or type(d)~="string"then return end
local ff=d:match("friendly_fire%s*=%s*(%d)")
if ff then ql=(ff=="1")end
local m=d:match("mode%s*=%s*([%w_]+)")
if m and qdu(m)then qi=m end
local df=d:match("difficulty%s*=%s*([%w_]+)")
if df and qda[df]then qy=df end
end
local function qdn()
pcall(V,"/tankwar.cfg","friendly_fire="..(ql and"1"or"0")..
"\nmode="..tostring(qi).."\ndifficulty="..tostring(qy).."\n")
end
local function qbd(n)
qax=qax+n
if qax>qbt then qbt=qax end
end
local function qea()
qbt=qbt or 0
local ok,d=pcall(R,"/tankwar.hs")
if ok and type(d)=="string"then
local n=tonumber((d:match("^%s*(%-?%d+)")or""))
if n and n>0 then qbt=math.floor(n)end
end
end
local function qag()
pcall(V,"/tankwar.hs",tostring(qbt or 0).."\n")
end
local function qer()
qak=(W0>=76)and 15 or 0
local maxInner=W0-2-(qak>0 and(qak+1)or 0)
qae=math.min(31,math.max(11,math.floor(maxInner/2)))
qv=math.min(19,math.max(8,H0-5))
if W0<40 or H0<14 then return false end
qdj=qae*2+2
local groupW=qdj+(qak>0 and(qak+1)or 0)
ox=math.max(1,math.floor((W0-groupW)/2)+1)
local twoHints=(qv+6<=H0)
local totalH=qv+(twoHints and 6 or 5)
local topY=math.max(1,math.floor((H0-totalH)/2)+1)
qes=topY
qbh=topY+1
oy=topY+2
qds=oy+qv+1
qdl=qds+1
qdm=twoHints and(qds+2)or nil
if qak>0 then
qdk=ox+qdj+1
if qdk+qak-1>W0 then qak=0 end
end
qdt={}
for y=1,qv do
qdt[y]={}
for x=1,qae do qdt[y][x]={"  ",0,0xFFFFFF}end
end
return true
end
local function qeb(lv)
map,bhp={},{}
for y=1,qv do
map[y],bhp[y]={},{}
for x=1,qae do map[y][x],bhp[y][x]=0,0 end
end
hqX=math.floor((qae+1)/2)
hqY=qv
qef,qeg=nil,nil
qz=math.max(2,hqX-4)
qbn=qv
qo={
{x=3,y=1},
{x=hqX,y=1},
{x=math.max(4,qae-2),y=1},
}
if qbp()then
qef,qeg=hqX,2
qo={
{x=3,y=1},
{x=math.max(4,qae-2),y=1},
}
end
local qac={}
local function reserve(cx,cy,r)
for yy=cy-r,cy+r do
if yy>=1 and yy<=qv then
qac[yy]=qac[yy]or{}
for xx=cx-r,cx+r do
if xx>=1 and xx<=qae then qac[yy][xx]=true end
end
end
end
end
reserve(hqX,hqY,2)
reserve(qz,qbn,1)
if qbp()then reserve(qef,qeg,2)end
for _,sp in ipairs(qo)do reserve(sp.x,1,1)end
for by=2,qv-1,3 do
for bx=2,qae-1,3 do
if math.random()<0.78 then
local w=math.random(1,2)
local h=math.random(1,2)
local water=(lv>=2)and math.random()<(0.12+(lv-2)*0.04)
for yy=by,math.min(qv-1,by+h-1)do
for xx=bx,math.min(qae-1,bx+w-1)do
if not(qac[yy]and qac[yy][xx])then
if water then
map[yy][xx]=4
bhp[yy][xx]=0
else
qbe(xx,yy,2)
end
end
end
end
if not water and math.random()<0.14+(lv-1)*0.04 then
local sx,sy=bx,by
if not(qac[sy]and qac[sy][sx])then map[sy][sx]=2 end
end
end
end
end
for dx=-1,1 do
if qg(qz+dx,qv)then map[qv][qz+dx]=0 end
for _,sp in ipairs(qo)do
if qg(sp.x+dx,1)then map[1][sp.x+dx]=0 end
end
end
if qg(qz,qv-1)then map[qv-1][qz]=0 end
for _,sp in ipairs(qo)do
if qg(sp.x,2)then map[2][sp.x]=0 end
end
map[hqY][hqX]=3
local qcq=cur().wall or 3
for _,d in ipairs(qcz)do
qbe(hqX+d[1],hqY+d[2],qcq)
end
if qbp()then
map[qeg][qef]=5
for _,d in ipairs(qdv)do
qbe(qef+d[1],qeg+d[2],qcq)
end
end
end
local function qcp(x,y,ignore)
if qa and qa.alive and qa~=ignore and qa.x==x and qa.y==y then
return qa
end
for _,e in ipairs(qj or{})do
if e~=ignore and e.x==x and e.y==y then return e end
end
return nil
end
local function qaa(x,y,tank)
if not qg(x,y)then return false end
if map[y][x]~=0 then return false end
if qcp(x,y,tank)then return false end
return true
end
local function qbf(owner)
local n=0
for _,b in ipairs(qd or{})do
if b.owner==owner then n=n+1 end
end
return n
end
local function qca(tank,owner)
if not qd then qd={}end
local power=(owner=="p")and(qa.power or 0)or 0
qd[#qd+1]={
x=tank.x,y=tank.y,dir=tank.dir,owner=owner,
power=power,speed=(owner=="p"and power>=1)and 2 or 1,
}
end
local function qbg(reason)
if qw.over or qw.win then return end
qw.over=true
qw.reason=reason
qad=false
qag()
end
local function qbb(lv)
qab=lv
qeb(lv)
qj={}
qd={}
qq={}
qc={}
qah=0
local dc=cur()
if qal()then
qai=(dc.base or 4)+(lv-1)*(dc.inc or 2)
elseif qi=="basewar"or qi=="raid"then
qai=99999
else
qai=(dc.totals and dc.totals[lv])or(qbc[lv]and qbc[lv].total)or 8
end
qr=(qi=="raid")and(dc.time or 45)or nil
qx=0.35
qa={
x=qz,y=qbn,dir=1,alive=true,power=0,shield=0,
invuln=1.4,moveCd=0,shootCd=0,queued=false,respawnT=0,
growth=qcc,moveMul=qbj,shootMul=qav,maxBullets=qbx,
}
if qi=="basewar"then
qn(TR("Destroy enemy base (EH) and protect your HQ!","摧毁敌方基地 (EH) 并守住己方基地!"),2.5)
elseif qi=="raid"then
if qh then
qn(TR("RAID: You are ATTACKER - destroy enemy EH in time!","闪击突袭: 你是进攻方 - 限时摧毁敌方基地!"),2.8)
else
qn(TR("RAID: You are DEFENDER - hold HQ until time up!","闪击突袭: 你是防守方 - 坚持到时间结束!"),2.8)
end
elseif qi=="growth"then
qn(TR("Wave %d - eat pickups to grow stronger!","第 %d 波 - 吃道具壮大自己!",lv),2.5)
elseif qi=="endless"then
qn(TR("Wave %d - survive!","第 %d 波 - 活下去!",lv),2.5)
else
qn(TR("Level %d - clear all enemy tanks!","第 %d 关 - 消灭所有敌人!",lv))
end
end
local function qcl()
qax=0
qar=cur().lives or 3
qcc,qbj,qav,qbx=0,1,1,2
if qi=="raid"then qh=math.random()<0.5 end
qw.over,qw.win,qw.reason=false,false,""
qad=false
qbb(1)
end
local function qet()
if qi~="growth"or not qa then return end
qcc=qcc+1
local n=qcc
qbj=math.max(0.45,1-(n-1)*0.05)
qav=math.max(0.42,1-(n-1)*0.055)
qbx=math.min(6,2+math.floor(n/3))
qa.growth,qa.moveMul,qa.shootMul,qa.maxBullets=n,qbj,qav,qbx
qa.power=math.max(qa.power or 0,math.min(4,math.floor(n/2)))
if n%4==0 then qar=math.min(9,qar+1)end
qn(TR("Growth Lv%d! Speed/Fire up","养成 Lv%d! 速度与火力提升",n),1.8)
end
local function qbm()
if map[qbn][qz]~=0 or qcp(qz,qbn,qa)then
qa.respawnT=0.2
return
end
qa.x,qa.y=qz,qbn
qa.dir=1
qa.alive=true
qa.invuln=1.6
qa.moveCd,qa.shootCd,qa.queued=0,0,false
qn(TR("Respawned!","已重生!"))
end
local function qdp()
if not qa.alive or qa.invuln>0 or(qa.shield or 0)>0 then return end
qm(qa.x,qa.y,true)
qar=qar-1
qa.alive=false
if qar<=0 then
qbg(TR("Your tank was destroyed!","你的坦克被摧毁了!"))
else
qa.respawnT=1.2
qn(TR("Tank destroyed! Respawning...","坦克被击毁! 正在重生..."))
end
end
local function qcu(e)
for i=1,#qj do
if qj[i]==e then
table.remove(qj,i)
return
end
end
end
local function qel(x,y)
for _,e in ipairs(qj)do
if e.x==x and e.y==y then return e end
end
return nil
end
function qm(x,y,big)
if not qc then qc={}end
qc[#qc+1]={x=x,y=y,t=big and 0.30 or 0.20}
if#qc>16 then table.remove(qc,1)end
end
local function qdf()
local maxB=(qi=="growth")and 3 or 1
if qq and#qq>=maxB then return false end
local qcb=qbr[math.random(#qbr)]
for _=1,80 do
local x,y=math.random(1,qae),math.random(1,qv)
if map[y][x]==0 and not qcp(x,y,nil)then
qq=qq or{}
qq[#qq+1]={x=x,y=y,kind=qcb,ttl=(qi=="growth")and 20 or 14}
return true
end
end
return false
end
local function qde(qcb)
if qcb=="shield"then
qa.shield=8
qn(TR("Shield +8s!","护盾 +8秒!"))
elseif qcb=="life"then
qar=math.min(9,qar+1)
qn(TR("Extra life +1!","生命 +1!"))
elseif qcb=="bomb"then
if#qj>0 then
for _,e in ipairs(qj)do
qm(e.x,e.y,true)
qbd(e.type.score)
end
qj={}
qn(TR("Bomb! All enemies destroyed","炸弹! 全部敌人已消灭"))
else
qn(TR("Bomb! No enemies","炸弹! 场上没有敌人"))
end
elseif qcb=="freeze"then
qah=4
qn(TR("Enemies frozen 4s!","敌人冰冻 4秒!"))
elseif qcb=="repair"then
local qcq=cur().wall or 3
map[hqY][hqX]=3
for _,d in ipairs(qcz)do
local x,y=hqX+d[1],hqY+d[2]
if not qcp(x,y,nil)then qbe(x,y,qcq)end
end
qn(TR("HQ walls repaired!","基地围墙已修复!"))
elseif qcb=="power"then
qa.power=math.min(qi=="growth"and 4 or 2,(qa.power or 0)+1)
qn(TR("Firepower Lv%d!","火力升级到 Lv%d!",qa.power))
end
if qi=="growth"then qet()end
qm(qa.x,qa.y,false)
end
local function qct(e)
e.hp=e.hp-1
if e.hp<=0 then
qcu(e)
qm(e.x,e.y,true)
qbd(e.type.score)
local gotBonus=qdf()
if gotBonus then
qn(TR("Enemy destroyed! +%d  Bonus!","击毁敌方坦克! +%d  出现奖励!",e.type.score))
else
qn(TR("Enemy destroyed! +%d","击毁敌方坦克! +%d",e.type.score))
end
else
qn(TR("Heavy tank armor hit!","重装坦克装甲受损!"))
end
end
local function qbk(b)
local nx,ny=b.x+qay[b.dir],b.y+qaz[b.dir]
if not qg(nx,ny)then return true end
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
if b.owner=="p"and not ql then
qn(TR("Friendly fire is off: HQ is safe!","友伤已关闭: 基地安全!"),0.9)
return true
end
if b.owner=="p"then
qbg(TR("HQ destroyed by friendly fire!","基地被自己的炮火摧毁了!"))
else
qbg(TR("HQ destroyed!","基地被摧毁!"))
end
return true
elseif cell==5 then
if b.owner=="p"then
map[ny][nx]=0
qm(nx,ny,true)
qbd(1000)
qw.win=true
qad=false
qag()
end
return true
end
if b.owner=="p"then
local e=qel(nx,ny)
if e then
if(e.invuln or 0)<=0 then
qct(e)
end
return true
end
elseif qa.alive and qa.x==nx and qa.y==ny then
if qa.invuln<=0 and(qa.shield or 0)<=0 then qdp()end
return true
end
return false
end
local function qcf()
local dead={}
for i=1,#qd do
local b=qd[i]
local steps=math.max(1,b.speed or 1)
local gone=false
for _=1,steps do
if qbk(b)then
gone=true
break
end
if qw.over then
gone=true
break
end
end
if gone then dead[i]=true end
end
for i=1,#qd do
if not dead[i]then
for j=i+1,#qd do
if not dead[j]then
local a,b=qd[i],qd[j]
if a.owner~=b.owner and a.x==b.x and a.y==b.y then
dead[i],dead[j]=true,true
end
end
end
end
end
local keep={}
for i=1,#qd do
if not dead[i]then keep[#keep+1]=qd[i]end
end
qd=keep
end
local function qch(lv)
local r=math.random()
if lv==1 then
if r<0.42 then return"scout"elseif r<0.75 then return"hunter"elseif r<0.88 then return"sniper"else return"heavy"end
elseif lv==2 then
if r<0.30 then return"scout"elseif r<0.62 then return"hunter"elseif r<0.80 then return"sniper"else return"heavy"end
end
if r<0.20 then return"scout"elseif r<0.50 then return"hunter"elseif r<0.72 then return"sniper"else return"heavy"end
end
local function qcg()
local order={}
for i=1,#qo do order[i]=i end
for i=#order,2,-1 do
local j=math.random(i)
order[i],order[j]=order[j],order[i]
end
for _,idx in ipairs(order)do
local sp=qo[idx]
if sp and qaa(sp.x,sp.y,nil)then
local qcb=qch(qab)
local qbo=qcy[qcb]
qj[#qj+1]={
kind=qcb,type=qbo,x=sp.x,y=sp.y,dir=2,
hp=qbo.hp,maxhp=qbo.hp,invuln=0.6,
assault=(qi=="basewar")and(math.random()<0.5)or false,
moveT=math.random()*0.15,shootCd=0.7+math.random()*1.2,
}
return true
end
end
return false
end
local function qbs(e)
if qi=="defense"then return"base"end
if qi=="basewar"then return e.assault and"base"or"player"end
if qi=="raid"then
if qh then return"player"else return"base"end
end
return e.type.target
end
local function qcv()
if qai<=0 then return end
local mc=cur()
local maxActive=math.min(mc.maxActive or 3,5)
if qae<24 then maxActive=math.min(maxActive,2)end
if#qj>=maxActive then return end
qx=qx-qap
if qx>0 then return end
local every
if qen()then
every=math.max(0.75,1.9-(qab-1)*0.10)
else
every=(qbc[qab]and qbc[qab].spawnEvery)or 1.6
end
if qcg()then
qai=qai-1
qx=every*(mc.spawn or 1)
else
qx=0.3
end
end
local function qba(e,force)
if e.shootCd>0 then return false end
local qbo=e.type
local tgt=qbs(e)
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
local nx,ny=e.x+qay[e.dir],e.y+qaz[e.dir]
local ahead=qg(nx,ny)and map[ny][nx]or 0
if ahead==3 then want=true
elseif ahead==1 then want=math.random()<0.055
else want=math.random()<0.015 end
end
end
if want and qbf("e")<6 then
qca(e,"e")
e.shootCd=qbo.shoot*cur().shoot*(0.8+math.random()*0.4)
return true
end
return false
end
local function qcw(e)
local qbo=e.type
local tgt=qbs(e)
if e.invuln and e.invuln>0 then e.invuln=e.invuln-qap end
if e.shootCd>0 then e.shootCd=e.shootCd-qap end
if e.moveT>0 then e.moveT=e.moveT-qap end
if e.moveT<=0 then
local levelSpeed=1-math.min(qab-1,8)*0.07
e.moveT=math.max(0.07,qbo.move*levelSpeed*(0.85+math.random()*0.3)/cur().speed)
local function passable(d)
return qaa(e.x+qay[d],e.y+qaz[d],e)
end
if passable(e.dir)and math.random()>(tgt=="random"and 0.38 or 0.18)then
e.x,e.y=e.x+qay[e.dir],e.y+qaz[e.dir]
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
local qas={}
if math.abs(dx)>=math.abs(dy)then
if dx>0 then qas[#qas+1]=4 elseif dx<0 then qas[#qas+1]=3 end
if dy>0 then qas[#qas+1]=2 elseif dy<0 then qas[#qas+1]=1 end
else
if dy>0 then qas[#qas+1]=2 elseif dy<0 then qas[#qas+1]=1 end
if dx>0 then qas[#qas+1]=4 elseif dx<0 then qas[#qas+1]=3 end
end
for _,d in ipairs(qas)do
if d~=REV[e.dir]and passable(d)then pref=d break end
end
end
local dirs={1,2,3,4}
for i=#dirs,2,-1 do
local j=math.random(i)
dirs[i],dirs[j]=dirs[j],dirs[i]
end
local qao=pref
if not qao then
for _,d in ipairs(dirs)do
if passable(d)then qao=d break end
end
end
if qao then
e.dir=qao
e.x,e.y=e.x+qay[qao],e.y+qaz[qao]
else
local aheadX,aheadY=e.x+qay[e.dir],e.y+qaz[e.dir]
if qg(aheadX,aheadY)and map[aheadY][aheadX]==1 then
qba(e,true)
end
e.dir=dirs[1]
e.moveT=0.12
end
end
end
qba(e)
end
local function qdg()
if qw.over or qw.win then return end
if qi=="basewar"or qi=="raid"or qi=="link"then return end
if qal()then
qbb(qab+1)
elseif qab>=#qbc then
qw.win=true
qad=false
qag()
else
qbb(qab+1)
end
end
local function qci()
if not qq then return end
for i=#qq,1,-1 do
local bo=qq[i]
bo.ttl=bo.ttl-qap
if bo.ttl<=0 then
table.remove(qq,i)
elseif qa.alive and qa.x==bo.x and qa.y==bo.y then
qde(bo.kind)
table.remove(qq,i)
end
end
end
local function qbl()
if not qc then return end
for i=#qc,1,-1 do
local ex=qc[i]
ex.t=ex.t-qap
if ex.t<=0 then table.remove(qc,i)end
end
end
local function tick()
qbl()
if qr and not qw.over and not qw.win then
qr=qr-qap
if qr<=0 then
qr=0
if qi=="raid"and not qh then
qw.win=true
qad=false
qag()
else
qbg(TR("Time up!","时间到!"))
end
return
end
end
if qah>0 then qah=qah-qap end
if qa.alive then
if qa.invuln>0 then qa.invuln=qa.invuln-qap end
if(qa.shield or 0)>0 then qa.shield=qa.shield-qap end
if qa.shootCd>0 then qa.shootCd=qa.shootCd-qap end
if qa.moveCd>0 then qa.moveCd=qa.moveCd-qap end
if qa.queued and qa.moveCd<=0 then
qa.queued=false
local nx,ny=qa.x+qay[qa.dir],qa.y+qaz[qa.dir]
if qaa(nx,ny,qa)then
qa.x,qa.y=nx,ny
qa.moveCd=qat*(qa.moveMul or 1)
end
end
else
if qa.respawnT>0 then
qa.respawnT=qa.respawnT-qap
if qa.respawnT<=0 then qbm()end
end
end
qci()
if qw.over then return end
qcf()
if qw.over then return end
qcv()
if qah<=0 then
for i=#qj,1,-1 do
local e=qj[i]
if e then qcw(e)end
end
end
if qw.over then return end
if qed>0 then qed=qed-qap end
if qai==0 and#qj==0 then qdg()end
end
local function qby()
if qi=="basewar"then
return TR("Destroy the enemy HQ (EH) and protect your HQ!","摧毁敌方基地 (EH) 并守住己方基地!")
elseif qi=="raid"then
if qh then
return TR("RAID - ATTACKER: destroy the enemy HQ before time is up!","闪击突袭 - 进攻方：在时间耗尽前摧毁敌方基地!")
end
return TR("RAID - DEFENDER: protect your HQ until time is up!","闪击突袭 - 防守方：坚持到时间结束守住基地!")
elseif qi=="growth"then
return TR("Eat pickups to grow: speed, fire rate, firepower and lives!","吃道具养成：提升移速、射速、火力并获得生命!")
elseif qi=="endless"then
return TR("Survive as long as possible!","尽可能存活更久!")
end
return TR("Destroy all enemy tanks and protect HQ!","消灭所有敌方坦克并保护基地!")
end
local function qaf(b,f)
if qk then return 0,0xFFFFFF end
return b,f
end
local function qs(x,y,txt,b,f)
local c=qdt[y][x]
c[1],c[2],c[3]=txt,b,f
end
local function qaj(qb)
local bw=qae*2
local cy=oy+math.floor(qv/2)-math.floor((#qb-1)/2)
for i,line in ipairs(qb)do
local txt=cut(line,math.max(1,bw-4))
local pad=bw-qaq(txt)-4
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
local enemyLeft=(qi=="basewar"or qi=="raid")and#qj or(qai+#qj)
local wl=qdq()
local mdl=qdr()
local qce
if qi=="campaign"then
qce=TR("LV %d/%d","关%d/%d",qab,#qbc)
elseif qal()then
qce=TR("WAVE %d","波%d",qab)
elseif qi=="basewar"then
qce=TR("VS","攻防")
elseif qi=="raid"then
qce=qh and TR("RAID","进攻")or TR("DEF","防守")
else
qce=TR("LV %d","关%d",qab)
end
local qdo=""
if qr then
qdo=TR("  TIME %ds","  时间 %ds",math.ceil(qr))
elseif qi=="growth"then
qdo=TR("  GROW %d","  养成 %d",qcc)
end
local hud
if W0>=76 then
hud=TR(" TANK WAR [%s/%s]  %s  LIVES %d  ENEMIES %d  SCORE %d  BEST %d%s",
" 坦克大战 [%s/%s]  %s  命%d  敌%d  分%d  最高%d%s",
wl,mdl,qce,math.max(0,qar),enemyLeft,qax,qbt,qdo)
else
hud=TR(" TANK [%s/%s] %s L%d E%d S%d B%d%s",
" 坦克 [%s/%s] %s 命%d 敌%d 分%d 高%d%s",
wl,mdl,qce,math.max(0,qar),enemyLeft,qax,qbt,qdo)
end
bg(0)
fg(qk and 0xFFFFFF or 0xFFD166)
g.set(ox,qes,cut(hud,math.max(1,W0-ox+1)))
if qak>0 then
local qan
if qi=="campaign"then
qan=TR("Lv %d/%d %s","关%d/%d %s",qab,#qbc,wl)
elseif qal()then
qan=TR("Wave %d %s","波 %d %s",qab,wl)
elseif qi=="raid"then
qan=qh and TR("Attacker","进攻方")or TR("Defender","防守方")
else
qan=wl
end
local qb={
TR("== STATUS ==","== 状态 =="),
qan,
TR("Lives %d","命 %d",math.max(0,qar)),
TR("Enemy %d","敌 %d",enemyLeft),
TR("Score %d","分 %d",qax),
}
if qi=="growth"then
qb[#qb+1]=TR("Grow %d Pow %d","养成 %d 火力 %d",qcc,qa.power or 0)
elseif qr then
qb[#qb+1]=TR("Time %ds","时间 %ds",math.ceil(qr))
end
qb[#qb+1]=TR("== LEGEND ==","== 图例 ==")
qb[#qb+1]="@^   "..TR("you","玩家")
qb[#qb+1]="s^   "..TR("scout","侦察")
qb[#qb+1]="h^   "..TR("hunter","猎手")
qb[#qb+1]="n^   "..TR("sniper","狙击")
qb[#qb+1]="H^   "..TR("heavy","重装")
qb[#qb+1]="*    "..TR("shot","子弹")
qb[#qb+1]="##   "..TR("brick","砖墙")
qb[#qb+1]="[]   "..TR("steel","钢墙")
qb[#qb+1]="~~   "..TR("water","水")
qb[#qb+1]="HQ   "..TR("base","基地")
qb[#qb+1]="EH   "..TR("enemy base","敌方基地")
qb[#qb+1]="()   "..TR(qf.shield[1],qf.shield[2])
qb[#qb+1]="++   "..TR(qf.life[1],qf.life[2])
qb[#qb+1]="!!   "..TR(qf.bomb[1],qf.bomb[2])
qb[#qb+1]="ZZ   "..TR(qf.freeze[1],qf.freeze[2])
qb[#qb+1]="WW   "..TR(qf.repair[1],qf.repair[2])
qb[#qb+1]="^^   "..TR(qf.power[1],qf.power[2])
bg(0)fg(qk and 0xFFFFFF or 0x9CDCFE)
for i=1,#qb do
local y=qbh+i-1
if y<=qds then g.set(qdk,y,cut(qb[i],qak))end
end
end
local lineColor=qk and 0xFFFFFF or 0x5C9CFF
bg(0)fg(lineColor)
local hline="+"..string.rep("-",qae*2).."+"
g.set(ox,qbh,hline)
g.set(ox,oy+qv,hline)
for y=oy,oy+qv-1 do
g.set(ox,y,"|")
g.set(ox+qae*2+1,y,"|")
end
for y=1,qv do
for x=1,qae do
local c=map[y][x]
local txt,b,f
if c==1 then
txt=((bhp[y][x]or 1)<=1)and"#."or"##"
b,f=qaf(0x7A3B1E,0xF2C18B)
elseif c==2 then
txt="[]"
b,f=qaf(0x6E7781,0xF0F4F8)
elseif c==3 then
txt="HQ"
b,f=qaf(0xC9A227,0x1B1400)
elseif c==4 then
txt="~~"
b,f=qaf(0x1B4F72,0x85C1E9)
elseif c==5 then
txt="EH"
b,f=qaf(0xB03A2E,0xFFFFFF)
else
txt="  "
b,f=qaf(0x0E1620,0x0E1620)
end
qs(x,y,txt,b,f)
end
end
if qa.alive and not(qa.invuln>0 and math.floor(nowT*12)%2==0)then
local b,f=qaf(0x2ECC71,0x06130B)
local tag=((qa.shield or 0)>0)and"S"or"@"
qs(qa.x,qa.y,tag..DIR_CH[qa.dir],b,f)
end
for _,e in ipairs(qj)do
if not((e.invuln or 0)>0 and math.floor(nowT*14)%2==0)then
local b,f=qaf(e.type.col[1],e.type.col[2])
qs(e.x,e.y,e.type.tag..DIR_CH[e.dir],b,f)
end
end
for _,bo in ipairs(qq or{})do
if bo.ttl>0 and qg(bo.x,bo.y)then
local bb,bf
if qk then bb,bf=0xFFFFFF,0 else bb,bf=0xFFD166,0x1A1406 end
qs(bo.x,bo.y,qcx[bo.kind]or"??",bb,bf)
end
end
for _,b in ipairs(qd)do
if qg(b.x,b.y)then
local bb,bf
if b.owner=="p"then
bb,bf=qaf(0x0E1620,0x7FE7C4)
else
bb,bf=qaf(0x0E1620,0xFF6B6B)
end
qs(b.x,b.y," *",bb,bf)
end
end
for _,ex in ipairs(qc or{})do
if qg(ex.x,ex.y)then
local bb,bf
if qk then bb,bf=0xFFFFFF,0 else bb,bf=0xFF8C42,0x1A0E03 end
local glyph=ex.t>0.13 and"**"or"()"
qs(ex.x,ex.y,glyph,bb,bf)
end
end
for y=1,qv do
local sy=oy+y-1
for x=1,qae do
local c=qdt[y][x]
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
if qah>0 then
parts[#parts+1]=TR("Freeze %ds","冰冻 %ds",math.ceil(qah))
end
if#parts>0 then return table.concat(parts,"  ")end
return nil
end
local msgText=(qed>0 and msg~="")and msg or statusText()or qby()
bg(0)fg(qk and 0xFFFFFF or 0xE6EDF3)
g.set(ox,qds,cut(msgText,math.max(1,W0-ox+1)))
local hintFg=qk and 0xFFFFFF or 0x9CA3AF
bg(0)fg(hintFg)
if qdm then
g.set(ox,qdl,cut(TR("Arrows/WASD move   Space/J fire   P pause   R restart   Q quit",
"方向键/WASD 移动   空格/J 开火   P 暂停   R 重开   Q 退出"),math.max(1,W0-ox+1)))
g.set(ox,qdm,cut(qby(),math.max(1,W0-ox+1)))
else
g.set(ox,qdl,cut(TR("Arrows/WASD move  Space/J fire  P pause  R restart  Q quit",
"方向/WASD 移动 空格/J 开火 P 暂停 R 重开 Q 退出"),math.max(1,W0-ox+1)))
end
if qw.over then
qaj({
TR(" GAME OVER ","  游戏结束 "),
qw.reason,
TR("R restart  M menu  Q quit","R 重开  M 菜单  Q 退出"),
})
elseif qw.win then
local qcs
if qi=="basewar"or(qi=="raid"and qh)then
qcs=TR("Enemy HQ destroyed!","敌方基地已被摧毁!")
elseif qi=="raid"then
qcs=TR("HQ held until time up!","成功坚守到时间结束!")
else
qcs=TR("All 3 levels cleared!","已通关全部 3 关!")
end
qaj({
TR(" VICTORY! ","  胜利! "),
qcs,
TR("R restart  M menu  Q quit","R 重开  M 菜单  Q 退出"),
})
elseif qad then
qaj({
TR("  PAUSED  ","  已暂停  "),
TR("P resume  R restart  M menu  Q quit","P 继续  R 重开  M 菜单  Q 退出"),
})
end
bg(0)fg(0xFFFFFF)
g.flush()
end
local function qcj()
if not qa.alive then return false end
local nx,ny=qa.x+qay[qa.dir],qa.y+qaz[qa.dir]
if qaa(nx,ny,qa)then
qa.x,qa.y=nx,ny
return true
end
return false
end
local function qbz()
if not qa.alive or qa.shootCd>0 then return end
if qbf("p")>=(qa.maxBullets or 2)then return end
qca(qa,"p")
qa.shootCd=math.max(0.10,qbu*(qa.shootMul or 1)-(qa.power or 0)*0.02)
end
local function qck(c,k)
local ch=chof(c)
if k==1 or c==1 or c==27 or ch=="q"then
qbw=false
return
end
if ch=="r"then
qcl()
draw(now())
return
end
if ch=="m"and(qad or qw.over or qw.win)then
qbw=false
qdi=true
return
end
if ch=="p"then
if not qw.over and not qw.win then
qad=not qad
draw(now())
end
return
end
if qad or qw.over or qw.win then return end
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
if qcj()then qa.moveCd=qat*(qa.moveMul or 1)end
else
qa.queued=true
end
end
elseif ch==" "or c==32 or k==57 or ch=="j"then
qbz()
end
end
local function qdw(sel)
local bgc=qk and 0 or 0x0B1220
local function mc(c)if qk then return 0xFFFFFF end return c end
bg(bgc)fg(mc(0xFFFFFF))
g.fill(1,1,W0,H0," ")
local top=math.max(1,math.floor((H0-17)/2)+1)
local title=TR(" TANK WAR "," 像素坦克大战 ")
local tb=qk and 0xFFFFFF or 0xFFD166
local tf=qk and 0 or 0x0B1220
local tx=math.max(1,math.floor((W0-qaq(title))/2)+1)
bg(tb)fg(tf)
g.set(tx,top,title)
bg(bgc)
fg(mc(0x9CDCFE))
local sub=TR("Choose a game mode - each mode has its own difficulty",
"选择游戏模式 - 每个模式都有不同的难度")
g.set(math.max(1,math.floor((W0-qaq(sub))/2)+1),top+1,cut(sub,W0))
for i,key in ipairs(qe)do
local m=qec[key]
local name=LANG=="zh"and m.zh or m.en
local line=TR("%d. %-14s %s","%d. %-4s  %s",i,name,TR(m.descEn,m.descZh))
local y=top+3+(i-1)
local txt=cut("  "..(i==sel and"> "or"  ")..line,W0-1)
if i==sel then
local hb=qk and 0xFFFFFF or 0xFFD166
local hf=qk and 0 or 0x0B1220
bg(hb)fg(hf)
g.set(1,y,cut(txt..string.rep(" ",W0),W0))
bg(bgc)
else
fg(mc(0xE6EDF3))
g.set(1,y,txt)
end
end
fg(mc(0xFFD166))
g.set(2,top+10,cut(TR("BEST SCORE: %d","最高分: %d",qbt or 0),W0-2))
fg(mc(0x9CA3AF))
local ffText=ql and TR("ON","开启")or TR("OFF","关闭")
local qbo={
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
local infoStart=math.max(top+12,H0-8)
for i,l in ipairs(qbo)do
local y=infoStart+i-1
if y<=H0-2 then g.set(2,y,cut(l,W0-2))end
end
fg(mc(0xFFFFFF))
local hint=TR("Up/Down select   Enter/Space/1-6 choose mode   O settings   Q quit",
"上下选择   回车/空格/1-6 选择模式   O 设置   Q 退出")
if not qk then bg(0x1F2937)else bg(0)end
local hx=math.max(1,math.floor((W0-qaq(hint))/2)+1)
g.set(1,H0,cut(string.rep(" ",hx-1)..hint,W0))
bg(bgc)fg(0xFFFFFF)
g.flush()
end
local function qdx(sel)
local bgc=qk and 0 or 0x0B1220
local function mc(c)if qk then return 0xFFFFFF end return c end
bg(bgc)fg(mc(0xFFFFFF))
g.fill(1,1,W0,H0," ")
local top=math.max(1,math.floor((H0-14)/2)+1)
local m=qbv()
local mname=LANG=="zh"and m.zh or m.en
local title=TR(" %s - SELECT DIFFICULTY "," %s - 选择难度 ",mname)
local tb=qk and 0xFFFFFF or 0xFFD166
local tf=qk and 0 or 0x0B1220
local tx=math.max(1,math.floor((W0-qaq(title))/2)+1)
bg(tb)fg(tf)
g.set(tx,top,title)
bg(bgc)fg(mc(0x9CDCFE))
local sub=TR(m.descEn,m.descZh)
g.set(math.max(1,math.floor((W0-qaq(sub))/2)+1),top+1,cut(sub,W0))
for i,key in ipairs(qp)do
local d=m.diffs[key]
local name=LANG=="zh"and qda[key].zh or qda[key].en
local stats
if qi=="campaign"then
stats=TR("%d lives  Enemies %d/%d/%d  AI x%.2f  Active %d",
"%d 条命  敌人 %d/%d/%d  AI x%.2f  同屏 %d",
d.lives,d.totals[1],d.totals[2],d.totals[3],d.speed,d.maxActive)
elseif qi=="basewar"then
stats=TR("%d lives  HQ wall %d  AI x%.2f  Active %d",
"%d 条命  基地墙 %d  AI x%.2f  同屏 %d",
d.lives,d.wall,d.speed,d.maxActive)
elseif qi=="raid"then
stats=TR("%d lives  Time %ds  AI x%.2f  Active %d",
"%d 条命  限时 %d秒  AI x%.2f  同屏 %d",
d.lives,d.time,d.speed,d.maxActive)
else
stats=TR("%d lives  Start %d (+%d/wave)  AI x%.2f  Active %d",
"%d 条命  起始 %d (+%d/波)  AI x%.2f  同屏 %d",
d.lives,d.base or 4,d.inc or 2,d.speed,d.maxActive)
end
local line=TR("%d. %-6s %s","%d. %-4s  %s",i,name,stats)
local y=top+3+(i-1)
local txt=cut("  "..(i==sel and"> "or"  ")..line,W0-1)
if i==sel then
local hb=qk and 0xFFFFFF or 0xFFD166
local hf=qk and 0 or 0x0B1220
bg(hb)fg(hf)
g.set(1,y,cut(txt..string.rep(" ",W0),W0))
bg(bgc)
else
fg(mc(0xE6EDF3))
g.set(1,y,txt)
end
end
fg(mc(0xFFD166))
g.set(2,top+7,cut(TR("BEST SCORE: %d","最高分: %d",qbt or 0),W0-2))
fg(mc(0x9CA3AF))
local ffText=ql and TR("ON","开启")or TR("OFF","关闭")
local qbo={
TR("Goal: %s","目标: %s",qby()),
TR("Friendly fire on own HQ: %s (O settings in main menu)",
"自家基地友伤: %s (主菜单 O 设置)",ffText),
TR("Controls: arrows/WASD move, space/J fire, P pause, R restart, Q quit",
"操作: 方向键/WASD 移动, 空格/J 开火, P 暂停, R 重开, Q 退出"),
}
local infoStart=math.max(top+9,H0-6)
for i,l in ipairs(qbo)do
local y=infoStart+i-1
if y<=H0-2 then g.set(2,y,cut(l,W0-2))end
end
fg(mc(0xFFFFFF))
local hint=TR("Up/Down select   Enter/Space/1-3 start   Esc back   Q quit",
"上下选择   回车/空格/1-3 开始   Esc 返回   Q 退出")
if not qk then bg(0x1F2937)else bg(0)end
local hx=math.max(1,math.floor((W0-qaq(hint))/2)+1)
g.set(1,H0,cut(string.rep(" ",hx-1)..hint,W0))
bg(bgc)fg(0xFFFFFF)
g.flush()
end
local function qdy()
local sel=1
for i,key in ipairs(qp)do
if key==qy then sel=i end
end
while true do
qdx(sel)
local c,k=pk(0.1)
if c or k then
local ch=chof(c)
if k==1 or c==1 or c==27 or ch=="q"then return nil end
if k==200 or c==200 or ch=="w"or k==203 or c==203 or ch=="a"then
sel=sel>1 and sel-1 or#qp
elseif k==208 or c==208 or ch=="s"or k==205 or c==205 or ch=="d"then
sel=sel<#qp and sel+1 or 1
elseif ch=="1"then return qp[1]
elseif ch=="2"then return qp[2]
elseif ch=="3"then return qp[3]
elseif k==28 or k==156 or c==13 or c==28 or c==32 or k==57 or ch==" "then
return qp[sel]
end
end
end
end
local function qcn()
local bgc=qk and 0 or 0x0B1220
local function mc(c)if qk then return 0xFFFFFF end return c end
bg(bgc)fg(mc(0xFFFFFF))
g.fill(1,1,W0,H0," ")
local top=math.max(1,math.floor((H0-12)/2)+1)
local title=TR(" SETTINGS "," 设置 ")
local tb=qk and 0xFFFFFF or 0xFFD166
local tf=qk and 0 or 0x0B1220
local tx=math.max(1,math.floor((W0-qaq(title))/2)+1)
bg(tb)fg(tf)
g.set(tx,top,title)
bg(bgc)fg(mc(0x9CDCFE))
local sub=TR("Tank War options (saved to /tankwar.cfg)","坦克大战选项 (保存到 /tankwar.cfg)")
g.set(math.max(1,math.floor((W0-qaq(sub))/2)+1),top+1,cut(sub,W0))
local label=TR("Friendly fire on own HQ","自家基地友伤")
local state=ql and TR("ON","开启")or TR("OFF","关闭")
local row=TR("%s:  < %s >","%s:  < %s >",label,state)
local ry=top+4
local hb=qk and 0xFFFFFF or 0xFFD166
local hf=qk and 0 or 0x0B1220
local pad=math.max(0,math.floor((W0-qaq(row))/2))
bg(hb)fg(hf)
g.set(1,ry,cut(string.rep(" ",pad)..row..string.rep(" ",W0),W0))
bg(bgc)fg(mc(0xE6EDF3))
local qb={
TR("OFF (default): your bullets cannot destroy your own HQ.",
"关闭 (默认): 你的子弹不会摧毁自家基地。"),
TR("ON: your own bullets can destroy your HQ by mistake.",
"开启: 你的子弹可能误伤并摧毁自家基地。"),
}
for i,l in ipairs(qb)do
local y=ry+2+(i-1)
if y<H0 then
local px=math.max(1,math.floor((W0-qaq(l))/2)+1)
g.set(px,y,cut(l,W0))
end
end
fg(mc(0xFFFFFF))
local hint=TR("Left/Right/Enter/Space toggle   O/Esc back","左右/回车/空格 切换   O/Esc 返回")
if not qk then bg(0x1F2937)else bg(0)end
local hx=math.max(1,math.floor((W0-qaq(hint))/2)+1)
g.set(1,H0,cut(string.rep(" ",hx-1)..hint,W0))
bg(bgc)fg(0xFFFFFF)
g.flush()
end
local function qco()
while true do
qcn()
local c,k=pk(0.1)
if c or k then
local ch=chof(c)
if k==1 or c==1 or c==27 or ch=="o"or ch=="q"then return end
if ch=="a"or k==203 or c==203 or ch=="d"or k==205 or c==205
or ch==" "or c==32 or k==57 or k==28 or k==156 or c==13 or c==28 then
ql=not ql
qdn()
end
end
end
end
local function qcd(title,qb,hint)
local bgc=qk and 0 or 0x0B1220
local function mc(c)if qk then return 0xFFFFFF end return c end
bg(bgc)fg(mc(0xFFFFFF))
g.fill(1,1,W0,H0," ")
local top=math.max(1,math.floor((H0-(#qb+4))/2)+1)
local tb=qk and 0xFFFFFF or 0xFFD166
local tf=qk and 0 or 0x0B1220
bg(tb)fg(tf)
g.set(math.max(1,math.floor((W0-qaq(title))/2)+1),top,cut(title,W0))
bg(bgc)fg(mc(0xE6EDF3))
for i,l in ipairs(qb)do
local y=top+2+i-1
if y<H0 then g.set(math.max(1,math.floor((W0-qaq(l))/2)+1),y,cut(l,W0))end
end
if hint then
fg(mc(0x9CA3AF))
local y=math.min(H0-1,top+2+#qb+1)
g.set(math.max(1,math.floor((W0-qaq(hint))/2)+1),y,cut(hint,W0))
end
bg(bgc)fg(0xFFFFFF)
g.flush()
end
local function qcm()
local ok,m=pcall(fd,"modem")
if ok then return m end
return nil
end
local function qeh()
local ok,a=pcall(function()
if type(computer.address)=="function"then return computer.address()end
return computer.address
end)
if ok and a then return tostring(a)end
return"me"
end
local function qei(a,b)
if a>b then a,b=b,a end
local s=7
for i=1,#a do s=(s*31+a:byte(i))%2147483647 end
for i=1,#b do s=(s*31+b:byte(i))%2147483647 end
return s+1
end
local function qcr(sel,md)
local bgc=qk and 0 or 0x0B1220
local function mc(c)if qk then return 0xFFFFFF end return c end
bg(bgc)fg(mc(0xFFFFFF))
g.fill(1,1,W0,H0," ")
local top=math.max(1,math.floor((H0-14)/2)+1)
local title=TR(" LINK DUEL "," 联机对战 ")
local tb=qk and 0xFFFFFF or 0xFFD166
local tf=qk and 0 or 0x0B1220
local tx=math.max(1,math.floor((W0-qaq(title))/2)+1)
bg(tb)fg(tf)
g.set(tx,top,title)
bg(bgc)fg(mc(0x9CDCFE))
local sub=TR("1v1 tank duel against another computer","与另一台电脑 1v1 坦克对决")
g.set(math.max(1,math.floor((W0-qaq(sub))/2)+1),top+1,cut(sub,W0))
local links=qbv().links or{}
for i,l in ipairs(links)do
local name=LANG=="zh"and l.zh or l.en
local line=TR("%d. %-13s %s","%d. %-4s  %s",i,name,TR(l.descEn,l.descZh))
local y=top+3+(i-1)
local txt=cut("  "..(i==sel and"> "or"  ")..line,W0-1)
if i==sel then
local hb=qk and 0xFFFFFF or 0xFFD166
local hf=qk and 0 or 0x0B1220
bg(hb)fg(hf)
g.set(1,y,cut(txt..string.rep(" ",W0),W0))
bg(bgc)
else
fg(mc(0xE6EDF3))
g.set(1,y,txt)
end
end
fg(mc(md and 0x7FE7C4 or 0xFF6B6B))
local status
if md then
status=TR("Modem / network card detected - ready","已检测到网卡/调制解调器 - 可以联机")
else
status=TR("No network card! Install a modem / link card or cable between 2 PCs",
"未检测到网卡！请安装连接卡或用线缆连接两台电脑")
end
g.set(2,top+6,cut(status,W0-2))
fg(mc(0x9CA3AF))
local qbo={
TR("Online: both computers have a wireless network card on the same network.",
"在线联机：两台电脑都装有无线网卡并处于同一网络中。"),
TR("Offline: two computers linked by network/link card or direct cable.",
"离线直连：两台电脑通过网卡/连接卡或线缆直接相连。"),
TR("Both computers must run tankwar and pick Link Duel to meet in the arena.",
"两台电脑都需运行 tankwar 并进入联机对战，进入同一战场。"),
}
local infoStart=math.max(top+8,H0-6)
for i,l in ipairs(qbo)do
local y=infoStart+i-1
if y<=H0-2 then g.set(2,y,cut(l,W0-2))end
end
fg(mc(0xFFFFFF))
local hint=TR("Up/Down select   Enter/Space/1-2 choose   Esc back",
"上下选择   回车/空格/1-2 选择   Esc 返回")
if not qk then bg(0x1F2937)else bg(0)end
local hx=math.max(1,math.floor((W0-qaq(hint))/2)+1)
g.set(1,H0,cut(string.rep(" ",hx-1)..hint,W0))
bg(bgc)fg(0xFFFFFF)
g.flush()
end
local function qej()
local md=qcm()
local sel=(qbi=="offline")and 2 or 1
while true do
qcr(sel,md)
local c,k=pk(0.1)
if c or k then
local ch=chof(c)
if k==1 or c==1 or c==27 or ch=="q"then return nil end
if k==200 or c==200 or ch=="w"or k==203 or c==203 or ch=="a"then
sel=sel>1 and sel-1 or 2
elseif k==208 or c==208 or ch=="s"or k==205 or c==205 or ch=="d"then
sel=sel<2 and sel+1 or 1
elseif ch=="1"then return"online"
elseif ch=="2"then return"offline"
elseif k==28 or k==156 or c==13 or c==28 or c==32 or k==57 or ch==" "then
return sel==1 and"online"or"offline"
end
end
end
end
local function qeo()
local md=qcm()
local my=qeh()
if not md or not md.broadcast then
qcd(TR(" LINK DUEL - NO NETWORK CARD "," 联机对战 - 未检测到网卡 "),{
TR("Link Duel needs a modem / network card / link card on each computer.","联机对战需要每台电脑安装网卡/连接卡或调制解调器。"),
TR("Online: two wireless network cards; Offline: link card or direct cable between the two computers.","在线：两台电脑各装无线网卡；离线：用连接卡或线缆直连两台电脑。"),
},TR("Esc/Q back","Esc/Q 返回"))
while true do
local c,k=pk(0.2)
if c then
local ch=chof(c)
if k==1 or c==1 or c==27 or ch=="q"or k==28 or c==13 or k==57 or ch==" "then break end
end
end
return
end
pcall(md.open,qu)
local peer,peerId=nil,nil
local function qew(cb)
local s1,s2,s3,s4,s5,s6,s7,s8,s9,s10,s11=computer.pullSignal(0.04)
if s1=="modem_message"and s4==qu and s6=="TW2"and s3 and tostring(s3)~=my then
cb(s7,s8,s9,s10,s11,tostring(s3))
return nil,nil
elseif s1=="key_down"then
local c,k=s3,s4
if(not c or c==0)and k then c=qdh[k]or c end
return c,k
end
return nil,nil
end
local qdd,qeq=-1,-1
local qep=qbi=="online"and TR("Online match","在线联机")or TR("Offline cable","离线直连")
while not peer do
local t=now()
if t-qeq>=0.25 then
qeq=t
pcall(md.broadcast,qu,"TW2","J",my)
end
if t-qdd>=0.15 then
qdd=t
qcd(TR(" LINK DUEL - %s "," 联机对战 - %s ",qep),{
TR("Waiting for opponent on port %d...","正在等待对手接入 (端口 %d)...",qu),
TR("Start Link Duel on the other computer to join the arena.","请在另一台电脑上也进入联机对战。"),
TR("Network card / link card or cable must connect the two computers.","两台电脑需装有网卡/连接卡或用线缆连接。"),
},TR("Esc/Q cancel","Esc/Q 取消"))
end
local ch,kc=qew(function(typ,p1,p2,p3,p4,from)
peer,peerId=from,tostring(p1 or from)
end)
if ch and(kc==1 or ch==1 or ch==27 or chof(ch)=="q")then
pcall(md.close,qu)
return
end
end
math.randomseed(qei(my,peerId))
qeb(1)
for y=1,qv do
for x=1,qae do
local c=map[y][x]
if c==1 then
map[y][x]=2
bhp[y][x]=0
elseif c==3 or c==4 then
map[y][x]=0
end
end
end
for dx=-1,1 do
for dy=0,1 do
if qg(qz+dx,qv-dy)then map[qv-dy][qz+dx]=0 end
if qg(hqX+dx,1+dy)then map[1+dy][hqX+dx]=0 end
end
end
local me={x=qz,y=qv,dir=1,hp=5,alive=true,invuln=0,moveAt=0,shootAt=0}
local foe={x=hqX,y=1,dir=2,hp=5,alive=true}
qd,qc={},{}
qax=0
local qau=true
local qt=nil
local qdc=now()
local function qev(...)
pcall(md.broadcast,qu,"TW2",...)
end
local function qaw()
qev("P",me.x,me.y,me.dir,me.hp,me.alive and 1 or 0)
end
local function qek()
local s1,s2,s3,s4,s5,s6,s7,s8,s9,s10,s11,s12=computer.pullSignal(0.03)
if s1=="modem_message"and s4==qu and s6=="TW2"and s3 and tostring(s3)==peer then
qdc=now()
if s7=="P"then
foe.x,foe.y,foe.dir=tonumber(s8)or foe.x,tonumber(s9)or foe.y,tonumber(s10)or foe.dir
foe.hp=tonumber(s11)or foe.hp
foe.alive=(tonumber(s12)or 1)>0
elseif s7=="H"and me.alive then
if now()>=(me.invuln or 0)then
me.invuln=now()+0.4
me.hp=me.hp-1
qm(me.x,me.y,true)
if me.hp<=0 then
me.hp=0
me.alive=false
end
qaw()
end
end
return nil,nil
elseif s1=="key_down"then
local c,k=s3,s4
if(not c or c==0)and k then c=qdh[k]or c end
return c,k
end
return nil,nil
end
local function qeu()
bg(0)fg(0xFFFFFF)
g.fill(1,1,W0,H0," ")
local lm=qbi=="online"and TR("Online","在线")or TR("Offline","离线")
local hud=TR(" LINK DUEL [%s]  YOU %d HP  RIVAL %d HP  BEST %d",
" 联机对战 [%s]  你 %d 血  对手 %d 血  最高 %d",lm,me.hp,foe.hp,qbt)
bg(0)fg(qk and 0xFFFFFF or 0xFFD166)
g.set(ox,qes,cut(hud,math.max(1,W0-ox+1)))
local lineColor=qk and 0xFFFFFF or 0x5C9CFF
bg(0)fg(lineColor)
local hline="+"..string.rep("-",qae*2).."+"
g.set(ox,qbh,hline)
g.set(ox,oy+qv,hline)
for y=oy,oy+qv-1 do
g.set(ox,y,"|")
g.set(ox+qae*2+1,y,"|")
end
for y=1,qv do
for x=1,qae do
if map[y][x]==2 then
local b,f=qaf(0x6E7781,0xF0F4F8)
qs(x,y,"[]",b,f)
else
local b,f=qaf(0x0E1620,0x0E1620)
qs(x,y,"  ",b,f)
end
end
end
if me.alive then
local b,f=qaf(0x2ECC71,0x06130B)
qs(me.x,me.y,"@"..DIR_CH[me.dir],b,f)
end
if foe.alive then
local b,f=qaf(0xE74C3C,0xFFFFFF)
qs(foe.x,foe.y,"X"..DIR_CH[foe.dir],b,f)
end
for _,b in ipairs(qd)do
if qg(b.x,b.y)then
local bb,bf=qaf(0x0E1620,0x7FE7C4)
qs(b.x,b.y," *",bb,bf)
end
end
for _,ex in ipairs(qc)do
if qg(ex.x,ex.y)then
local bb,bf
if qk then bb,bf=0xFFFFFF,0 else bb,bf=0xFF8C42,0x1A0E03 end
qs(ex.x,ex.y,ex.t>0.13 and"**"or"()",bb,bf)
end
end
for y=1,qv do
local sy=oy+y-1
for x=1,qae do
local c=qdt[y][x]
bg(c[2])fg(c[3])
g.set(ox+1+(x-1)*2,sy,c[1])
end
end
bg(0)fg(0xFFFFFF)
local msg=qt and qt.hint or TR("Arrows/WASD move   Space/J fire   Esc/Q quit",
"方向键/WASD 移动   空格/J 开火   Esc/Q 退出")
bg(0)fg(qk and 0xFFFFFF or 0xE6EDF3)
g.set(ox,qds,cut(msg,math.max(1,W0-ox+1)))
if qt then
qaj({
qt.title,
qt.sub,
TR("M menu  Q quit","M 菜单  Q 退出"),
})
end
bg(0)fg(0xFFFFFF)
g.flush()
end
qaw()
local qam,qdb=now(),now()
local qbq=true
while qau do
local c,k=qek()
if c or k then
local ch=chof(c)
if k==1 or c==1 or c==27 or ch=="q"then
qau=false
elseif qt then
if ch=="m"or k==28 or k==156 or c==13 or c==28 or tostring(ch)==" "then
qau=false
end
else
local dir
if k==200 or c==200 or ch=="w"then dir=1
elseif k==208 or c==208 or ch=="s"then dir=2
elseif k==203 or c==203 or ch=="a"then dir=3
elseif k==205 or c==205 or ch=="d"then dir=4
end
if dir then
if me.alive then
me.dir=dir
qbq=true
if now()>=me.moveAt then
local nx,ny=me.x+qay[dir],me.y+qaz[dir]
if qg(nx,ny)and map[ny][nx]==0
and not(foe.alive and foe.x==nx and foe.y==ny)then
me.x,me.y=nx,ny
end
me.moveAt=now()+0.10
end
end
elseif ch==" "or c==32 or k==57 or ch=="j"then
if me.alive and now()>=me.shootAt then
local cnt=0
for _,b in ipairs(qd)do if b.owner=="p"then cnt=cnt+1 end end
if cnt<3 then
qd[#qd+1]={x=me.x,y=me.y,dir=me.dir,speed=1,owner="p"}
me.shootAt=now()+0.28
end
end
end
end
end
local t=now()
if t>=qam and not qt then
qam=t+qap
local keep={}
for _,b in ipairs(qd)do
local nx,ny=b.x+qay[b.dir],b.y+qaz[b.dir]
local gone=(not qg(nx,ny))or map[ny][nx]~=0
b.x,b.y=nx,ny
if not gone and foe.alive and foe.x==nx and foe.y==ny then
gone=true
qm(nx,ny,true)
qev("H",my)
end
if not gone then keep[#keep+1]=b end
end
qd=keep
for i=#qc,1,-1 do
local ex=qc[i]
ex.t=ex.t-qap
if ex.t<=0 then table.remove(qc,i)end
end
if me.alive and not foe.alive then
qbd(500)
qt={title=TR(" VICTORY! ","  胜利! "),sub=TR("Rival tank destroyed!","对手坦克已被击毁!"),
hint=TR("You win! M menu  Q quit","你赢了! M 菜单  Q 退出")}
qag()
qaw()
elseif not me.alive and foe.alive then
qt={title=TR(" GAME OVER ","  游戏结束 "),sub=TR("Your tank was destroyed!","你的坦克被摧毁了!"),
hint=TR("M menu  Q quit","M 菜单  Q 退出")}
elseif not me.alive and not foe.alive then
qt={title=TR(" DRAW ","  平局 "),sub=TR("Both tanks destroyed!","双方同归于尽!"),
hint=TR("M menu  Q quit","M 菜单  Q 退出")}
elseif t-qdc>5 then
qt={title=TR(" CONNECTION LOST ","  连接中断 "),sub=TR("No response from rival","对手无响应"),
hint=TR("M menu  Q quit","M 菜单  Q 退出")}
end
if not qt and(qbq or t>=qdb)then
qbq=false
qdb=t+0.15
qaw()
end
end
qeu()
end
pcall(md.close,qu)
end
local function qdz()
local sel=1
for i,key in ipairs(qe)do
if key==qi then sel=i end
end
while true do
qdw(sel)
local c,k=pk(0.1)
if c or k then
local ch=chof(c)
if k==1 or c==1 or c==27 or ch=="q"then return nil end
if ch=="o"then
qco()
elseif k==200 or c==200 or ch=="w"then
sel=sel>1 and sel-1 or#qe
elseif k==208 or c==208 or ch=="s"then
sel=sel<#qe and sel+1 or 1
elseif k==203 or c==203 or ch=="a"then
sel=sel>1 and sel-1 or#qe
elseif k==205 or c==205 or ch=="d"then
sel=sel<#qe and sel+1 or 1
elseif ch=="1"then return qe[1]
elseif ch=="2"then return qe[2]
elseif ch=="3"then return qe[3]
elseif ch=="4"then return qe[4]
elseif ch=="5"then return qe[5]
elseif ch=="6"then return qe[6]
elseif k==28 or k==156 or c==13 or c==28 or c==32 or k==57 or ch==" "then
return qe[sel]
end
end
end
end
D.tankwar=function()
if not qer()then
W(TR("screen too small (need 40x14)\n","屏幕太小 (需要 40x14)\n"))
return
end
g=UI.canvas()
qk=(UI and UI.mono and UI.mono())or false
qea()
qem()
while true do
local qao=qdz()
if not qao then break end
qi=qao
if qi=="link"then
local lm=qej()
if lm then
qbi=lm
qeo()
qag()
end
else
local df=qdy()
if df then
qy=df
qdn()
qcl()
draw(now())
qbw=true
qdi=false
local qam=now()
while qbw do
if qad or qw.over or qw.win then
local c,k=pk(0.1)
if c or k then qck(c,k)end
else
local t=now()
if t>=qam then
tick()
draw(t)
qam=t+qap
end
local wt=qam-now()
if wt<0 then wt=0 end
local c,k=pk(wt)
if c or k then qck(c,k)end
end
end
qag()
if not qdi then break end
end
end
end
bg(0)fg(0xFFFFFF)
clr()
W(TR("tankwar: closed","tankwar: 已关闭")..TR("  level ","  关卡 ")..tostring(qab or 1)..
TR("  score ","  分数 ")..tostring(qax or 0)..TR("  best ","  最高 ")..tostring(qbt or 0).."\n")
end
