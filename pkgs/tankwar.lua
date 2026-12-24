-- tankwar 1.16 (minified to save space)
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
if qsz and qsz.qnGc then qsz.qnGc()end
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
raid={en="Blitz War",zh="闪击战",
descEn="One base, random role each round: defender 5 tanks, attacker 3; win to continue, lose to end",descZh="单基地随机攻防：守方5辆、攻方3辆；每局胜利继续，失败结束",
diffs={
easy={speed=0.90,shoot=1.20,maxActive=3,wall=4,spawn=1.10},
normal={speed=1.00,shoot=1.00,maxActive=3,wall=3,spawn=1.00},
hard={speed=1.10,shoot=0.80,maxActive=4,wall=2,spawn=0.85},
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
descEn="Up to 4 players: online or offline, Create/Join a room",descZh="最多 4 人联机：在线或离线，可创建/加入房间",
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
local qsz={qi="campaign",qy="normal",ql=false,qah=0,qh=false,raidRound=1,raidStreak=1,roundClearT=0,qcc=0,qbj=1,qav=1,qbx=2,qbi="online",qw={over=false,win=false,reason=""},qee=0,qinfo=false}
local msg
local function now()
if computer and computer.uptime then return computer.uptime()end
qsz.qee=qsz.qee+qap
return qsz.qee
end
local function qn(s,t)
msg=s or""
qsz.qed=t or 2.0
end
local function qg(x,y)
return x>=1 and x<=qsz.qae and y>=1 and y<=qsz.qv
end
local function qbe(x,y,hp)
if qg(x,y)then
qsz.map[y][x]=1
qsz.bhp[y][x]=hp or 2
end
end
local function qbv()
return qec[qsz.qi]or qec.campaign
end
local function cur()
local m=qbv()
return(m.diffs or{})[qsz.qy]or(m.diffs and m.diffs.normal)or{}
end
local function qdq()
local d=qbv()
return LANG=="zh"and d.zh or d.en
end
local function qdr()
local d=qda[qsz.qy]or qda.normal
return LANG=="zh"and d.zh or d.en
end
local function qal()return qsz.qi=="endless"or qsz.qi=="growth"end
local function qen()return qal()or qsz.qi=="basewar"or qsz.qi=="raid"end
local function qbp()return qsz.qi=="basewar"or qsz.qi=="raid"end
local function qdu(key)
for _,k in ipairs(qe)do if k==key then return true end end
return false
end
local qau="https://m.zip132sy.asia/tankwar"
local function qem()
local ok,d=pcall(R,"/tankwar.cfg")
if not ok or type(d)~="string"then return end
local ff=d:match("friendly_fire%s*=%s*(%d)")
if ff then qsz.ql=(ff=="1")end
local m=d:match("mode%s*=%s*([%w_]+)")
if m and qdu(m)then qsz.qi=m end
local df=d:match("difficulty%s*=%s*([%w_]+)")
if df and qda[df]then qsz.qy=df end
local sv=d:match("server%s*=%s*([^%s]+)")
if sv and#sv>4 then qau=sv end
end
local function qdn()
pcall(V,"/tankwar.cfg","friendly_fire="..(qsz.ql and"1"or"0")..
"\nmode="..tostring(qsz.qi).."\ndifficulty="..tostring(qsz.qy).."\nserver="..tostring(qau).."\n")
end
local function qbd(n)
qsz.qax=qsz.qax+n
if qsz.qax>qsz.qbt then qsz.qbt=qsz.qax end
end
local function qea()
qsz.qbt=qsz.qbt or 0
local ok,d=pcall(R,"/tankwar.hs")
if ok and type(d)=="string"then
local n=tonumber((d:match("^%s*(%-?%d+)")or""))
if n and n>0 then qsz.qbt=math.floor(n)end
end
end
local function qag()
pcall(V,"/tankwar.hs",tostring(qsz.qbt or 0).."\n")
end
local function qer()
qsz.qak=(W0>=76)and 15 or 0
local maxInner=W0-2-(qsz.qak>0 and(qsz.qak+1)or 0)
qsz.qae=math.min(31,math.max(11,math.floor(maxInner/2)))
qsz.qv=math.min(19,math.max(8,H0-5))
if W0<40 or H0<14 then return false end
qsz.qdj=qsz.qae*2+2
local groupW=qsz.qdj+(qsz.qak>0 and(qsz.qak+1)or 0)
qsz.ox=math.max(1,math.floor((W0-groupW)/2)+1)
local twoHints=(qsz.qv+6<=H0)
local totalH=qsz.qv+(twoHints and 6 or 5)
local topY=math.max(1,math.floor((H0-totalH)/2)+1)
qsz.qes=topY
qsz.qbh=topY+1
qsz.oy=topY+2
qsz.qds=qsz.oy+qsz.qv+1
qsz.qdl=qsz.qds+1
qsz.qdm=twoHints and(qsz.qds+2)or nil
if qsz.qak>0 then
qsz.qdk=qsz.ox+qsz.qdj+1
if qsz.qdk+qsz.qak-1>W0 then qsz.qak=0 end
end
qsz.qdt={}
for y=1,qsz.qv do
qsz.qdt[y]={}
for x=1,qsz.qae do qsz.qdt[y][x]={"  ",0,0xFFFFFF}end
end
return true
end
local function qeb(lv)
qsz.map,qsz.bhp={},{}
for y=1,qsz.qv do
qsz.map[y],qsz.bhp[y]={},{}
for x=1,qsz.qae do qsz.map[y][x],qsz.bhp[y][x]=0,0 end
end
qsz.hqX=math.floor((qsz.qae+1)/2)
qsz.hqY=qsz.qv
qsz.qef,qsz.qeg=nil,nil
qsz.qz=math.max(2,qsz.hqX-4)
qsz.qbn=qsz.qv
qsz.qo={
{x=3,y=1},
{x=qsz.hqX,y=1},
{x=math.max(4,qsz.qae-2),y=1},
}
local enemyBase=(qsz.qi=="basewar")or(qsz.qi=="raid"and qsz.qh)
local ownBase=not(qsz.qi=="raid"and qsz.qh)
if enemyBase then
qsz.qef,qsz.qeg=qsz.hqX,2
qsz.qo={
{x=3,y=1},
{x=math.max(4,qsz.qae-2),y=1},
}
end
local qac={}
local function reserve(cx,cy,r)
for yy=cy-r,cy+r do
if yy>=1 and yy<=qsz.qv then
qac[yy]=qac[yy]or{}
for xx=cx-r,cx+r do
if xx>=1 and xx<=qsz.qae then qac[yy][xx]=true end
end
end
end
end
reserve(qsz.hqX,qsz.hqY,2)
reserve(qsz.qz,qsz.qbn,1)
if enemyBase then reserve(qsz.qef,qsz.qeg,2)end
for _,sp in ipairs(qsz.qo)do reserve(sp.x,1,1)end
for by=2,qsz.qv-1,3 do
for bx=2,qsz.qae-1,3 do
if math.random()<0.78 then
local w=math.random(1,2)
local h=math.random(1,2)
local water=(lv>=2)and math.random()<(0.12+(lv-2)*0.04)
for yy=by,math.min(qsz.qv-1,by+h-1)do
for xx=bx,math.min(qsz.qae-1,bx+w-1)do
if not(qac[yy]and qac[yy][xx])then
if water then
qsz.map[yy][xx]=4
qsz.bhp[yy][xx]=0
else
qbe(xx,yy,2)
end
end
end
end
if not water and math.random()<0.14+(lv-1)*0.04 then
local sx,sy=bx,by
if not(qac[sy]and qac[sy][sx])then qsz.map[sy][sx]=2 end
end
end
end
end
for dx=-1,1 do
if qg(qsz.qz+dx,qsz.qv)then qsz.map[qsz.qv][qsz.qz+dx]=0 end
for _,sp in ipairs(qsz.qo)do
if qg(sp.x+dx,1)then qsz.map[1][sp.x+dx]=0 end
end
end
if qg(qsz.qz,qsz.qv-1)then qsz.map[qsz.qv-1][qsz.qz]=0 end
for _,sp in ipairs(qsz.qo)do
if qg(sp.x,2)then qsz.map[2][sp.x]=0 end
end
local qcq=cur().wall or 3
if ownBase then
qsz.map[qsz.hqY][qsz.hqX]=3
for _,d in ipairs(qcz)do
qbe(qsz.hqX+d[1],qsz.hqY+d[2],qcq)
end
end
if enemyBase then
qsz.map[qsz.qeg][qsz.qef]=5
for _,d in ipairs(qdv)do
qbe(qsz.qef+d[1],qsz.qeg+d[2],qcq)
end
end
end
local function qcp(x,y,ignore)
if qsz.qa and qsz.qa.alive and qsz.qa~=ignore and qsz.qa.x==x and qsz.qa.y==y then
return qsz.qa
end
for _,e in ipairs(qsz.qj or{})do
if e~=ignore and e.x==x and e.y==y then return e end
end
return nil
end
local function qaa(x,y,tank)
if not qg(x,y)then return false end
if qsz.map[y][x]~=0 then return false end
if qcp(x,y,tank)then return false end
return true
end
local function qbf(owner)
local n=0
for _,b in ipairs(qsz.qd or{})do
if b.owner==owner then n=n+1 end
end
return n
end
local function qca(tank,owner)
if not qsz.qd then qsz.qd={}end
local power=(owner=="p")and(qsz.qa.power or 0)or 0
qsz.qd[#qsz.qd+1]={
x=tank.x,y=tank.y,dir=tank.dir,owner=owner,
power=power,speed=(owner=="p"and power>=1)and 2 or 1,
}
end
local function qbg(reason)
if qsz.qw.over or qsz.qw.win then return end
qsz.qw.over=true
qsz.qw.reason=reason
qsz.qad=false
qag()
end
local function qrx()
if qsz.qw.over or qsz.qw.win or qsz.roundClearT>0 then return end
qsz.roundClearT=1.6
qbd(500)
qag()
qn(TR("Round clear! Next round starting...","本局胜利! 下一回合即将开始..."),1.6)
end
local function qbb(lv)
qsz.qab=lv
qeb(lv)
qsz.qj={}
qsz.qd={}
qsz.qq={}
qsz.qc={}
qsz.qah=0
local dc=cur()
if qal()then
qsz.qai=(dc.base or 4)+(lv-1)*(dc.inc or 2)
elseif qsz.qi=="basewar"then
qsz.qai=99999
elseif qsz.qi=="raid"then
qsz.qai=qsz.qh and 5 or 3
qsz.qar=qsz.qh and 3 or 5
else
qsz.qai=(dc.totals and dc.totals[lv])or(qbc[lv]and qbc[lv].total)or 8
end
qsz.qr=nil
qsz.qx=0.35
qsz.qa={
x=qsz.qz,y=qsz.qbn,dir=1,alive=true,power=0,shield=0,
invuln=1.4,moveCd=0,shootCd=0,queued=false,respawnT=0,
growth=qsz.qcc,moveMul=qsz.qbj,shootMul=qsz.qav,maxBullets=qsz.qbx,
}
if qsz.qi=="basewar"then
qn(TR("Destroy enemy base (EH) and protect your HQ!","摧毁敌方基地 (EH) 并守住己方基地!"),2.5)
elseif qsz.qi=="raid"then
if qsz.qh then
qn(TR("Blitz R%d: You are ATTACKER (3 tanks) - destroy enemy EH!","闪击战 第%d局: 你是进攻方(3辆坦克) - 摧毁敌方基地!",qsz.raidRound),2.8)
else
qn(TR("Blitz R%d: You are DEFENDER (5 tanks) - protect HQ and destroy 3 attackers!","闪击战 第%d局: 你是防守方(5辆坦克) - 守住基地并消灭3辆进攻坦克!",qsz.raidRound),2.8)
end
elseif qsz.qi=="growth"then
qn(TR("Wave %d - eat pickups to grow stronger!","第 %d 波 - 吃道具壮大自己!",lv),2.5)
elseif qsz.qi=="endless"then
qn(TR("Wave %d - survive!","第 %d 波 - 活下去!",lv),2.5)
else
qn(TR("Level %d - clear all enemy tanks!","第 %d 关 - 消灭所有敌人!",lv))
end
end
local function qcl()
qsz.qax=0
qsz.qar=cur().lives or 3
qsz.qcc,qsz.qbj,qsz.qav,qsz.qbx=0,1,1,2
if qsz.qi=="raid"then qsz.qh=math.random()<0.5; qsz.raidRound=1; qsz.raidStreak=1; qsz.roundClearT=0 end
qsz.qw.over,qsz.qw.win,qsz.qw.reason=false,false,""
qsz.qad=false
qbb(1)
end
local function qet()
if qsz.qi~="growth"or not qsz.qa then return end
qsz.qcc=qsz.qcc+1
local n=qsz.qcc
qsz.qbj=math.max(0.45,1-(n-1)*0.05)
qsz.qav=math.max(0.42,1-(n-1)*0.055)
qsz.qbx=math.min(6,2+math.floor(n/3))
qsz.qa.growth,qsz.qa.moveMul,qsz.qa.shootMul,qsz.qa.maxBullets=n,qsz.qbj,qsz.qav,qsz.qbx
qsz.qa.power=math.max(qsz.qa.power or 0,math.min(4,math.floor(n/2)))
if n%4==0 then qsz.qar=math.min(9,qsz.qar+1)end
qn(TR("Growth Lv%d! Speed/Fire up","养成 Lv%d! 速度与火力提升",n),1.8)
end
local function qbm()
local sx,sy=qsz.qz,qsz.qbn
if not qg(sx,sy)or qsz.map[sy][sx]~=0 then
qsz.qa.respawnT=0.2
return
end
local seen={}
local list={{sx,sy}}
seen[sy*qsz.qae+sx]=true
local qi=1
while qi<=#list do
local cx,cy=list[qi][1],list[qi][2]
qi=qi+1
local nb={{cx-1,cy},{cx+1,cy},{cx,cy-1},{cx,cy+1}}
for _,c in ipairs(nb)do
local nx,ny=c[1],c[2]
if qg(nx,ny)and qsz.map[ny][nx]==0 then
local key=ny*qsz.qae+nx
if not seen[key]then
seen[key]=true
list[#list+1]={nx,ny}
end
end
end
end
local function qscore(x,y)
if qsz.map[y][x]~=0 or qcp(x,y,qsz.qa)then return nil end
for _,b in ipairs(qsz.qd or{})do
if b.owner~="p"and b.x==x and b.y==y then return nil end
end
local de=99
for _,e in ipairs(qsz.qj or{})do
local d=math.abs(e.x-x)+math.abs(e.y-y)
if d<de then de=d end
end
local db=99
local aligned=false
for _,b in ipairs(qsz.qd or{})do
if b.owner~="p"then
local d=math.abs(b.x-x)+math.abs(b.y-y)
if d<db then db=d end
if(b.dir==3 and b.y==y and b.x>x and b.x-x<=9)
or(b.dir==4 and b.y==y and b.x<x and x-b.x<=9)
or(b.dir==1 and b.x==x and b.y>y and b.y-y<=9)
or(b.dir==2 and b.x==x and b.y<y and y-b.y<=9)then aligned=true end
end
end
local sc=math.min(de,12)*12+math.min(db,8)*5
if aligned then sc=sc-55 end
if de<=1 then sc=sc-120 elseif de<=2 then sc=sc-60 elseif de<=3 then sc=sc-25 end
return sc
end
local bx,by,best=nil,nil,nil
local spawnScore=qscore(sx,sy)
if spawnScore and spawnScore>=75 then
bx,by,best=sx,sy,spawnScore
else
for _,c in ipairs(list)do
local x,y=c[1],c[2]
local sc=qscore(x,y)
if sc then
if not bx or sc>best or(sc==best and(math.abs(x-sx)+math.abs(y-sy)<math.abs(bx-sx)+math.abs(by-sy)))then
bx,by,best=x,y,sc
end
end
end
end
if not bx then
if not qcp(sx,sy,qsz.qa)then bx,by=sx,sy end
end
if not bx then
qsz.qa.respawnT=0.2
return
end
qsz.qa.x,qsz.qa.y=bx,by
qsz.qa.dir=1
qsz.qa.alive=true
qsz.qa.invuln=0
qsz.qa.shield=math.max(3,qsz.qa.shield or 0)
qsz.qa.moveCd,qsz.qa.shootCd,qsz.qa.queued=0,0,false
qn(TR("Respawned safely! 3s shield","已在安全位置重生! 3秒护盾"))
end
local function qdp()
if not qsz.qa.alive or qsz.qa.invuln>0 or(qsz.qa.shield or 0)>0 then return end
qsz.qm(qsz.qa.x,qsz.qa.y,true)
qsz.qar=qsz.qar-1
qsz.qa.alive=false
if qsz.qar<=0 then
qbg(TR("Your tank was destroyed!","你的坦克被摧毁了!"))
else
qsz.qa.respawnT=1.2
qn(TR("Tank destroyed! Respawning...","坦克被击毁! 正在重生..."))
end
end
local function qcu(e)
for i=1,#qsz.qj do
if qsz.qj[i]==e then
table.remove(qsz.qj,i)
return
end
end
end
local function qel(x,y)
for _,e in ipairs(qsz.qj)do
if e.x==x and e.y==y then return e end
end
return nil
end
qsz.qm=function(x,y,big)
if not qsz.qc then qsz.qc={}end
qsz.qc[#qsz.qc+1]={x=x,y=y,t=big and 0.30 or 0.20}
if#qsz.qc>16 then table.remove(qsz.qc,1)end
end
local function qdf()
local maxB=(qsz.qi=="growth")and 3 or 1
if qsz.qq and#qsz.qq>=maxB then return false end
local qcb=qbr[math.random(#qbr)]
for _=1,80 do
local x,y=math.random(1,qsz.qae),math.random(1,qsz.qv)
if qsz.map[y][x]==0 and not qcp(x,y,nil)then
qsz.qq=qsz.qq or{}
qsz.qq[#qsz.qq+1]={x=x,y=y,kind=qcb,ttl=(qsz.qi=="growth")and 20 or 14}
return true
end
end
return false
end
local function qde(qcb)
if qcb=="shield"then
qsz.qa.shield=8
qn(TR("Shield +8s!","护盾 +8秒!"))
elseif qcb=="life"then
qsz.qar=math.min(9,qsz.qar+1)
qn(TR("Extra life +1!","生命 +1!"))
elseif qcb=="bomb"then
if#qsz.qj>0 then
for _,e in ipairs(qsz.qj)do
qsz.qm(e.x,e.y,true)
qbd(e.type.score)
end
qsz.qj={}
qn(TR("Bomb! All enemies destroyed","炸弹! 全部敌人已消灭"))
else
qn(TR("Bomb! No enemies","炸弹! 场上没有敌人"))
end
elseif qcb=="freeze"then
qsz.qah=4
qn(TR("Enemies frozen 4s!","敌人冰冻 4秒!"))
elseif qcb=="repair"then
if qsz.qi=="raid"and qsz.qh then
qn(TR("No own base to repair!","进攻方没有己方基地可修复!"))
else
local qcq=cur().wall or 3
qsz.map[qsz.hqY][qsz.hqX]=3
for _,d in ipairs(qcz)do
local x,y=qsz.hqX+d[1],qsz.hqY+d[2]
if not qcp(x,y,nil)then qbe(x,y,qcq)end
end
qn(TR("HQ walls repaired!","基地围墙已修复!"))
end
elseif qcb=="power"then
qsz.qa.power=math.min(qsz.qi=="growth"and 4 or 2,(qsz.qa.power or 0)+1)
qn(TR("Firepower Lv%d!","火力升级到 Lv%d!",qsz.qa.power))
end
if qsz.qi=="growth"then qet()end
qsz.qm(qsz.qa.x,qsz.qa.y,false)
end
local function qct(e)
e.hp=e.hp-1
if e.hp<=0 then
qcu(e)
qsz.qm(e.x,e.y,true)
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
local cell=qsz.map[ny][nx]
if cell==1 then
qsz.bhp[ny][nx]=(qsz.bhp[ny][nx]or 1)-1
if qsz.bhp[ny][nx]<=0 then
qsz.map[ny][nx]=0
qsz.bhp[ny][nx]=0
end
return true
elseif cell==2 then
if b.owner=="p"and(b.power or 0)>=2 then
qsz.map[ny][nx]=0
qsz.bhp[ny][nx]=0
end
return true
elseif cell==3 then
if b.owner=="p"and not qsz.ql then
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
qsz.map[ny][nx]=0
qsz.qm(nx,ny,true)
if qsz.qi=="raid"then
qrx()
else
qbd(1000)
qsz.qw.win=true
qsz.qad=false
qag()
end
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
elseif qsz.qa.alive and qsz.qa.x==nx and qsz.qa.y==ny then
if qsz.qa.invuln<=0 and(qsz.qa.shield or 0)<=0 then qdp()end
return true
end
return false
end
local function qcf()
local qfp={}
for i=1,#qsz.qd do
local b=qsz.qd[i]
local steps=math.max(1,b.speed or 1)
local gone=false
for _=1,steps do
if qbk(b)then
gone=true
break
end
if qsz.qw.over then
gone=true
break
end
end
if gone then qfp[i]=true end
end
for i=1,#qsz.qd do
if not qfp[i]then
for j=i+1,#qsz.qd do
if not qfp[j]then
local a,b=qsz.qd[i],qsz.qd[j]
if a.owner~=b.owner and a.x==b.x and a.y==b.y then
qfp[i],qfp[j]=true,true
end
end
end
end
end
local keep={}
for i=1,#qsz.qd do
if not qfp[i]then keep[#keep+1]=qsz.qd[i]end
end
qsz.qd=keep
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
for i=1,#qsz.qo do order[i]=i end
for i=#order,2,-1 do
local j=math.random(i)
order[i],order[j]=order[j],order[i]
end
for _,idx in ipairs(order)do
local sp=qsz.qo[idx]
if sp and qaa(sp.x,sp.y,nil)then
local qcb=qch(qsz.qab)
local qbo=qcy[qcb]
qsz.qj[#qsz.qj+1]={
kind=qcb,type=qbo,x=sp.x,y=sp.y,dir=2,
hp=qbo.hp,maxhp=qbo.hp,invuln=0.6,
assault=(qsz.qi=="basewar")and(math.random()<0.5)or false,
moveT=math.random()*0.15,shootCd=0.7+math.random()*1.2,
}
return true
end
end
return false
end
local function qbs(e)
if qsz.qi=="defense"then return"base"end
if qsz.qi=="basewar"then return e.assault and"base"or"player"end
if qsz.qi=="raid"then
if qsz.qh then return"player"else return"base"end
end
return e.type.target
end
local function qcv()
if qsz.qai<=0 then return end
local mc=cur()
local maxActive=math.min(mc.maxActive or 3,5)
if qsz.qae<24 then maxActive=math.min(maxActive,2)end
if#qsz.qj>=maxActive then return end
qsz.qx=qsz.qx-qap
if qsz.qx>0 then return end
local every
if qen()then
every=math.max(0.75,1.9-(qsz.qab-1)*0.10)
else
every=(qbc[qsz.qab]and qbc[qsz.qab].spawnEvery)or 1.6
end
if qcg()then
qsz.qai=qsz.qai-1
qsz.qx=every*(mc.spawn or 1)
else
qsz.qx=0.3
end
end
local function qba(e,force)
if e.shootCd>0 then return false end
local qbo=e.type
local tgt=qbs(e)
local want=force and true or false
if not want then
local tx,ty
if tgt=="player"and qsz.qa.alive then
tx,ty=qsz.qa.x,qsz.qa.y
elseif tgt=="base"or tgt=="player"then
tx,ty=qsz.hqX,qsz.hqY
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
local ahead=qg(nx,ny)and qsz.map[ny][nx]or 0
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
local levelSpeed=1-math.min(qsz.qab-1,8)*0.07
e.moveT=math.max(0.07,qbo.move*levelSpeed*(0.85+math.random()*0.3)/cur().speed)
local function passable(d)
return qaa(e.x+qay[d],e.y+qaz[d],e)
end
if passable(e.dir)and math.random()>(tgt=="random"and 0.38 or 0.18)then
e.x,e.y=e.x+qay[e.dir],e.y+qaz[e.dir]
else
local pref
local tx,ty
if tgt=="player"and qsz.qa.alive then
tx,ty=qsz.qa.x,qsz.qa.y
elseif tgt=="base"or tgt=="player"then
tx,ty=qsz.hqX,qsz.hqY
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
if qg(aheadX,aheadY)and qsz.map[aheadY][aheadX]==1 then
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
if qsz.qw.over or qsz.qw.win then return end
if qsz.qi=="link"or qsz.qi=="basewar"then return end
if qsz.qi=="raid"then
if not qsz.qh then qrx()end
return
end
if qal()then
qbb(qsz.qab+1)
elseif qsz.qab>=#qbc then
qsz.qw.win=true
qsz.qad=false
qag()
else
qbb(qsz.qab+1)
end
end
local function qci()
if not qsz.qq then return end
for i=#qsz.qq,1,-1 do
local bo=qsz.qq[i]
bo.ttl=bo.ttl-qap
if bo.ttl<=0 then
table.remove(qsz.qq,i)
elseif qsz.qa.alive and qsz.qa.x==bo.x and qsz.qa.y==bo.y then
qde(bo.kind)
table.remove(qsz.qq,i)
end
end
end
local function qbl()
if not qsz.qc then return end
for i=#qsz.qc,1,-1 do
local ex=qsz.qc[i]
ex.t=ex.t-qap
if ex.t<=0 then table.remove(qsz.qc,i)end
end
end
local function tick()
qbl()
if qsz.roundClearT>0 then
qsz.roundClearT=qsz.roundClearT-qap
if qsz.roundClearT<=0 then
qsz.roundClearT=0
local newAttack=math.random()<0.5
if newAttack==qsz.qh and qsz.raidStreak>=3 then
newAttack=not newAttack
qsz.raidStreak=1
elseif newAttack==qsz.qh then
qsz.raidStreak=qsz.raidStreak+1
else
qsz.raidStreak=1
end
qsz.qh=newAttack
qsz.raidRound=qsz.raidRound+1
qbb(1)
end
return
end
if qsz.qr and not qsz.qw.over and not qsz.qw.win then
qsz.qr=qsz.qr-qap
if qsz.qr<=0 then
qsz.qr=0
if qsz.qi=="raid"and not qsz.qh then
qsz.qw.win=true
qsz.qad=false
qag()
else
qbg(TR("Time up!","时间到!"))
end
return
end
end
if qsz.qah>0 then qsz.qah=qsz.qah-qap end
if qsz.qa.alive then
if qsz.qa.invuln>0 then qsz.qa.invuln=qsz.qa.invuln-qap end
if(qsz.qa.shield or 0)>0 then qsz.qa.shield=qsz.qa.shield-qap end
if qsz.qa.shootCd>0 then qsz.qa.shootCd=qsz.qa.shootCd-qap end
if qsz.qa.moveCd>0 then qsz.qa.moveCd=qsz.qa.moveCd-qap end
if qsz.qa.queued and qsz.qa.moveCd<=0 then
qsz.qa.queued=false
local nx,ny=qsz.qa.x+qay[qsz.qa.dir],qsz.qa.y+qaz[qsz.qa.dir]
if qaa(nx,ny,qsz.qa)then
qsz.qa.x,qsz.qa.y=nx,ny
qsz.qa.moveCd=qat*(qsz.qa.moveMul or 1)
end
end
else
if qsz.qa.respawnT>0 then
qsz.qa.respawnT=qsz.qa.respawnT-qap
if qsz.qa.respawnT<=0 then qbm()end
end
end
qci()
if qsz.qw.over then return end
qcf()
if qsz.qw.over then return end
qcv()
if qsz.qah<=0 then
for i=#qsz.qj,1,-1 do
local e=qsz.qj[i]
if e then qcw(e)end
end
end
if qsz.qw.over then return end
if qsz.qed>0 then qsz.qed=qsz.qed-qap end
if qsz.qai==0 and#qsz.qj==0 then qdg()end
end
local function qby()
if qsz.qi=="basewar"then
return TR("Destroy the enemy HQ (EH) and protect your HQ!","摧毁敌方基地 (EH) 并守住己方基地!")
elseif qsz.qi=="raid"then
if qsz.qh then
return TR("BLITZ - ATTACKER (3 tanks): destroy the enemy base (EH)!","闪击战 - 进攻方(3辆)：摧毁敌方基地 (EH)!")
end
return TR("BLITZ - DEFENDER (5 tanks): protect HQ and destroy 3 attackers!","闪击战 - 防守方(5辆)：守住基地并消灭3辆进攻坦克!")
elseif qsz.qi=="growth"then
return TR("Eat pickups to grow: speed, fire rate, firepower and lives!","吃道具养成：提升移速、射速、火力并获得生命!")
elseif qsz.qi=="endless"then
return TR("Survive as long as possible!","尽可能存活更久!")
end
return TR("Destroy all enemy tanks and protect HQ!","消灭所有敌方坦克并保护基地!")
end
local function qaf(b,f)
if qk then return 0,0xFFFFFF end
return b,f
end
local function qs(x,y,txt,b,f)
local c=qsz.qdt[y][x]
c[1],c[2],c[3]=txt,b,f
end
local function qaj(qb)
local bw=qsz.qae*2
local cy=qsz.oy+math.floor(qsz.qv/2)-math.floor((#qb-1)/2)
for i,qfw in ipairs(qb)do
local txt=cut(qfw,math.max(1,bw-4))
local pad=bw-qaq(txt)-4
if pad<0 then pad=0 end
local left=math.floor(pad/2)
local qaw=string.rep(" ",2+left)..txt..string.rep(" ",pad-left+2)
bg(0xFFFFFF)fg(0)
g.set(qsz.ox+1,cy+i-1,cut(qaw,bw))
end
bg(0)fg(0xFFFFFF)
end
local function draw(nowT)
bg(0)fg(0xFFFFFF)
g.fill(1,1,W0,H0," ")
local enemyLeft=(qsz.qi=="basewar")and#qsz.qj or(qsz.qai+#qsz.qj)
local wl=qdq()
local mdl=qdr()
local qce
if qsz.qi=="campaign"then
qce=TR("LV %d/%d","关%d/%d",qsz.qab,#qbc)
elseif qal()then
qce=TR("WAVE %d","波%d",qsz.qab)
elseif qsz.qi=="basewar"then
qce=TR("VS","攻防")
elseif qsz.qi=="raid"then
qce=qsz.qh and TR("BLITZ R%d ATK","闪击战 第%d局 进攻",qsz.raidRound)or TR("BLITZ R%d DEF","闪击战 第%d局 防守",qsz.raidRound)
else
qce=TR("LV %d","关%d",qsz.qab)
end
local qdo=""
if qsz.qr then
qdo=TR("  TIME %ds","  时间 %ds",math.ceil(qsz.qr))
elseif qsz.qi=="growth"then
qdo=TR("  GROW %d","  养成 %d",qsz.qcc)
end
local hud
if W0>=76 then
hud=TR(" TANK WAR [%s/%s]  %s  LIVES %d  ENEMIES %d  SCORE %d  BEST %d%s",
" 坦克大战 [%s/%s]  %s  命%d  敌%d  分%d  最高%d%s",
wl,mdl,qce,math.max(0,qsz.qar),enemyLeft,qsz.qax,qsz.qbt,qdo)
else
hud=TR(" TANK [%s/%s] %s L%d E%d S%d B%d%s",
" 坦克 [%s/%s] %s 命%d 敌%d 分%d 高%d%s",
wl,mdl,qce,math.max(0,qsz.qar),enemyLeft,qsz.qax,qsz.qbt,qdo)
end
bg(0)
fg(qk and 0xFFFFFF or 0xFFD166)
g.set(qsz.ox,qsz.qes,cut(hud,math.max(1,W0-qsz.ox+1)))
if qsz.qak>0 then
local qan
if qsz.qi=="campaign"then
qan=TR("Lv %d/%d %s","关%d/%d %s",qsz.qab,#qbc,wl)
elseif qal()then
qan=TR("Wave %d %s","波 %d %s",qsz.qab,wl)
elseif qsz.qi=="raid"then
qan=qsz.qh and TR("Attacker R%d","进攻方 第%d局",qsz.raidRound)or TR("Defender R%d","防守方 第%d局",qsz.raidRound)
else
qan=wl
end
local qb={
TR("== STATUS ==","== 状态 =="),
qan,
TR("Lives %d","命 %d",math.max(0,qsz.qar)),
TR("Enemy %d","敌 %d",enemyLeft),
TR("Score %d","分 %d",qsz.qax),
}
if qsz.qi=="growth"then
qb[#qb+1]=TR("Grow %d Pow %d","养成 %d 火力 %d",qsz.qcc,qsz.qa.power or 0)
elseif qsz.qr then
qb[#qb+1]=TR("Time %ds","时间 %ds",math.ceil(qsz.qr))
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
local y=qsz.qbh+i-1
if y<=qsz.qds then g.set(qsz.qdk,y,cut(qb[i],qsz.qak))end
end
end
local qew=qk and 0xFFFFFF or 0x5C9CFF
bg(0)fg(qew)
local qge="+"..string.rep("-",qsz.qae*2).."+"
g.set(qsz.ox,qsz.qbh,qge)
g.set(qsz.ox,qsz.oy+qsz.qv,qge)
for y=qsz.oy,qsz.oy+qsz.qv-1 do
g.set(qsz.ox,y,"|")
g.set(qsz.ox+qsz.qae*2+1,y,"|")
end
for y=1,qsz.qv do
for x=1,qsz.qae do
local c=qsz.map[y][x]
local txt,b,f
if c==1 then
txt=((qsz.bhp[y][x]or 1)<=1)and"#."or"##"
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
if qsz.qa.alive and not(qsz.qa.invuln>0 and math.floor(nowT*12)%2==0)then
local b,f=qaf(0x2ECC71,0x06130B)
local tag=((qsz.qa.shield or 0)>0)and"S"or"@"
qs(qsz.qa.x,qsz.qa.y,tag..DIR_CH[qsz.qa.dir],b,f)
end
for _,e in ipairs(qsz.qj)do
if not((e.invuln or 0)>0 and math.floor(nowT*14)%2==0)then
local b,f=qaf(e.type.col[1],e.type.col[2])
qs(e.x,e.y,e.type.tag..DIR_CH[e.dir],b,f)
end
end
for _,bo in ipairs(qsz.qq or{})do
if bo.ttl>0 and qg(bo.x,bo.y)then
local bb,bf
if qk then bb,bf=0xFFFFFF,0 else bb,bf=0xFFD166,0x1A1406 end
qs(bo.x,bo.y,qcx[bo.kind]or"??",bb,bf)
end
end
for _,b in ipairs(qsz.qd)do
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
for _,ex in ipairs(qsz.qc or{})do
if qg(ex.x,ex.y)then
local bb,bf
if qk then bb,bf=0xFFFFFF,0 else bb,bf=0xFF8C42,0x1A0E03 end
local glyph=ex.t>0.13 and"**"or"()"
qs(ex.x,ex.y,glyph,bb,bf)
end
end
for y=1,qsz.qv do
local sy=qsz.oy+y-1
for x=1,qsz.qae do
local c=qsz.qdt[y][x]
bg(c[2])fg(c[3])
g.set(qsz.ox+1+(x-1)*2,sy,c[1])
end
end
bg(0)fg(0xFFFFFF)
local function statusText()
local parts={}
if qsz.qa and qsz.qa.alive then
if(qsz.qa.shield or 0)>0 then
parts[#parts+1]=TR("Shield %ds","护盾 %ds",math.ceil(qsz.qa.shield))
end
if(qsz.qa.power or 0)>0 then
parts[#parts+1]=TR("Power Lv%d","火力 Lv%d",qsz.qa.power)
end
end
if qsz.qah>0 then
parts[#parts+1]=TR("Freeze %ds","冰冻 %ds",math.ceil(qsz.qah))
end
if#parts>0 then return table.concat(parts,"  ")end
return nil
end
local qdd=(qsz.qed>0 and msg~="")and msg or statusText()or qby()
bg(0)fg(qk and 0xFFFFFF or 0xE6EDF3)
g.set(qsz.ox,qsz.qds,cut(qdd,math.max(1,W0-qsz.ox+1)))
local hintFg=qk and 0xFFFFFF or 0x9CA3AF
bg(0)fg(hintFg)
if qsz.qdm then
g.set(qsz.ox,qsz.qdl,cut(TR("Arrows/WASD move   Space/J fire   I status   P pause   R restart   Q quit",
"方向键/WASD 移动   空格/J 开火   I 状态   P 暂停   R 重开   Q 退出"),math.max(1,W0-qsz.ox+1)))
g.set(qsz.ox,qsz.qdm,cut(qby(),math.max(1,W0-qsz.ox+1)))
else
g.set(qsz.ox,qsz.qdl,cut(TR("Arrows/WASD move  Space/J fire  I status  P pause  R restart  Q quit",
"方向/WASD 移动 空格/J 开火 I 状态 P 暂停 R 重开 Q 退出"),math.max(1,W0-qsz.ox+1)))
end
if qsz.qinfo then
local qa0=qsz.qa or{}
local qml=(qa0.moveMul or 1)
local qsl=(qa0.shootMul or 1)
local qpw=(qa0.power or 0)
local qsdir=DIR_CH[qa0.dir or 1]or"-"
local qsmove=qat*qml
local qsshoot=math.max(0.10,qbu*qsl-qpw*0.02)
local qsenemy=(qsz.qi=="basewar")and#(qsz.qj or{})or((qsz.qai or 0)+#(qsz.qj or{}))
local qsbul=qbf("p")
local qsbhp=0
if qsz.bhp then
for yy=1,#qsz.bhp do
local row=qsz.bhp[yy]
for xx=1,#row do qsbhp=qsbhp+(row[xx] or 0)end
end
end
local qslv
if qsz.qi=="raid"then
qslv=TR("Round %d (%s)","闪击战 第%d局 (%s)",qsz.raidRound or 1,qsz.qh and TR("Attacker","进攻方")or TR("Defender","防守方"))
else
qslv=TR("Level/Wave %d","关卡/波次 %d",qsz.qab or 1)
end
qaj({
TR(" TANK STATUS (PAUSED) "," 坦克状态 (已暂停) "),
TR("Mode: %s / %s   %s","模式: %s / %s   %s",qdq(),qdr(),qslv),
TR("Lives: %d  Score: %d  Best: %d  Enemies left: %d","生命: %d  得分: %d  最高分: %d  剩余敌人: %d",math.max(0,qsz.qar or 0),qsz.qax or 0,qsz.qbt or 0,qsenemy),
TR("Pos: (%d,%d) Dir: %s  Power: Lv%d  Bullets: %d/%d","位置: (%d,%d) 朝向: %s  火力: Lv%d  子弹: %d/%d",qa0.x or 0,qa0.y or 0,qsdir,qpw,qsbul,qa0.maxBullets or 2),
TR("Move interval: %.2fs  Fire interval: %.2fs  Shield: %.1fs","移动间隔: %.2fs  射击间隔: %.2fs  护盾: %.1fs",qsmove,qsshoot,qa0.shield or 0),
TR("Growth Lv%d  Invuln: %.1fs  Freeze: %.1fs  Base HP: %d","养成 Lv%d  无敌: %.1fs  冰冻: %.1fs  基地耐久: %d",qsz.qcc or 0,qa0.invuln or 0,qsz.qah or 0,qsbhp),
TR("Press any key to close and resume","按任意键关闭并继续"),
})
elseif qsz.qw.over then
qaj({
TR(" GAME OVER ","  游戏结束 "),
qsz.qw.reason,
TR("R restart  M menu  Q quit","R 重开  M 菜单  Q 退出"),
})
elseif qsz.qw.win then
local qcs
if qsz.qi=="basewar"or(qsz.qi=="raid"and qsz.qh)then
qcs=TR("Enemy HQ destroyed!","敌方基地已被摧毁!")
elseif qsz.qi=="raid"then
qcs=TR("HQ held until time up!","成功坚守到时间结束!")
else
qcs=TR("All 3 levels cleared!","已通关全部 3 关!")
end
qaj({
TR(" VICTORY! ","  胜利! "),
qcs,
TR("R restart  M menu  Q quit","R 重开  M 菜单  Q 退出"),
})
elseif qsz.roundClearT>0 then
qaj({
TR(" ROUND CLEAR! ","  本局胜利! "),
TR("Next round starting...","下一回合即将开始..."),
})
elseif qsz.qad then
qaj({
TR("  PAUSED  ","  已暂停  "),
TR("P resume  R restart  M menu  Q quit","P 继续  R 重开  M 菜单  Q 退出"),
})
end
bg(0)fg(0xFFFFFF)
g.flush()
end
local function qcj()
if not qsz.qa.alive then return false end
local nx,ny=qsz.qa.x+qay[qsz.qa.dir],qsz.qa.y+qaz[qsz.qa.dir]
if qaa(nx,ny,qsz.qa)then
qsz.qa.x,qsz.qa.y=nx,ny
return true
end
return false
end
local function qbz()
if not qsz.qa.alive or qsz.qa.shootCd>0 then return end
if qbf("p")>=(qsz.qa.maxBullets or 2)then return end
qca(qsz.qa,"p")
qsz.qa.shootCd=math.max(0.10,qbu*(qsz.qa.shootMul or 1)-(qsz.qa.power or 0)*0.02)
end
local function qck(c,k)
local ch=chof(c)
if qsz.qinfo then
qsz.qinfo=false
draw(now())
return
end
if k==1 or c==1 or c==27 or ch=="q"then
qsz.qbw=false
return
end
if ch=="r"then
qsz.qinfo=false
qcl()
draw(now())
return
end
if ch=="i"and not qsz.qw.over and not qsz.qw.win and qsz.roundClearT<=0 then
qsz.qinfo=true
draw(now())
return
end
if ch=="m"and(qsz.qad or qsz.qw.over or qsz.qw.win or qsz.roundClearT>0)then
qsz.qbw=false
qsz.qdi=true
return
end
if ch=="p"then
if not qsz.qw.over and not qsz.qw.win and qsz.roundClearT<=0 then
qsz.qad=not qsz.qad
draw(now())
end
return
end
if qsz.qad or qsz.qw.over or qsz.qw.win or qsz.roundClearT>0 then return end
local dir
if k==200 or c==200 or ch=="w"then dir=1
elseif k==208 or c==208 or ch=="s"then dir=2
elseif k==203 or c==203 or ch=="a"then dir=3
elseif k==205 or c==205 or ch=="d"then dir=4
end
if dir then
if qsz.qa.alive then
qsz.qa.dir=dir
if qsz.qa.moveCd<=0 then
if qcj()then qsz.qa.moveCd=qat*(qsz.qa.moveMul or 1)end
else
qsz.qa.queued=true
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
local qam=TR(" TANK WAR "," 像素坦克大战 ")
local tb=qk and 0xFFFFFF or 0xFFD166
local tf=qk and 0 or 0x0B1220
local tx=math.max(1,math.floor((W0-qaq(qam))/2)+1)
bg(tb)fg(tf)
g.set(tx,top,qam)
bg(bgc)
fg(mc(0x9CDCFE))
local sub=TR("Choose a game mode - each mode has its own difficulty",
"选择游戏模式 - 每个模式都有不同的难度")
g.set(math.max(1,math.floor((W0-qaq(sub))/2)+1),top+1,cut(sub,W0))
for i,key in ipairs(qe)do
local m=qec[key]
local name=LANG=="zh"and m.zh or m.en
local qfw=TR("%d. %-14s %s","%d. %-4s  %s",i,name,TR(m.descEn,m.descZh))
local y=top+3+(i-1)
local txt=cut("  "..(i==sel and"> "or"  ")..qfw,W0-1)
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
g.set(2,top+10,cut(TR("BEST SCORE: %d","最高分: %d",qsz.qbt or 0),W0-2))
if qsz.quser then
g.set(2,top+11,cut(TR("Account: %s  %d pts [%s]","账号: %s  %d分 [%s]",qsz.quser,qsz.qpoints or 0,qsz.qtier or""),W0-2))
else
g.set(2,top+11,cut(TR("Not logged in - press L to login (register on website)","未登录 - 按 L 登录（注册请前往网站）"),W0-2))
end
fg(mc(0x9CA3AF))
local ffText=qsz.ql and TR("ON","开启")or TR("OFF","关闭")
local qbo={
TR("Settings (O): friendly fire on own HQ is %s","设置 (O): 自家基地友伤 %s",ffText),
TR("Controls: arrows/WASD move, space/J fire, I tank status, P pause, R restart, Q quit",
"操作: 方向键/WASD 移动, 空格/J 开火, I 查看坦克状态, P 暂停, R 重开, Q 退出"),
TR("Tanks: @ you (S shield), s scout, h hunter, n sniper, H heavy",
"坦克: @ 玩家(S 护盾), s 侦察, h 猎手, n 狙击, H 重装"),
TR("Terrain: ## brick, [] steel, ~~ water, HQ base",
"地形: ## 砖墙, [] 钢墙, ~~ 水域, HQ 基地"),
TR("Pickups: () shield, ++ life, !! bomb, ZZ freeze, WW repair, ^^ power",
"道具: () 护盾, ++ 生命, !! 炸弹, ZZ 冰冻, WW 修墙, ^^ 火力"),
}
local qdc=math.max(top+12,H0-8)
for i,l in ipairs(qbo)do
local y=qdc+i-1
if y<=H0-2 then g.set(2,y,cut(l,W0-2))end
end
fg(mc(0xFFFFFF))
local qcm=TR("Up/Down select  Enter/1-6 mode  L login  T events/ranking  O settings  Q quit",
"上下选择 回车/1-6 选择模式 L 登录 T 赛事/排行 O 设置 Q 退出")
if not qk then bg(0x1F2937)else bg(0)end
local hx=math.max(1,math.floor((W0-qaq(qcm))/2)+1)
g.set(1,H0,cut(string.rep(" ",hx-1)..qcm,W0))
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
local qam=TR(" %s - SELECT DIFFICULTY "," %s - 选择难度 ",mname)
local tb=qk and 0xFFFFFF or 0xFFD166
local tf=qk and 0 or 0x0B1220
local tx=math.max(1,math.floor((W0-qaq(qam))/2)+1)
bg(tb)fg(tf)
g.set(tx,top,qam)
bg(bgc)fg(mc(0x9CDCFE))
local sub=TR(m.descEn,m.descZh)
g.set(math.max(1,math.floor((W0-qaq(sub))/2)+1),top+1,cut(sub,W0))
for i,key in ipairs(qp)do
local d=m.diffs[key]
local name=LANG=="zh"and qda[key].zh or qda[key].en
local stats
if qsz.qi=="campaign"then
stats=TR("%d lives  Enemies %d/%d/%d  AI x%.2f  Active %d",
"%d 条命  敌人 %d/%d/%d  AI x%.2f  同屏 %d",
d.lives,d.totals[1],d.totals[2],d.totals[3],d.speed,d.maxActive)
elseif qsz.qi=="basewar"then
stats=TR("%d lives  HQ wall %d  AI x%.2f  Active %d",
"%d 条命  基地墙 %d  AI x%.2f  同屏 %d",
d.lives,d.wall,d.speed,d.maxActive)
elseif qsz.qi=="raid"then
stats=TR("Defender 5 / Attacker 3  AI x%.2f  Active %d",
"守方5辆/攻方3辆  AI x%.2f  同屏 %d",
d.speed,d.maxActive)
else
stats=TR("%d lives  Start %d (+%d/wave)  AI x%.2f  Active %d",
"%d 条命  起始 %d (+%d/波)  AI x%.2f  同屏 %d",
d.lives,d.base or 4,d.inc or 2,d.speed,d.maxActive)
end
local qfw=TR("%d. %-6s %s","%d. %-4s  %s",i,name,stats)
local y=top+3+(i-1)
local txt=cut("  "..(i==sel and"> "or"  ")..qfw,W0-1)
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
g.set(2,top+7,cut(TR("BEST SCORE: %d","最高分: %d",qsz.qbt or 0),W0-2))
fg(mc(0x9CA3AF))
local ffText=qsz.ql and TR("ON","开启")or TR("OFF","关闭")
local qbo={
TR("Goal: %s","目标: %s",(qsz.qi=="raid")and TR("random role each round, win to continue","每局随机攻防，胜利继续，失败结束")or qby()),
TR("Friendly fire on own HQ: %s (O settings in main menu)",
"自家基地友伤: %s (主菜单 O 设置)",ffText),
TR("Controls: arrows/WASD move, space/J fire, I tank status, P pause, R restart, Q quit",
"操作: 方向键/WASD 移动, 空格/J 开火, I 查看坦克状态, P 暂停, R 重开, Q 退出"),
}
local qdc=math.max(top+9,H0-6)
for i,l in ipairs(qbo)do
local y=qdc+i-1
if y<=H0-2 then g.set(2,y,cut(l,W0-2))end
end
fg(mc(0xFFFFFF))
local qcm=TR("Up/Down select   Enter/Space/1-3 start   Esc back   Q quit",
"上下选择   回车/空格/1-3 开始   Esc 返回   Q 退出")
if not qk then bg(0x1F2937)else bg(0)end
local hx=math.max(1,math.floor((W0-qaq(qcm))/2)+1)
g.set(1,H0,cut(string.rep(" ",hx-1)..qcm,W0))
bg(bgc)fg(0xFFFFFF)
g.flush()
end
local function qdy()
local sel=1
for i,key in ipairs(qp)do
if key==qsz.qy then sel=i end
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
local function qgg(qam,qfz,qcm)
local bgc=qk and 0 or 0x0B1220
local function mc(c)if qk then return 0xFFFFFF end return c end
bg(bgc)fg(mc(0xFFFFFF))
g.fill(1,1,W0,H0," ")
local top=math.max(1,math.floor((H0-(#qfz+4))/2)+1)
local tb=qk and 0xFFFFFF or 0xFFD166
local tf=qk and 0 or 0x0B1220
bg(tb)fg(tf)
g.set(math.max(1,math.floor((W0-qaq(qam))/2)+1),top,cut(qam,W0))
bg(bgc)fg(mc(0xE6EDF3))
for i,l in ipairs(qfz)do
local y=top+2+i-1
if y<H0 then g.set(math.max(1,math.floor((W0-qaq(l))/2)+1),y,cut(l,W0))end
end
if qcm then
fg(mc(0x9CA3AF))
local y=math.min(H0-1,top+2+#qfz+1)
g.set(math.max(1,math.floor((W0-qaq(qcm))/2)+1),y,cut(qcm,W0))
end
bg(bgc)fg(0xFFFFFF)
g.flush()
end
local function qbq(qam,qfz)
qgg(qam,qfz,TR("Enter/Esc/Q back","回车/Esc/Q 返回"))
while true do
local c,k=pk(0.15)
if c then
local ch=chof(c)
if k==1 or c==1 or c==27 or ch=="q"or k==28 or k==156 or c==13 or c==28
or k==57 or c==32 or ch==" "then return end
end
end
end
local function qep(qam,qcm,initial,maxLen,filter,minLen)
local qgb=tostring(initial or"")
local err=nil
maxLen=maxLen or 64
while true do
local bgc=qk and 0 or 0x0B1220
local function mc(c)if qk then return 0xFFFFFF end return c end
bg(bgc)fg(mc(0xFFFFFF))
g.fill(1,1,W0,H0," ")
local top=math.max(1,math.floor((H0-10)/2)+1)
local tb=qk and 0xFFFFFF or 0xFFD166
local tf=qk and 0 or 0x0B1220
bg(tb)fg(tf)
g.set(math.max(1,math.floor((W0-qaq(qam))/2)+1),top,cut(qam,W0))
bg(bgc)fg(mc(0x9CDCFE))
g.set(math.max(1,math.floor((W0-qaq(qcm))/2)+1),top+2,cut(qcm,W0))
local qgq=math.min(math.max(10,maxLen+2),W0-4)
local qgv=qgb
if#qgv>qgq-3 then qgv=qgv:sub(-(qgq-3))end
local qaw=" "..qgv.."_"
local pad=qgq-#qaw
if pad<0 then pad=0 end
local bx=math.max(1,math.floor((W0-qgq)/2)+1)
local hb=qk and 0xFFFFFF or 0xFFD166
local hf=qk and 0 or 0x0B1220
bg(hb)fg(hf)
g.set(bx,top+5,cut(qaw..string.rep(" ",pad),qgq))
bg(bgc)fg(mc(0xFF6B6B))
if err then
g.set(math.max(1,math.floor((W0-qaq(err))/2)+1),top+7,cut(err,W0))
end
fg(mc(0xFFFFFF))
local qgr=TR("Enter confirm   Backspace delete   Esc/F9 cancel","回车 确认   退格 删除   Esc/F9 取消")
if not qk then bg(0x1F2937)else bg(0)end
local hx=math.max(1,math.floor((W0-qaq(qgr))/2)+1)
g.set(1,H0,cut(string.rep(" ",hx-1)..qgr,W0))
bg(bgc)fg(0xFFFFFF)
g.flush()
local c,k=pk(0.08)
if c or k then
if k==67 or k==68 or k==1 or c==1 or c==27 then return nil end
if k==28 or k==156 or c==13 or c==28 then
if minLen and#qgb<minLen then
err=TR("Too short (need %d)","长度不足（需要 %d 位）",minLen)
else
return qgb
end
elseif k==14 or c==8 or c==127 or c==14 then
qgb=qgb:sub(1,-2)
err=nil
elseif c and c>=32 and c<127 then
local s=string.char(c)
if#qgb<maxLen and(not filter or filter(s))then
qgb=qgb..s
err=nil
end
end
end
end
end
local function qfs(s)return s:match("%d")~=nil end
local function qgu(s)return s:match("[%w%._:/%-%?=&%%]")~=nil end
local function qfm(sel)
local bgc=qk and 0 or 0x0B1220
local function mc(c)if qk then return 0xFFFFFF end return c end
bg(bgc)fg(mc(0xFFFFFF))
g.fill(1,1,W0,H0," ")
local top=math.max(1,math.floor((H0-14)/2)+1)
local qam=TR(" SETTINGS "," 设置 ")
local tb=qk and 0xFFFFFF or 0xFFD166
local tf=qk and 0 or 0x0B1220
bg(tb)fg(tf)
g.set(math.max(1,math.floor((W0-qaq(qam))/2)+1),top,cut(qam,W0))
bg(bgc)fg(mc(0x9CDCFE))
local sub=TR("Tank War options (saved to /tankwar.cfg)","坦克大战选项 (保存到 /tankwar.cfg)")
g.set(math.max(1,math.floor((W0-qaq(sub))/2)+1),top+1,cut(sub,W0))
local hb=qk and 0xFFFFFF or 0xFFD166
local hf=qk and 0 or 0x0B1220
local function row(y,txt,on)
local t=cut("  "..(on and"> "or"  ")..txt,W0)
if on then
bg(hb)fg(hf)
g.set(1,y,cut(t..string.rep(" ",W0),W0))
bg(bgc)
else
fg(mc(0xE6EDF3))
g.set(1,y,t)
end
end
local qhg=qsz.ql and TR("ON","开启")or TR("OFF","关闭")
row(top+3,TR("%d. Friendly fire on own HQ: < %s >","%d. 自家基地友伤: < %s >",1,qhg),sel==1)
local qfd=tostring(qau or"")
if#qfd>W0-26 then qfd="..."..qfd:sub(-(W0-29))end
row(top+5,TR("%d. Online server: %s  [Enter edit]","%d. 在线服务器: %s  [回车修改]",2,qfd),sel==2)
fg(mc(0x9CA3AF))
local qgf={
TR("Row 1: OFF (default) keeps your bullets from destroying your own HQ.","第 1 项: 关闭(默认)时你的子弹不会摧毁自家基地。"),
TR("Row 2: online multiplayer server URL (Cloudflare Worker), e.g. https://m.zip132sy.asia/tankwar","第 2 项: 在线联机服务器地址（Cloudflare Worker），例如 https://m.zip132sy.asia/tankwar"),
}
for i,l in ipairs(qgf)do
local y=top+7+(i-1)
if y<=H0-2 then g.set(2,y,cut(l,W0-2))end
end
fg(mc(0xFFFFFF))
local qcm=TR("Up/Down select  Left/Right/Enter toggle/edit  O/Esc back",
"上下 选择  左右/回车 切换/修改  O/Esc 返回")
if not qk then bg(0x1F2937)else bg(0)end
local hx=math.max(1,math.floor((W0-qaq(qcm))/2)+1)
g.set(1,H0,cut(string.rep(" ",hx-1)..qcm,W0))
bg(bgc)fg(0xFFFFFF)
g.flush()
end
local function qfn()
local sel=1
while true do
qfm(sel)
local c,k=pk(0.1)
if c or k then
local ch=chof(c)
if k==1 or c==1 or c==27 or ch=="o"or ch=="q"then return end
if k==200 or c==200 or ch=="w"then
sel=1
elseif k==208 or c==208 or ch=="s"then
sel=2
elseif sel==1 and(ch=="a"or k==203 or c==203 or ch=="d"or k==205 or c==205
or ch==" "or c==32 or k==57 or k==28 or k==156 or c==13 or c==28)then
qsz.ql=not qsz.ql
qdn()
elseif sel==2 and(k==28 or k==156 or c==13 or c==28 or ch=="e"or ch==" "or c==32 or k==57)then
local url=qep(TR("EDIT SERVER URL","修改服务器地址"),
TR("Current: %s  -  enter new base URL (e.g. https://m.zip132sy.asia/tankwar)",
"当前: %s  -  输入新的基础地址（例如 https://m.zip132sy.asia/tankwar）",qau),
"",120,qgu,8)
if url and#url>7 then
qau=(url:gsub("/+$",""))
qdn()
end
end
end
end
end
local function qfq()
local ok,m=pcall(fd,"modem")
if ok then return m end
return nil
end
local function qgp()
local ok,a=pcall(function()
if type(computer.address)=="function"then return computer.address()end
return computer.address
end)
if ok and a then return tostring(a)end
return"me"
end
local function qex()
local a=qgp():gsub("[^%w]","")
return a:sub(-8)..tostring(math.random(100,999))
end
local function qcr(qs)
local it=fd("internet")
if not it then return nil,TR("no internet card","没有网络卡")end
local qhf=tostring(qau or""):gsub("/+$","")
if qhf==""then return nil,TR("server URL empty","服务器地址为空")end
local url=qhf.."/api?"..qs
local ok,h,e=pcall(it.request,url,false,{
["User-Agent"]="MiniOS-TankWar/1.15",
["Cache-Control"]="no-cache",
})
if not ok then return nil,tostring(h)end
if not h then return nil,tostring(e or TR("request failed","请求失败"))end
local connErr=nil
if h.finishConnect then
for _=1,250 do
local ok2,ready=pcall(h.finishConnect)
if not ok2 then connErr=tostring(ready)break end
if ready then break end
computer.pullSignal(0.01)
end
end
local code=nil
if h.response then
local ok2,c=pcall(h.response)
if ok2 and type(c)=="number"then code=c end
end
local chunks={}
for _=1,200 do
local ok2,chunk=pcall(h.read,4096)
if not ok2 or chunk==nil then break end
if chunk~=""then chunks[#chunks+1]=chunk else computer.pullSignal(0.01)end
end
pcall(h.close)
if connErr then return nil,connErr end
if code and(code<200 or code>=300)then return nil,"HTTP "..tostring(code)end
local qaw=table.concat(chunks)
if qaw==""then return nil,TR("no response","无响应")end
return qaw
end
local function qff(qaw)
if type(qaw)~="string"or qaw:sub(1,4)~="ERR|"then return nil end
local m=qaw:sub(5)
if m:find("full")then return TR("Room is full (max 4 players)","房间已满（最多 4 人）")end
if m:find("not found")then return TR("Room not found","房间不存在")end
if m:find("started")then return TR("Room already started","房间已开始")end
if m:find("need at least 2")then return TR("Need at least 2 players to start","至少需要 2 名玩家才能开始")end
if m:find("only host")then return TR("Only the host can start","只有房主可以开始")end
if m:find("busy")then return TR("Server busy, try again","服务器繁忙，请重试")end
if m:find("bad code")then return TR("Bad room code","房间号格式错误")end
if m:find("not in room")then return TR("You are not in this room","你不在该房间中")end
if m:find("need login")then return TR("Please log in first","请先登录账号")end
if m:find("bad user or pass")then return TR("Wrong username or password","用户名或密码错误")end
if m:find("user exists")then return TR("Username already exists, please log in","用户名已存在，请直接登录")end
if m:find("invalid user")then return TR("Username must be 3-16 letters/digits/_","用户名需为 3-16 位字母/数字/下划线")end
if m:find("weak pass")then return TR("Password must be 6-64 characters","密码长度需为 6-64 位")end
if m:find("account banned")then return TR("Account banned, contact admin","账号已被封禁，请联系管理员")end
if m:find("not queued")then return TR("Matchmaking cancelled","已取消匹配")end
return m
end
local function qft(qaw)
if type(qaw)~="string"or qaw:sub(1,2)~="T|"then return nil end
local f={}
for part in string.gmatch(qaw,"[^|]+")do f[#f+1]=part end
if#f<6 then return nil end
local qcn={
phase=f[2],seed=tonumber(f[3])or 0,
winner=tonumber(f[4])or 0,host=tonumber(f[5])or 0,
players={},map=nil,tickSeq=0,
}
for qhh in string.gmatch(f[6]or"","[^;]+")do
local a={}
for v in string.gmatch(qhh,"[^~]+")do a[#a+1]=v end
if#a>=8 then
local slot=tonumber(a[1])
if slot and slot>=1 and slot<=4 then
qcn.players[slot]={
slot=slot,pid=a[2],
x=tonumber(a[3])or 6,y=tonumber(a[4])or 9,
dir=tonumber(a[5])or 1,hp=tonumber(a[6])or 0,
alive=(a[7]=="1"),online=(a[8]=="1"),
shield=tonumber(a[9])or 0,lives=tonumber(a[10])or 1,
}
end
end
end
if#f>=7 then
local m7=f[7]or""
if#m7==171 and not m7:find("[^02]")then
qcn.map=m7
qcn.tickSeq=tonumber(f[8])or 0
else
qcn.tickSeq=tonumber(m7)or 0
end
end
return qcn
end
qsz.qnGc=function()
local list=qsz.qleaveH
if not list or#list==0 then return end
local t=now()
for i=#list,1,-1 do
local it=list[i]
local ok,ready=pcall(it.h.finishConnect)
if not ok or ready or t-it.t>3 then
pcall(it.h.close)
table.remove(list,i)
end
end
end
qsz.qnStart=function(qs)
qsz.qnGc()
local it=fd("internet")
if not it then return nil,TR("no internet card","没有网络卡")end
local qhf=tostring(qau or""):gsub("/+$","")
if qhf==""then return nil,TR("server URL empty","服务器地址为空")end
local url=qhf.."/api?"..qs
local hdr={["User-Agent"]="MiniOS-TankWar/1.15",["Cache-Control"]="no-cache"}
if it.requestAsync then
local ok,h,e=pcall(it.requestAsync,url,false,hdr)
if not ok then return nil,tostring(h)end
if not h then return nil,tostring(e or TR("request failed","请求失败"))end
return{kind="emu",h=h,start=now(),done=false}
end
if it.request then
local ok,h,e=pcall(it.request,url,false,hdr)
if not ok then return nil,tostring(h)end
if not h then return nil,tostring(e or TR("request failed","请求失败"))end
return{kind="oc",h=h,start=now(),done=false,chunks={},total=0,stage=0}
end
local qaw,err=qcr(qs)
return{kind="sync",done=true,body=qaw,err=err}
end
qsz.qnPoll=function(req)
if not req then return true,nil,"request failed"end
if req.done then return true,req.body,req.err end
if req.kind=="sync"then req.done=true return true,req.body,req.err end
local h=req.h
if not h then req.done=true req.err="request failed" return true,nil,req.err end
if now()-req.start>5 then
pcall(h.close)
req.done=true
req.err=TR("request timed out","请求超时")
return true,nil,req.err
end
if req.kind=="oc"then
if req.stage==0 then
local ok,ready=pcall(h.finishConnect)
if not ok then
pcall(h.close)
req.done=true
req.err=tostring(ready)
return true,nil,req.err
end
if not ready then return false,nil,nil end
req.stage=1
local okr,code=pcall(h.response)
if okr and type(code)=="number"then
req.code=code
if code<200 or code>=300 then
pcall(h.close)
req.done=true
req.err="HTTP "..tostring(code)
return true,nil,req.err
end
end
end
for _=1,16 do
local ok,chunk=pcall(h.read,8192)
if not ok then
pcall(h.close)
req.done=true
req.err=tostring(chunk)
return true,nil,req.err
end
if chunk==nil then
pcall(h.close)
local body=table.concat(req.chunks or{})
req.done=true
if body==""then req.err=TR("no response","无响应") return true,nil,req.err end
req.body=body
return true,body,nil
end
if chunk==""then break end
req.chunks[#req.chunks+1]=chunk
req.total=(req.total or 0)+#chunk
if req.total>200000 then
pcall(h.close)
req.done=true
req.err="response too large"
return true,nil,req.err
end
end
return false,nil,nil
end
local ok,done=pcall(h.isDone)
if not ok then req.done=true req.err=tostring(done) return true,nil,req.err end
if not done then return false,nil,nil end
local ok2,er=pcall(h.getError)
if ok2 and er and er~=""then
pcall(h.close)
req.done=true req.err=tostring(er)
return true,nil,req.err
end
local code=nil
local ok3,c=pcall(h.response)
if ok3 and type(c)=="number"then code=c end
local chunks={}
if h.read then
for _=1,200 do
local ok4,chunk=pcall(h.read,4096)
if not ok4 or chunk==nil or chunk==""then break end
chunks[#chunks+1]=chunk
end
end
pcall(h.close)
if code and(code<200 or code>=300)then
req.done=true req.err="HTTP "..tostring(code)
return true,nil,req.err
end
local body=table.concat(chunks)
req.done=true
if body==""then req.err=TR("no response","无响应") return true,nil,req.err end
req.body=body
return true,body,nil
end
qsz.qnClose=function(req)
if req and req.h then pcall(req.h.close)end
if req then req.done=true end
end
qsz.qnLeave=function(code,pid)
local it=fd("internet")
if not it then return end
local qhf=tostring(qau or""):gsub("/+$","")
if qhf==""then return end
local url=qhf.."/api?op=leave&code="..code.."&pid="..pid
local hdr={["User-Agent"]="MiniOS-TankWar/1.15",["Cache-Control"]="no-cache"}
if it.requestAsync then
pcall(it.requestAsync,url,false,hdr)
elseif it.request then
local ok,h=pcall(it.request,url,false,hdr)
if ok and h then
qsz.qleaveH=qsz.qleaveH or{}
qsz.qleaveH[#qsz.qleaveH+1]={h=h,t=now()}
end
else
pcall(qcr,"op=leave&code="..code.."&pid="..pid)
end
end
qsz.qnMap=function(ms)
if type(ms)~="string"or #ms~=171 or ms:find("[^02]")then return false end
if qsz.qmap==ms and qsz.map then return true end
qsz.qmap=ms
qsz.map,qsz.bhp={},{}
for y=1,qsz.qv do
qsz.map[y],qsz.bhp[y]={},{}
for x=1,qsz.qae do
local i=(y-1)*19+x
local v=ms:sub(i,i)=="2"and 2 or 0
qsz.map[y][x],qsz.bhp[y][x]=v,0
end
end
return true
end
local qgh,qgi=19,9
local qdz={
{x=6,y=9,dir=1},
{x=14,y=9,dir=1},
{x=6,y=1,dir=2},
{x=14,y=1,dir=2},
}
local qfv={
{0x2ECC71,0x06130B},
{0xE74C3C,0xFFFFFF},
{0xF1C40F,0x1B1400},
{0x3498DB,0xFFFFFF},
}
local function qey()
qsz.qak=0
qsz.qae,qsz.qv=qgh,qgi
qsz.qdj=qsz.qae*2+2
qsz.ox=math.max(1,math.floor((W0-qsz.qdj)/2)+1)
local totalH=qsz.qv+5
local topY=math.max(1,math.floor((H0-totalH)/2)+1)
qsz.qes=topY
qsz.qbh=topY+1
qsz.oy=topY+2
qsz.qds=qsz.oy+qsz.qv+1
qsz.qdl=qsz.qds+1
qsz.qdm=nil
qsz.qdt={}
for y=1,qsz.qv do
qsz.qdt[y]={}
for x=1,qsz.qae do qsz.qdt[y][x]={"  ",0,0xFFFFFF}end
end
end
local function qga(seed)
qsz.qmap=nil
qsz.map,qsz.bhp={},{}
for y=1,qsz.qv do
qsz.map[y],qsz.bhp[y]={},{}
for x=1,qsz.qae do qsz.map[y][x],qsz.bhp[y][x]=0,0 end
end
math.randomseed(seed or 1)
for y=2,5 do
for x=2,9 do
if math.random()<0.32 then
local pts={{x,y},{qsz.qae+1-x,y},{x,qsz.qv+1-y},{qsz.qae+1-x,qsz.qv+1-y}}
for _,p in ipairs(pts)do
local px,py=p[1],p[2]
local qhi=false
for slot=1,4 do
local sp=qdz[slot]
if math.abs(px-sp.x)<=1 and math.abs(py-sp.y)<=1 then qhi=true end
end
if not qhi then qsz.map[py][px]=2 qsz.bhp[py][px]=0 end
end
end
end
end
for slot=1,4 do
local sp=qdz[slot]
for dx=-2,2 do
for dy=-2,2 do
local x,y=sp.x+dx,sp.y+dy
if x>=1 and x<=qsz.qae and y>=1 and y<=qsz.qv then qsz.map[y][x]=0 end
end
end
end
end
local function qcd(A,x,y,big)
A.exps[#A.exps+1]={x=x,y=y,t=big and 0.30 or 0.20}
if#A.exps>16 then table.remove(A.exps,1)end
end
local function qfg(A,c,k)
local me=A.me
if not me or not me.alive then return end
local ch=chof(c)
local t=now()
local dir
if k==200 or c==200 or ch=="w"then dir=1
elseif k==208 or c==208 or ch=="s"then dir=2
elseif k==203 or c==203 or ch=="a"then dir=3
elseif k==205 or c==205 or ch=="d"then dir=4
end
if dir then
me.dir=dir
if t>=A.moveAt then
if A.moveAt<t-0.25 then A.moveAt=t end
A.moveAt=A.moveAt+0.10
local nx,ny=me.x+qay[dir],me.y+qaz[dir]
local blocked=nx<1 or nx>qsz.qae or ny<1 or ny>qsz.qv or qsz.map[ny][nx]~=0
if not blocked then
for slot=1,4 do
local pl=A.players[slot]
if pl and slot~=A.meSlot and pl.alive and pl.x==nx and pl.y==ny then blocked=true end
end
end
if not blocked then me.x,me.y=nx,ny end
end
elseif ch==" "or c==32 or k==57 or ch=="j"then
if t>=A.shootAt then
if A.shootAt<t-0.5 then A.shootAt=t end
local cnt=0
for _,b in ipairs(A.bullets)do if b.mine then cnt=cnt+1 end end
if cnt<3 then
A.bullets[#A.bullets+1]={x=me.x,y=me.y,dir=me.dir,acc=0,mine=true}
A.shootAt=A.shootAt+0.30
end
end
end
end
local function qek(A,dt,onHit)
for i=#A.bullets,1,-1 do
local b=A.bullets[i]
b.acc=b.acc+dt
local qfp=false
while b.acc>=0.075 do
b.acc=b.acc-0.075
local nx,ny=b.x+qay[b.dir],b.y+qaz[b.dir]
if nx<1 or nx>qsz.qae or ny<1 or ny>qsz.qv or qsz.map[ny][nx]~=0 then
qfp=true
break
end
b.x,b.y=nx,ny
local qej=nil
for slot=1,4 do
local pl=A.players[slot]
if pl and slot~=A.meSlot and pl.alive and pl.x==nx and pl.y==ny then qej=slot break end
end
if qej then
qcd(A,nx,ny,true)
if onHit then onHit(qej)end
qfp=true
break
end
end
if qfp then table.remove(A.bullets,i)end
end
for i=#A.exps,1,-1 do
local ex=A.exps[i]
ex.t=ex.t-dt
if ex.t<=0 then table.remove(A.exps,i)end
end
end
local function qfh(A,qgk)
if A.outcome then return end
if qgk and qgk>0 then
if qgk==A.meSlot then
A.outcome={title=TR(" VICTORY! ","  胜利! "),sub=TR("You are the last tank standing!","你成为了最后的幸存者!"),
hint=TR("M menu  Q quit","M 菜单  Q 退出")}
else
A.outcome={title=TR(" GAME OVER ","  游戏结束 "),sub=TR("Your tank was destroyed!","你的坦克被摧毁了!"),
hint=TR("M menu  Q quit","M 菜单  Q 退出")}
end
return
end
local qdb=0
for slot=1,4 do
local pl=A.players[slot]
if pl and slot~=A.meSlot and pl.alive then qdb=qdb+1 end
end
if not A.me.alive then
if qdb==0 then
A.outcome={title=TR(" DRAW ","  平局 "),sub=TR("All tanks destroyed!","所有坦克均已摧毁!"),
hint=TR("M menu  Q quit","M 菜单  Q 退出")}
else
A.outcome={title=TR(" GAME OVER ","  游戏结束 "),sub=TR("Your tank was destroyed!","你的坦克被摧毁了!"),
hint=TR("M menu  Q quit","M 菜单  Q 退出")}
end
elseif qdb==0 then
A.outcome={title=TR(" VICTORY! ","  胜利! "),sub=TR("You are the last tank standing!","你成为了最后的幸存者!"),
hint=TR("M menu  Q quit","M 菜单  Q 退出")}
end
end
local function qfu(A,qeh)
bg(0)fg(0xFFFFFF)
g.fill(1,1,W0,H0," ")
local hp={}
for slot=1,4 do
local pl=A.players[slot]
if pl then
local qht="P"..slot..(slot==A.meSlot and"*"or"")..":"..(pl.alive and pl.hp or 0)
qht=qht.." 命"..(pl.lives or 1)
if(pl.shield or 0)>0 then qht=qht.." 盾"..math.ceil(pl.shield).."s"end
hp[#hp+1]=qht
end
end
local hud=TR(" LINK DUEL [%s]  YOU P%d  %s"," 联机对战 [%s]  你是 P%d  %s",qeh,A.meSlot,table.concat(hp," "))
bg(0)fg(qk and 0xFFFFFF or 0xFFD166)
g.set(qsz.ox,qsz.qes,cut(hud,math.max(1,W0-qsz.ox+1)))
local qew=qk and 0xFFFFFF or 0x5C9CFF
bg(0)fg(qew)
local qge="+"..string.rep("-",qsz.qae*2).."+"
g.set(qsz.ox,qsz.qbh,qge)
g.set(qsz.ox,qsz.oy+qsz.qv,qge)
for y=qsz.oy,qsz.oy+qsz.qv-1 do
g.set(qsz.ox,y,"|")
g.set(qsz.ox+qsz.qae*2+1,y,"|")
end
for y=1,qsz.qv do
for x=1,qsz.qae do
if qsz.map[y][x]==2 then
local b,f=qaf(0x6E7781,0xF0F4F8)
qs(x,y,"[]",b,f)
else
local b,f=qaf(0x0E1620,0x0E1620)
qs(x,y,"  ",b,f)
end
end
end
for slot=1,4 do
local pl=A.players[slot]
if pl and pl.alive then
local col=qfv[slot]
local b,f=qaf(col[1],col[2])
local qhj=(slot==A.meSlot)and"@"or tostring(slot)
if(pl.shield or 0)>0 then
local sb,sf=qaf(0x6EE7F2,0x06222A)
qs(pl.x,pl.y,"S"..DIR_CH[pl.dir],sb,sf)
else
qs(pl.x,pl.y,qhj..DIR_CH[pl.dir],b,f)
end
end
end
for _,b in ipairs(A.bullets)do
if b.x>=1 and b.x<=qsz.qae and b.y>=1 and b.y<=qsz.qv then
local bb,bf=qaf(0x0E1620,0x7FE7C4)
qs(b.x,b.y," *",bb,bf)
end
end
for _,ex in ipairs(A.exps)do
if ex.x>=1 and ex.x<=qsz.qae and ex.y>=1 and ex.y<=qsz.qv then
local bb,bf
if qk then bb,bf=0xFFFFFF,0 else bb,bf=0xFF8C42,0x1A0E03 end
qs(ex.x,ex.y,ex.t>0.13 and"**"or"()",bb,bf)
end
end
for y=1,qsz.qv do
local sy=qsz.oy+y-1
for x=1,qsz.qae do
local c=qsz.qdt[y][x]
bg(c[2])fg(c[3])
g.set(qsz.ox+1+(x-1)*2,sy,c[1])
end
end
bg(0)fg(0xFFFFFF)
local qdd=A.outcome and A.outcome.hint
or((A.respawnNotice and now()<A.respawnNotice)and TR("Respawned at spawn! 3s shield","已回出生点复活! 3秒护盾")
or TR("Arrows/WASD move   Space/J fire   Esc/Q quit","方向键/WASD 移动   空格/J 开火   Esc/Q 退出"))
bg(0)fg(qk and 0xFFFFFF or((A.respawnNotice and now()<A.respawnNotice)and 0xFFD166 or 0xE6EDF3))
g.set(qsz.ox,qsz.qds,cut(qdd,math.max(1,W0-qsz.ox+1)))
if A.outcome then
qaj({A.outcome.title,A.outcome.sub,TR("M menu  Q quit","M 菜单  Q 退出")})
end
bg(0)fg(0xFFFFFF)
g.flush()
end
local function qeq(code,qfl,hostSlot,qt,qeh,qdd)
local bgc=qk and 0 or 0x0B1220
local function mc(c)if qk then return 0xFFFFFF end return c end
bg(bgc)fg(mc(0xFFFFFF))
g.fill(1,1,W0,H0," ")
local top=math.max(1,math.floor((H0-16)/2)+1)
local qam=TR(" LOBBY "," 联机房间 ")
local tb=qk and 0xFFFFFF or 0xFFD166
local tf=qk and 0 or 0x0B1220
bg(tb)fg(tf)
g.set(math.max(1,math.floor((W0-qaq(qam))/2)+1),top,cut(qam,W0))
bg(bgc)fg(mc(0x9CDCFE))
local sub=TR("%s - ROOM CODE: %s  (2-4 players)","%s - 房间号: %s  (2-4 人)",qeh,tostring(code))
g.set(math.max(1,math.floor((W0-qaq(sub))/2)+1),top+1,cut(sub,W0))
local host=(hostSlot==qt)
fg(mc(0xE6EDF3))
local roleLine=host and TR("You are the HOST. Press Enter/Space to start (need 2-4 players).",
"你是房主，按 回车/空格 开始对战（需要 2-4 人）。")
or TR("Waiting for the host to start the battle...","等待房主开始对战...")
g.set(2,top+3,cut(roleLine,W0-2))
for slot=1,4 do
local ent=qfl[slot]
local y=top+5+(slot-1)
local txt
if ent then
local tags=""
if slot==hostSlot then tags=tags..TR(" [HOST]"," [房主]")end
if slot==qt then tags=tags..TR(" (YOU)"," (你)")end
if ent.online==false then tags=tags..TR(" (offline)"," (离线)")end
txt=TR("P%d  Player%s","P%d  玩家%s",slot,tags)
else
txt=TR("P%d  - empty -","P%d  - 空位 -",slot)
end
if slot==qt then fg(mc(0xFFD166))else fg(mc(0xE6EDF3))end
g.set(3,y,cut(txt,W0-4))
end
if qdd and qdd~=""then
fg(mc(0xFF6B6B))
g.set(2,top+10,cut(qdd,W0-2))
end
fg(mc(0xFFFFFF))
local qcm=host and TR("Enter/Space start   Esc/Q cancel","回车/空格 开始   Esc/Q 取消")
or TR("Esc/Q cancel","Esc/Q 取消")
if not qk then bg(0x1F2937)else bg(0)end
local hx=math.max(1,math.floor((W0-qaq(qcm))/2)+1)
g.set(1,H0,cut(string.rep(" ",hx-1)..qcm,W0))
bg(bgc)fg(0xFFFFFF)
g.flush()
end
local function qez(code,pid,qt)
local msg=""
local qgc=-1
local qcn=nil
local req=nil
while true do
local t=now()
if not req and t>=qgc then
qgc=t+0.18
local rq,er=qsz.qnStart("op=tick&code="..code.."&pid="..pid)
if rq then req=rq else req={done=true,err=er}end
end
if req then
local done,body,err=qsz.qnPoll(req)
if done then
req=nil
if body then
local e=qff(body)
if e then
msg=e
qcn=nil
else
qcn=qft(body)
if qcn then msg=""end
end
else
msg=tostring(err or TR("network error","网络错误"))
end
end
if qcn and qcn.phase=="battle"then return qcn end
end
local qfl={}
if qcn then
for s=1,4 do
local pl=qcn.players[s]
if pl then qfl[s]={slot=s,online=pl.online,pid=pl.pid}end
end
end
qeq(code,qfl,qcn and qcn.host or 0,qt,TR("Online","在线"),msg)
local c,k=pk(0.04)
if c or k then
local ch=chof(c)
if k==1 or c==1 or c==27 or ch=="q"then
if req then qsz.qnClose(req)end
qsz.qnLeave(code,pid)
return nil
elseif(k==28 or k==156 or c==13 or c==28 or c==32 or k==57 or ch==" ")
and qcn and qcn.host==qt then
local qaw,err=qcr("op=start&code="..code.."&pid="..pid)
if not qaw then
msg=tostring(err or TR("request failed","请求失败"))
else
local e=qff(qaw)
if e then msg=e else msg=TR("Starting...","正在开始...")end
end
end
end
end
end
qsz.qextrap=function(A,qt)
local tE=now()
local players=A.players
for s=1,4 do
if s~=qt then
local pl=players[s]
if pl and pl.alive and pl.sx then
local steps=0
if pl.extrap==1 and A.rtt and A.rtt>0 then
local ex=math.min(0.35,A.rtt*0.5)
local dtE=tE-(pl.snapT or tE)
if dtE>0 and ex>=0.10 then
steps=math.min(4,math.floor(math.min(dtE,ex)/0.10+0.0001))
end
end
local px,py=pl.sx,pl.sy
for _=1,steps do
local nx,ny=px+qay[pl.dir],py+qaz[pl.dir]
if nx<1 or nx>qsz.qae or ny<1 or ny>qsz.qv or qsz.map[ny][nx]~=0 then break end
local blocked=false
for s2=1,4 do
local p2=players[s2]
if p2 and p2.alive and s2~=s and p2.x==nx and p2.y==ny then blocked=true end
end
if blocked then break end
px,py=nx,ny
end
pl.x,pl.y=px,py
end
end
end
end
local function qeo(code,pid,qt,qcn)
qsz.qbi="online"
qey()
if not(qcn.map and qsz.qnMap(qcn.map))then qga(qcn.seed)end
local players={}
for s=1,4 do
local sp=qcn.players[s]
if sp then
players[s]={slot=s,pid=sp.pid,x=sp.x,y=sp.y,dir=sp.dir,
hp=sp.hp,alive=sp.alive,online=sp.online,shield=sp.shield or 0,lives=sp.lives or 3}
end
end
local me=players[qt]
if not me then
local sp=qdz[qt]
me={slot=qt,pid=pid,x=sp.x,y=sp.y,dir=sp.dir,hp=5,alive=true,online=true,shield=0,lives=3}
players[qt]=me
end
local A={
players=players,meSlot=qt,me=me,bullets={},exps={},outcome=nil,
moveAt=0,shootAt=0,invuln=0,pendingHit=nil,lastT=now(),
holdDir=nil,holdFire=false,respawnNotice=0,rtt=nil,
}
local qgs=(qsz.qtour and qsz.qtour.code==code)and TR("Tournament","赛事")or TR("Online","在线")
local qgl=0
local qgt=now()
local qgd=now()
local reqs={}
local lastSeq=0
local seqN=0
local lastSend=-1
local function qfa(c,k)
if not(c or k)then return false end
local ch=chof(c)
if k==1 or c==1 or c==27 or ch=="q"then
for i=#reqs,1,-1 do qsz.qnClose(reqs[i].r)end
reqs={}
qsz.qnLeave(code,pid)
return true
elseif A.outcome then
if ch=="m"or k==28 or k==156 or c==13 or c==28 or k==57 or c==32 or ch==" "then
for i=#reqs,1,-1 do qsz.qnClose(reqs[i].r)end
reqs={}
qsz.qnLeave(code,pid)
return true
end
else
qfg(A,c,k)
end
return false
end
local qdirC={[1]=119,[2]=115,[3]=97,[4]=100}
local function qinp(wait)
local ev,_,c,k=computer.pullSignal(wait)
while ev and ev~="key_down" and ev~="key_up"do
ev,_,c,k=computer.pullSignal(wait)
end
if ev and(not c or c==0)and k then c=qdh[k]or c end
if qsz.qnGc then qsz.qnGc()end
return ev,c,k
end
local function qh(ev,c,k)
if not ev then return false end
local ch=chof(c)
if ev=="key_up"then
if ch==" "or c==32 or k==57 then A.holdFire=false end
local hd
if k==200 or c==200 or ch=="w"then hd=1
elseif k==208 or c==208 or ch=="s"then hd=2
elseif k==203 or c==203 or ch=="a"then hd=3
elseif k==205 or c==205 or ch=="d"then hd=4 end
if hd and A.holdDir==hd then A.holdDir=nil end
return false
end
if ev~="key_down"then return false end
if not A.outcome then
local hd
if k==200 or c==200 or ch=="w"then hd=1
elseif k==208 or c==208 or ch=="s"then hd=2
elseif k==203 or c==203 or ch=="a"then hd=3
elseif k==205 or c==205 or ch=="d"then hd=4 end
if hd then A.holdDir=hd end
if ch==" "or c==32 or k==57 then A.holdFire=true end
end
return qfa(c,k)
end
while true do
local t=now()
local dt=t-A.lastT
if dt>0.25 then dt=0.25 end
A.lastT=t
local ev,c,k=qinp(0.004)
if qh(ev,c,k)then return end
if not A.outcome then
if A.holdDir and t>=A.moveAt then qfg(A,qdirC[A.holdDir],nil)end
if A.holdFire and t>=A.shootAt then qfg(A,32,nil)end
qek(A,dt,function(qej)A.pendingHit=qej end)
for i=#reqs,1,-1 do
local item=reqs[i]
local done,body,err=qsz.qnPoll(item.r)
if done then
table.remove(reqs,i)
if item.t then
local qlat=now()-item.t
if qlat>0 and qlat<1.5 then
if A.rtt then A.rtt=A.rtt*0.7+qlat*0.3 else A.rtt=qlat end
end
end
if body then
qgl=0
qgt=now()
local e=qff(body)
if e then
A.outcome={title=TR(" DISCONNECTED ","  连接中断 "),sub=e,
hint=TR("M menu  Q quit","M 菜单  Q 退出")}
else
local sn=qft(body)
if sn and((sn.tickSeq or 0)==0 or sn.tickSeq>=lastSeq)then
if(sn.tickSeq or 0)>0 then lastSeq=sn.tickSeq end
if sn.map then qsz.qnMap(sn.map)end
for s=1,4 do
local sp=sn.players[s]
local pl=players[s]
if sp then
if not pl then
players[s]={slot=s,pid=sp.pid,x=sp.x,y=sp.y,dir=sp.dir,
hp=sp.hp,alive=sp.alive,online=sp.online,shield=sp.shield or 0,lives=sp.lives or 3}
if s~=qt then
local np=players[s]
np.sx,np.sy,np.snapT,np.extrap=sp.x,sp.y,now(),0
end
else
local qgm=pl.hp
local qglv=pl.lives or 1
local qgx,qgy=pl.x,pl.y
local qnl=sp.lives or qglv
local qrs=qnl<qglv
local qoldx,qoldy=pl.sx or pl.x,pl.sy or pl.y
local qmoved=(sp.x~=qoldx or sp.y~=qoldy)
if s~=qt or qrs then pl.x,pl.y,pl.dir=sp.x,sp.y,sp.dir end
pl.hp,pl.alive,pl.online,pl.pid=sp.hp,sp.alive,sp.online,sp.pid
pl.shield=sp.shield or 0
pl.lives=qnl
if s~=qt then
pl.sx,pl.sy=sp.x,sp.y
pl.snapT=now()
pl.extrap=(qmoved and not qrs)and 1 or 0
end
if qrs then
qcd(A,qgx,qgy,true)
qcd(A,pl.x,pl.y,true)
if s==qt then
A.bullets={}
A.hits={}
A.pendingHit=nil
A.respawnNotice=now()+1.6
end
else
if s==qt and pl.hp<qgm then qcd(A,pl.x,pl.y,true)end
if s~=qt and pl.hp<qgm then qcd(A,pl.x,pl.y,true)end
end
end
elseif pl then
pl.alive=false
pl.hp=0
pl.online=false
pl.lives=0
end
end
me=players[qt]
A.me=me
qfh(A,sn.winner or 0)
end
end
else
qgl=qgl+1
end
end
end
if not A.outcome then
if qgl>=2 and now()-qgt>3 then
A.outcome={title=TR(" CONNECTION LOST ","  连接中断 "),sub=TR("Network timeout","网络连接中断"),
hint=TR("M menu  Q quit","M 菜单  Q 退出")}
elseif #reqs<3 and(t-lastSend>=0.07 or(A.pendingHit and me.alive)or t-qgt>=0.20)then
local hit=0
if A.pendingHit and me.alive then hit=A.pendingHit A.pendingHit=nil end
seqN=seqN+1
local qs="op=tick&code="..code.."&pid="..pid.."&x="..me.x.."&y="..me.y
.."&dir="..me.dir.."&hit="..hit.."&seq="..seqN
lastSend=t
local rq,er=qsz.qnStart(qs)
if rq then
reqs[#reqs+1]={r=rq,t=t}
else
qgl=qgl+1
end
end
end
if not A.outcome then qsz.qextrap(A,qt)end
if A.outcome and #reqs>0 then
for i=#reqs,1,-1 do qsz.qnClose(reqs[i].r)end
reqs={}
end
end
qfu(A,qgs)
local qgy=now()-qgd
if qgy<0.03 then
local rem=0.03-qgy
local ev2,c2,k2=qinp(rem)
if qh(ev2,c2,k2)then return end
end
qgd=now()
end
end
local function qgj(action)
if action=="create"then
local qaw,err=qcr("op=create")
if not qaw then
qbq(TR("CREATE FAILED","创建失败"),{
tostring(err or TR("request failed","请求失败")),
TR("Server: %s","服务器: %s",tostring(qau)),
TR("Check the internet card and change the server URL in Settings (O).","请检查网络卡，并可在设置(O)中修改服务器地址。"),
})
return
end
local f={}
for v in string.gmatch(qaw,"[^|]+")do f[#f+1]=v end
if f[1]~="OK"or not f[2]or not f[3]then
qbq(TR("CREATE FAILED","创建失败"),{tostring(qff(qaw)or qaw)})
return
end
local code,pid=f[2],f[3]
local qcn=qez(code,pid,1)
if qcn then qeo(code,pid,1,qcn)end
else
local code=qep(TR("JOIN ONLINE ROOM","加入在线对战"),
TR("Enter the 4-digit room code","输入 4 位房间号"),"",4,qfs,4)
if not code then return end
local qaw,err=qcr("op=join&code="..code)
if not qaw then
qbq(TR("JOIN FAILED","加入失败"),{
tostring(err or TR("request failed","请求失败")),
TR("Server: %s","服务器: %s",tostring(qau)),
})
return
end
local e=qff(qaw)
if e then
qbq(TR("JOIN FAILED","加入失败"),{e})
return
end
local f={}
for v in string.gmatch(qaw,"[^|]+")do f[#f+1]=v end
if f[1]~="OK"or not f[2]or not f[3]then
qbq(TR("JOIN FAILED","加入失败"),{tostring(qaw)})
return
end
local pid=f[2]
local slot=tonumber(f[3])or 2
local qcn=qez(code,pid,slot)
if qcn then qeo(code,pid,slot,qcn)end
end
end
local function qeu(md,wait,onMsg)
local s1,s2,s3,s4,s5,s6,s7,s8,s9,s10,s11=computer.pullSignal(wait)
if s1=="modem_message"and s4==qu and s6=="TW3"then
local qhe=tostring(s3 or"")
if qhe~=""then onMsg(s7,s8,s9,s10,s11,qhe)end
return nil,nil
elseif s1=="key_down"then
local c,k=s3,s4
if(not c or c==0)and k then c=qdh[k]or c end
return c,k
end
return nil,nil
end
local function qfi(ids)
local players={}
for slot=1,4 do
if ids[slot]then
local sp=qdz[slot]
players[slot]={slot=slot,pid=ids[slot],x=sp.x,y=sp.y,dir=sp.dir,
hp=5,alive=true,online=true,lastSeen=now()}
end
end
return players
end
local function qei(md,code,ids,qfx,qt,seed)
qsz.qbi="offline"
qey()
qga(seed)
local players=qfi(ids)
local me=players[qt]
local A={
players=players,meSlot=qt,me=me,bullets={},exps={},outcome=nil,
moveAt=0,shootAt=0,invuln=0,lastT=now(),
}
local qgs=TR("Offline","离线")
local qev={}
for s=1,4 do if players[s]and s~=qt then qev[s]=now()end end
local function bcast(...)pcall(md.broadcast,qu,"TW3",...)end
local function qfr()
bcast("P",code,table.concat({qt,me.x,me.y,me.dir,me.hp,me.alive and 1 or 0},"~"))
end
local qco=-1
while true do
local t=now()
local dt=t-A.lastT
if dt>0.20 then dt=0.20 end
A.lastT=t
local c,k=qeu(md,0.03,function(typ,a,b,qhe)
if a~=code then return end
if typ=="P"then
local f={}
for v in string.gmatch(tostring(b or""),"[^~]+")do f[#f+1]=v end
local slot=tonumber(f[1])
if slot and slot>=1 and slot<=4 and slot~=qt and players[slot]then
local pl=players[slot]
local qgm=pl.hp
pl.x=tonumber(f[2])or pl.x
pl.y=tonumber(f[3])or pl.y
pl.dir=tonumber(f[4])or pl.dir
pl.hp=tonumber(f[5])or pl.hp
pl.alive=((tonumber(f[6])or 1)>0)
pl.online=true
qev[slot]=t
if pl.hp<qgm and pl.alive then qcd(A,pl.x,pl.y,true)end
end
elseif typ=="H"then
local tgt=tonumber(tostring(b or""))
if tgt==qt and me.alive and t>=A.invuln then
A.invuln=t+0.4
me.hp=me.hp-1
qcd(A,me.x,me.y,true)
if me.hp<=0 then me.hp=0 me.alive=false end
qfr()
end
elseif typ=="X"then
A.outcome=A.outcome or{title=TR(" HOST LEFT ","  房主已退出 "),sub=TR("The host closed the room","房主已关闭房间"),
hint=TR("M menu  Q quit","M 菜单  Q 退出")}
end
end)
if c or k then
local ch=chof(c)
if k==1 or c==1 or c==27 or ch=="q"then break end
if A.outcome then
if ch=="m"or k==28 or k==156 or c==13 or c==28 or k==57 or c==32 or ch==" "then break end
else
qfg(A,c,k)
end
end
if not A.outcome then
qek(A,dt,function(qej)
bcast("H",code,tostring(qej))
end)
for s=1,4 do
local pl=players[s]
if pl and s~=qt and pl.alive and t-(qev[s]or t)>6 then
pl.alive=false
pl.hp=0
pl.online=false
end
end
qfh(A,0)
end
if t>=qco then
qco=t+0.12
qfr()
end
qfu(A,qgs)
end
end
local function qfo(action)
local md=qfq()
if not md or not md.broadcast then
qbq(TR("NO NETWORK CARD","未检测到网卡"),{
TR("Offline Link Duel needs a modem / network card / link card on each computer.","离线联机需要每台电脑安装网卡/连接卡或调制解调器。"),
TR("Connect two computers with network cards or a direct cable, then Create or Join a room.","请用网卡或线缆连接两台电脑，然后创建或加入房间。"),
})
return
end
local code=nil
if action=="join"then
code=qep(TR("JOIN OFFLINE ROOM","加入离线对战"),
TR("Enter the 4-digit room code shown by the host","输入房主显示的 4 位房间号"),"",4,qfs,4)
if not code then return end
end
pcall(md.open,qu)
local function bcast(...)pcall(md.broadcast,qu,"TW3",...)end
if action=="create"then
code=code or tostring(math.random(1000,9999))
local qfx=qex()
local ids={qfx}
local msg=""
local qco=-1
while true do
local t=now()
if t>=qco then
qco=t+0.2
bcast("L",code,"W",table.concat(ids,","))
end
local c,k=qeu(md,0.03,function(typ,a,b)
if typ=="J"and a==code then
local jid=tostring(b or"")
if jid~=""then
local found=false
for _,v in ipairs(ids)do if v==jid then found=true end end
if found then
elseif#ids>=4 then
bcast("F",code,jid,"full")
else
ids[#ids+1]=jid
qco=-1
end
end
elseif typ=="Q"and a==code then
local qid=tostring(b or"")
for i=#ids,1,-1 do
if ids[i]==qid then table.remove(ids,i)qco=-1 end
end
end
end)
local qfl={}
for s=1,4 do if ids[s]then qfl[s]={slot=s,online=true}end end
qeq(code,qfl,1,1,TR("Offline","离线"),msg)
if c or k then
local ch=chof(c)
if k==1 or c==1 or c==27 or ch=="q"then
bcast("X",code)
pcall(md.close,qu)
return
elseif k==28 or k==156 or c==13 or c==28 or c==32 or k==57 or ch==" "then
if#ids<2 then
msg=TR("Need at least 2 players to start!","至少需要 2 名玩家才能开始!")
else
local seed=math.random(100000,999999)
local qhc=table.concat(ids,",")
for _=1,4 do pcall(md.broadcast,qu,"TW3","L",code,"S:"..seed,qhc)end
qei(md,code,ids,qfx,1,seed)
pcall(md.close,qu)
return
end
end
end
end
else
local qfx=qex()
local ids=nil
local qt=0
local seed=nil
local msg=""
local qgx=-1
local qhb=now()
while true do
local t=now()
if t>=qgx then
qgx=t+0.3
bcast("J",code,qfx)
end
local c,k=qeu(md,0.03,function(typ,a,b,qhk)
if a~=code then return end
if typ=="L"then
local tag=tostring(b or"")
local qfy={}
for v in string.gmatch(tostring(qhk or""),"[^,]+")do qfy[#qfy+1]=v end
local qhd=0
for idx,v in ipairs(qfy)do if v==qfx then qhd=idx end end
if qhd>0 then
ids=qfy
qt=qhd
if tag:sub(1,2)=="S:"then seed=tonumber(tag:sub(3))or 0 end
end
elseif typ=="F"and tostring(b or"")==qfx then
msg=TR("Room is full (max 4 players)!","房间已满（最多 4 人）!")
elseif typ=="X"then
msg=TR("Host closed the room","房主已关闭房间")
end
end)
local qfl={}
local hostSlot=1
if ids then
for s=1,4 do if ids[s]then qfl[s]={slot=s,online=true}end end
end
qeq(code,qfl,hostSlot,qt,TR("Offline","离线"),
msg~=""and msg or(ids and""or TR("Looking for host...","正在寻找房主...")))
if ids and qt>0 and seed then
qei(md,code,ids,qfx,qt,seed)
pcall(md.close,qu)
return
end
if c or k then
local ch=chof(c)
if k==1 or c==1 or c==27 or ch=="q"then
bcast("Q",code,qfx)
pcall(md.close,qu)
return
end
end
if now()-qhb>8 and not ids then
pcall(md.close,qu)
qbq(TR("JOIN FAILED","加入失败"),{
msg~=""and msg or TR("No host answered. Check the room code and the network card / cable.","主机无响应，请检查房间号和网卡/线缆连接。"),
})
return
end
end
end
end
qsz.qenc=function(s)
return(tostring(s or""):gsub("[^%w%-%._~]",function(ch)return string.format("%%%02X",string.byte(ch))end))
end
qsz.qwait=function(qs,timeout)
local rq,er=qsz.qnStart(qs)
if not rq then return nil,er end
local t0=now()
local lim=timeout or 6
while true do
local done,body,err=qsz.qnPoll(rq)
if done then
if body then return body,err end
return nil,err or TR("request failed","请求失败")
end
if now()-t0>lim then
qsz.qnClose(rq)
return nil,TR("request timed out","请求超时")
end
computer.pullSignal(0.03)
end
end
qsz.qnLeaveQueue=function()
if qsz.qtoken then qsz.qwait("op=queueCancel&token="..qsz.qenc(qsz.qtoken),3)end
end
qsz.qlogin=function()
local it=fd("internet")
if not it then
qbq(TR("NO INTERNET CARD","未检测到网络卡"),{TR("Online login and tournament need an internet card.","在线登录与赛事需要网络卡。")})
return false
end
local user=qep(TR("LOGIN - USERNAME","登录 - 用户名"),
TR("Register on the website first: %s","请先在网站注册账号: %s",tostring(qau)),"",16,
function(s)return s:match("[%w_]")~=nil end,3)
if not user then return false end
local pass=qep(TR("LOGIN - PASSWORD","登录 - 密码"),
TR("Account: %s  (MiniOS only supports login)","账号: %s  (MiniOS 端仅支持登录)",user),"",64,nil,6)
if not pass then return false end
local body,err=qsz.qwait("op=login&user="..qsz.qenc(user).."&pass="..qsz.qenc(pass))
if not body then
qbq(TR("LOGIN FAILED","登录失败"),{tostring(err or TR("request failed","请求失败"))})
return false
end
if body:sub(1,4)=="ERR|"then
qbq(TR("LOGIN FAILED","登录失败"),{qff(body)or body})
return false
end
local f={}
for v in string.gmatch(body,"[^|]+")do f[#f+1]=v end
if f[1]~="OK"or not f[2]then
qbq(TR("LOGIN FAILED","登录失败"),{body})
return false
end
qsz.qtoken=f[2]
qsz.quser=f[3]or user
qsz.qpoints=tonumber(f[4])or 0
qsz.qtier=f[5]or""
qsz.qrank=tonumber(f[6])or 0
qsz.qwins=tonumber(f[7])or 0
qsz.qloss=tonumber(f[8])or 0
qbq(TR("LOGIN OK","登录成功"),{
TR("Player: %s","玩家: %s",qsz.quser),
TR("Points: %d [%s]  Rank #%d","积分: %d [%s]  第%d名",qsz.qpoints,qsz.qtier,qsz.qrank),
})
return true
end
qsz.qme=function()
if not qsz.qtoken then return false end
local body=qsz.qwait("op=me&token="..qsz.qenc(qsz.qtoken),4)
if not body or body:sub(1,4)=="ERR|"then
local m=body and(qff(body)or body)or""
if m:find("封禁")or m:find("登录")then
qsz.qtoken=nil
qsz.quser=nil
end
return false
end
local f={}
for v in string.gmatch(body,"[^|]+")do f[#f+1]=v end
if f[1]~="ME"then return false end
qsz.quser=f[2]or qsz.quser
qsz.qpoints=tonumber(f[3])or 0
qsz.qwins=tonumber(f[4])or 0
qsz.qloss=tonumber(f[5])or 0
qsz.qrank=tonumber(f[6])or 0
qsz.qtier=f[7]or""
return true
end
qsz.qensure=function()
if qsz.qtoken then return true end
return qsz.qlogin()
end
qsz.qmenu=function(title,info,items)
local sel=1
while true do
local bgc=qk and 0 or 0x0B1220
local function mc(c)if qk then return 0xFFFFFF end return c end
bg(bgc)fg(mc(0xFFFFFF))
g.fill(1,1,W0,H0," ")
local tb=qk and 0xFFFFFF or 0xFFD166
local tf=qk and 0 or 0x0B1220
bg(tb)fg(tf)
g.set(math.max(1,math.floor((W0-qaq(title))/2)+1),1,cut(title,W0))
bg(bgc)
local y=3
for _,ln in ipairs(info or{})do
local txt=type(ln)=="table"and ln[1]or ln
local col=mc(type(ln)=="table"and(ln[2]or 0x9CDCFE)or 0x9CDCFE)
if y<=H0-4 then fg(col)g.set(2,y,cut(txt,W0-2))end
y=y+1
end
local iy=math.max(y+1,math.floor((H0-#items-3)/2))
for i,it in ipairs(items)do
local y2=iy+(i-1)
if y2<=H0-2 then
local txt=cut("  "..(i==sel and"> "or"  ")..it,W0-1)
if i==sel then
local hb=qk and 0xFFFFFF or 0xFFD166
local hf=qk and 0 or 0x0B1220
bg(hb)fg(hf)
g.set(1,y2,cut(txt..string.rep(" ",W0),W0))
bg(bgc)
else
fg(mc(0xE6EDF3))
g.set(1,y2,txt)
end
end
end
fg(mc(0xFFFFFF))
local qcm=TR("Up/Down select   Enter/Space/1-9 choose   Esc back","上下选择   回车/空格/1-9 选择   Esc 返回")
if not qk then bg(0x1F2937)else bg(0)end
local hx=math.max(1,math.floor((W0-qaq(qcm))/2)+1)
g.set(1,H0,cut(string.rep(" ",hx-1)..qcm,W0))
bg(bgc)fg(0xFFFFFF)
g.flush()
local c,k=pk(0.1)
if c or k then
local ch=chof(c)
if k==1 or c==1 or c==27 or ch=="q"then return nil end
if k==200 or c==200 or ch=="w"or k==203 or c==203 or ch=="a"then
sel=sel>1 and sel-1 or#items
elseif k==208 or c==208 or ch=="s"or k==205 or c==205 or ch=="d"then
sel=sel<#items and sel+1 or 1
elseif ch>="1"and ch<="9"then
local n=tonumber(ch)
if n and n<=#items then return n end
elseif k==28 or k==156 or c==13 or c==28 or c==32 or k==57 or ch==" "then
return sel
end
end
end
end
qsz.qlist=function(title,head,lines,footer)
local off=1
while true do
local bgc=qk and 0 or 0x0B1220
local function mc(c)if qk then return 0xFFFFFF end return c end
bg(bgc)fg(mc(0xFFFFFF))
g.fill(1,1,W0,H0," ")
local tb=qk and 0xFFFFFF or 0xFFD166
local tf=qk and 0 or 0x0B1220
bg(tb)fg(tf)
g.set(math.max(1,math.floor((W0-qaq(title))/2)+1),2,cut(title,W0))
bg(bgc)
if head and head~=""then
fg(mc(0xFFD166))
g.set(2,4,cut(head,W0-2))
end
local y0=head and 5 or 4
local show=math.max(3,H0-y0-2)
if off>#lines then off=math.max(1,#lines-show+1)end
for i=1,show do
local idx=off+i-1
local ln=lines[idx]
if ln then
local txt=type(ln)=="table"and ln[1]or ln
local col=mc(type(ln)=="table"and(ln[2]or 0xE6EDF3)or 0xE6EDF3)
fg(col)
g.set(2,y0+i-1,cut(txt,W0-2))
end
end
fg(mc(0xFFFFFF))
local qcm=footer or""
if not qk then bg(0x1F2937)else bg(0)end
local hx=math.max(1,math.floor((W0-qaq(qcm))/2)+1)
g.set(1,H0,cut(string.rep(" ",hx-1)..qcm,W0))
bg(bgc)fg(0xFFFFFF)
g.flush()
local c,k=pk(0.1)
if c or k then
local ch=chof(c)
if k==1 or c==1 or c==27 or ch=="q"or ch=="b"or k==28 or k==156 or c==13 or c==28 or k==57 or c==32 or ch==" "then return end
if k==200 or c==200 or ch=="w"then off=math.max(1,off-1)
elseif k==208 or c==208 or ch=="s"then off=math.min(math.max(1,#lines-show+1),off+1)end
end
end
end
qsz.qleader=function()
if not qsz.qensure()then return end
qsz.qme()
local body,err=qsz.qwait("op=leaderboard&token="..qsz.qenc(qsz.qtoken or""),6)
if not body then
qbq(TR("LEADERBOARD FAILED","排行榜加载失败"),{tostring(err or"")})
return
end
if body:sub(1,4)=="ERR|"then
local m=qff(body)or body
if m:find("登录")then qsz.qtoken=nil end
qbq(TR("LEADERBOARD FAILED","排行榜加载失败"),{m})
return
end
local f={}
for v in string.gmatch(body,"[^|]+")do f[#f+1]=v end
if f[1]~="LB"then
qbq(TR("LEADERBOARD FAILED","排行榜加载失败"),{body})
return
end
local lines={}
lines[#lines+1]={TR("Rank Player            Pts  Tier   W/L","排名 玩家            积分 段位   胜/负"),0x9CDCFE}
for seg in string.gmatch(f[2]or"","[^;]+")do
local a={}
for v in string.gmatch(seg,"[^~]+")do a[#a+1]=v end
if#a>=6 then
local col=(a[2]==qsz.quser)and 0xFFD166 or 0xE6EDF3
lines[#lines+1]={string.format("%-3s %-14s %4s [%s] %s/%s",a[1],a[2],a[3],a[6],a[4],a[5]),col}
end
end
local head=TR("Me: rank #%d  %d pts [%s]","我: 第%d名  %d分 [%s]",tonumber(f[3])or 0,tonumber(f[4])or 0,f[5]or"")
if tonumber(f[3])and tonumber(f[3])>0 then
qsz.qrank=tonumber(f[3])or qsz.qrank
qsz.qpoints=tonumber(f[4])or qsz.qpoints
qsz.qtier=f[5]or qsz.qtier
end
qsz.qlist(TR(" LEADERBOARD "," 赛事排行榜 "),head,lines,TR("Up/Down scroll   Enter/Esc back","上下 滚动   回车/Esc 返回"))
end
qsz.qqueue=function()
local body,err=qsz.qwait("op=queue&token="..qsz.qenc(qsz.qtoken or""),6)
if not body then
qbq(TR("MATCH FAILED","匹配失败"),{tostring(err or"")})
return
end
if body:sub(1,4)=="ERR|"then
local m=qff(body)or body
if m:find("登录")or m:find("封禁")then qsz.qtoken=nil end
qbq(TR("MATCH FAILED","匹配失败"),{m})
return
end
local f={}
for v in string.gmatch(body,"[^|]+")do f[#f+1]=v end
if f[1]~="OK"then
qbq(TR("MATCH FAILED","匹配失败"),{body})
return
end
if f[2]=="MATCH"then
qsz.qhandleMatch(f)
return
end
qsz.qpoints=tonumber(f[3])or qsz.qpoints
qsz.qtier=f[4]or qsz.qtier
qsz.qrank=tonumber(f[5])or qsz.qrank
local req=nil
local nextReq=0
while true do
local tt=now()
if not req and tt>=nextReq then
nextReq=tt+0.28
local r,ee=qsz.qnStart("op=queuePoll&token="..qsz.qenc(qsz.qtoken or""))
if r then req=r end
end
if req then
local done,b,er3=qsz.qnPoll(req)
if done then
req=nil
if b then
if b:sub(1,4)=="ERR|"then
local m=qff(b)or b
if m:find("登录")or m:find("封禁")or m:find("取消")or m:find("不在")then
if m:find("登录")or m:find("封禁")then qsz.qtoken=nil end
qbq(TR("MATCH ENDED","匹配结束"),{m})
return
end
else
local pf={}
for v in string.gmatch(b,"[^|]+")do pf[#pf+1]=v end
if pf[1]=="OK"and pf[2]=="MATCH"then
qsz.qhandleMatch(pf)
return
elseif pf[1]=="OK"and pf[2]=="WAIT"then
qsz.qpoints=tonumber(pf[3])or qsz.qpoints
qsz.qtier=pf[4]or qsz.qtier
qsz.qrank=tonumber(pf[5])or qsz.qrank
end
end
end
end
end
local bgc=qk and 0 or 0x0B1220
local function mc(c)if qk then return 0xFFFFFF end return c end
bg(bgc)fg(mc(0xFFFFFF))
g.fill(1,1,W0,H0," ")
local qam=TR(" TOURNAMENT MATCHMAKING "," 赛事随机匹配 ")
local tb=qk and 0xFFFFFF or 0xFFD166
local tf=qk and 0 or 0x0B1220
bg(tb)fg(tf)
g.set(math.max(1,math.floor((W0-qaq(qam))/2)+1),3,cut(qam,W0))
bg(bgc)fg(mc(0xFFD166))
local s1=TR("Searching for an opponent%s","正在随机匹配对手%s",string.rep(".",(math.floor(tt*3)%4)))
g.set(math.max(1,math.floor((W0-qaq(s1))/2)+1),7,cut(s1,W0))
fg(mc(0x9CDCFE))
local s2=TR("Points: %d [%s]  Rank #%d","积分: %d [%s]  第%d名",qsz.qpoints or 0,qsz.qtier or"",qsz.qrank or 0)
g.set(math.max(1,math.floor((W0-qaq(s2))/2)+1),9,cut(s2,W0))
fg(mc(0x9CA3AF))
local s3=TR("Win: promote +3   Lose: -2","赢: 晋级 +3 分   输: 降分 -2 分")
g.set(math.max(1,math.floor((W0-qaq(s3))/2)+1),11,cut(s3,W0))
fg(mc(0xFFFFFF))
local qcm=TR("Esc/Q cancel matchmaking","Esc/Q 取消匹配")
if not qk then bg(0x1F2937)else bg(0)end
local hx=math.max(1,math.floor((W0-qaq(qcm))/2)+1)
g.set(1,H0,cut(string.rep(" ",hx-1)..qcm,W0))
bg(bgc)fg(0xFFFFFF)
g.flush()
local c,k=pk(0.04)
if c or k then
local ch=chof(c)
if k==1 or c==1 or c==27 or ch=="q"or ch=="x"then
if req then qsz.qnClose(req)end
qsz.qnLeaveQueue()
qbq(TR("MATCH CANCELLED","已取消匹配"),{})
return
end
end
end
end
qsz.qhandleMatch=function(f)
local code=f[3]or""
local pid=f[4]or""
local slot=tonumber(f[5])or 1
local mid=f[6]or""
local opp=f[7]or""
qsz.qpoints=tonumber(f[8])or qsz.qpoints
qsz.qtier=f[9]or qsz.qtier
qsz.qrank=tonumber(f[10])or qsz.qrank
local body,err=qsz.qwait("op=spectate&code="..qsz.qenc(code),5)
local qcn=body and qft(body)
if not qcn then
qbq(TR("MATCH ENTER FAILED","进入赛场失败"),{tostring(err or TR("Room not found","房间不存在"))})
return
end
qsz.qtour={code=code,matchId=mid,opponent=opp,pid=pid,slot=slot}
qeo(code,pid,slot,qcn)
qsz.qtourResult(qsz.qtour)
qsz.qtour=nil
end
qsz.qtourResult=function(m)
m=m or qsz.qtour
if not m or not qsz.qtoken then return end
local mid=tostring(m.matchId or"")
for _=1,16 do
local body=qsz.qwait("op=matchResult&token="..qsz.qenc(qsz.qtoken).."&matchId="..qsz.qenc(mid),4)
if body then
local f={}
for v in string.gmatch(body,"[^|]+")do f[#f+1]=v end
if f[1]=="RES"then
qsz.qpoints=tonumber(f[5])or qsz.qpoints
qsz.qtier=f[6]or qsz.qtier
qsz.qrank=tonumber(f[7])or qsz.qrank
if f[2]=="settled"then
local delta=tonumber(f[4])or 0
local reason=f[9]or""
local flagged=(f[10]=="1")
local lines={}
if delta>0 then
lines[#lines+1]=TR("PROMOTED! +%d points","晋级成功! +%d 分",delta)
elseif delta<0 then
lines[#lines+1]=TR("POINTS DEDUCTED %d","降分 %d 分",delta)
elseif flagged or reason:find("anti%-cheat")then
lines[#lines+1]=TR("Anti-cheat: points frozen, admin will review","行为异常：积分冻结，等待管理员审核")
else
lines[#lines+1]=TR("Draw / no points change","平局或异常：积分不变")
end
lines[#lines+1]=TR("Opponent: %s","对手: %s",f[8]or"")
lines[#lines+1]=TR("Current: %d pts [%s] Rank #%d","当前: %d 分 [%s] 第%d名",qsz.qpoints or 0,qsz.qtier or"",qsz.qrank or 0)
lines[#lines+1]=TR("Record: %dW / %dL","战绩: %d 胜 / %d 负",qsz.qwins or 0,qsz.qloss or 0)
qbq(TR(" MATCH SETTLED "," 赛事结算 "),lines)
qsz.qme()
return
end
end
end
computer.pullSignal(0.25)
end
qbq(TR(" SETTLEMENT PENDING "," 结算中 "),{TR("Server settlement is still pending, check again later.","服务端仍在结算，请稍后重新查看。")})
end
qsz.qtourMenu=function()
if not qsz.qensure()then return end
while true do
qsz.qme()
if not qsz.qtoken then
if not qsz.qensure()then return end
end
local info={
{TR("Player: %s   Points: %d [%s]   Rank #%d","玩家: %s   积分: %d [%s]   第%d名",qsz.quser or"?",qsz.qpoints or 0,qsz.qtier or"",qsz.qrank or 0),0xFFD166},
{TR("Record: %d wins / %d losses","战绩: %d 胜 / %d 负",qsz.qwins or 0,qsz.qloss or 0),0xE6EDF3},
{TR("Rule: random 1v1 online match. Win: promote +3 points; lose: -2 points.","规则：随机 1v1 在线对战。赢：晋级 +3 分；输：降分 -2 分。"),0x9CDCFE},
{TR("Default 20 points. Server checks teleport/wall/range/fire-rate cheating.","初始 20 分；服务端检测瞬移/穿墙/超距命中/射速等防作弊。"),0x9CA3AF},
}
local sel=qsz.qmenu(TR(" TOURNAMENT / RANKING "," 赛事 / 排行榜 "),info,{
TR("1. Start random match (1v1)","1. 开始随机匹配（随机联机 1v1）"),
TR("2. Leaderboard","2. 查看排行榜"),
TR("3. Refresh profile","3. 刷新账号信息"),
TR("4. Logout","4. 退出登录"),
})
if not sel then return end
if sel==1 then
qsz.qqueue()
elseif sel==2 then
qsz.qleader()
elseif sel==3 then
if qsz.qme()then
qbq(TR(" PROFILE "," 账号信息 "),{
TR("Player: %s","玩家: %s",qsz.quser or"?"),
TR("Points: %d [%s]  Rank #%d","积分: %d [%s]  第%d名",qsz.qpoints or 0,qsz.qtier or"",qsz.qrank or 0),
TR("Record: %d wins / %d losses","战绩: %d 胜 / %d 负",qsz.qwins or 0,qsz.qloss or 0),
})
end
elseif sel==4 then
qsz.qtoken=nil
qsz.quser=nil
qsz.qpoints=0
qsz.qtier=""
qsz.qrank=0
qsz.qwins=0
qsz.qloss=0
qbq(TR("LOGGED OUT","已退出登录"),{})
return
end
end
end
local function qfb(sel)
local bgc=qk and 0 or 0x0B1220
local function mc(c)if qk then return 0xFFFFFF end return c end
bg(bgc)fg(mc(0xFFFFFF))
g.fill(1,1,W0,H0," ")
local top=math.max(1,math.floor((H0-14)/2)+1)
local qam=TR(" LINK DUEL "," 联机对战 ")
local tb=qk and 0xFFFFFF or 0xFFD166
local tf=qk and 0 or 0x0B1220
bg(tb)fg(tf)
g.set(math.max(1,math.floor((W0-qaq(qam))/2)+1),top,cut(qam,W0))
bg(bgc)fg(mc(0x9CDCFE))
local sub=TR("Up to 4 players - choose how to connect, then Create or Join a room","最多 4 人 - 选择连接方式，然后创建或加入房间")
g.set(math.max(1,math.floor((W0-qaq(sub))/2)+1),top+1,cut(sub,W0))
local qha={
{TR("Online","在线联机"),TR("via internet server, auto room codes","通过互联网服务器，自动生成房间号")},
{TR("Offline","离线联机"),TR("via network card / link card or direct cable","通过网卡/连接卡或线缆直连两台电脑")},
}
for i,o in ipairs(qha)do
local qfw=TR("%d. %-8s %s","%d. %-4s  %s",i,o[1],o[2])
local y=top+3+(i-1)
local txt=cut("  "..(i==sel and"> "or"  ")..qfw,W0-1)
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
local it=fd("internet")
local md=qfq()
fg(mc(it and 0x7FE7C4 or 0xFF6B6B))
g.set(2,top+6,cut(TR("Internet card: %s   Modem/Network card: %s",
"网络卡: %s   网卡/调制解调器: %s",it and TR("OK","已检测")or TR("missing","未检测"),
md and TR("OK","已检测")or TR("missing","未检测")),W0-2))
fg(mc(0x9CA3AF))
g.set(2,top+7,cut(TR("Online server: %s","在线服务器: %s",tostring(qau)),W0-2))
local qgf={
TR("Online needs an internet card on each computer (server URL editable in Settings O).",
"在线联机需要每台电脑有网络卡（服务器地址可在主菜单 O 设置中修改）。"),
TR("Offline needs a network/link card or direct cable between the computers.",
"离线联机需要两台电脑安装网卡/连接卡或用线缆直连。"),
TR("Both modes support Create (host) / Join (room code), max 4 players, start needs 2+.",
"两种方式都支持 创建(房主)/加入(房间号)，最多 4 人，至少 2 人才能开始。"),
}
local qdc=math.max(top+9,H0-6)
for i,l in ipairs(qgf)do
local y=qdc+i-1
if y<=H0-2 then g.set(2,y,cut(l,W0-2))end
end
fg(mc(0xFFFFFF))
local qcm=TR("Up/Down select   Enter/Space/1-2 choose   Esc back","上下选择   回车/空格/1-2 选择   Esc 返回")
if not qk then bg(0x1F2937)else bg(0)end
local hx=math.max(1,math.floor((W0-qaq(qcm))/2)+1)
g.set(1,H0,cut(string.rep(" ",hx-1)..qcm,W0))
bg(bgc)fg(0xFFFFFF)
g.flush()
end
local function qfc()
local sel=(qsz.qbi=="offline")and 2 or 1
while true do
qfb(sel)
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
local function qfj(sel,netType)
local bgc=qk and 0 or 0x0B1220
local function mc(c)if qk then return 0xFFFFFF end return c end
bg(bgc)fg(mc(0xFFFFFF))
g.fill(1,1,W0,H0," ")
local top=math.max(1,math.floor((H0-14)/2)+1)
local qeh=netType=="online"and TR("Online","在线联机")or TR("Offline","离线联机")
local qam=TR(" LINK DUEL - %s "," 联机对战 - %s ",qeh)
local tb=qk and 0xFFFFFF or 0xFFD166
local tf=qk and 0 or 0x0B1220
bg(tb)fg(tf)
g.set(math.max(1,math.floor((W0-qaq(qam))/2)+1),top,cut(qam,W0))
bg(bgc)fg(mc(0x9CDCFE))
local sub=TR("Create a room as host, or join an existing room with its code",
"作为房主创建房间，或输入房间号加入已有房间")
g.set(math.max(1,math.floor((W0-qaq(sub))/2)+1),top+1,cut(sub,W0))
local qha={
{TR("Create room","创建对战"),TR("host a new room and get a 4-digit code","建立新房间并获得 4 位房间号")},
{TR("Join room","加入对战"),TR("enter the host's 4-digit room code","输入房主提供的 4 位房间号")},
}
for i,o in ipairs(qha)do
local qfw=TR("%d. %-12s %s","%d. %-4s  %s",i,o[1],o[2])
local y=top+3+(i-1)
local txt=cut("  "..(i==sel and"> "or"  ")..qfw,W0-1)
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
fg(mc(0x9CA3AF))
local qgf
if netType=="online"then
qgf=TR("Server: %s (editable in Settings O)","服务器: %s (可在设置 O 中修改)",tostring(qau))
else
qgf=TR("Uses modem / network card; room code is shared between nearby computers","使用网卡/调制解调器；房间号在同网络电脑间共享")
end
g.set(2,top+6,cut(qgf,W0-2))
g.set(2,top+8,cut(TR("Max 4 players; at least 2 players are required to start.","最多 4 人；至少 2 人才能开始对战。"),W0-2))
fg(mc(0xFFFFFF))
local qcm=TR("Up/Down select   Enter/Space/1-2 choose   Esc back","上下选择   回车/空格/1-2 选择   Esc 返回")
if not qk then bg(0x1F2937)else bg(0)end
local hx=math.max(1,math.floor((W0-qaq(qcm))/2)+1)
g.set(1,H0,cut(string.rep(" ",hx-1)..qcm,W0))
bg(bgc)fg(0xFFFFFF)
g.flush()
end
local function qfk(netType)
local sel=1
while true do
qfj(sel,netType)
local c,k=pk(0.1)
if c or k then
local ch=chof(c)
if k==1 or c==1 or c==27 or ch=="q"then return nil end
if k==200 or c==200 or ch=="w"or k==203 or c==203 or ch=="a"then
sel=sel>1 and sel-1 or 2
elseif k==208 or c==208 or ch=="s"or k==205 or c==205 or ch=="d"then
sel=sel<2 and sel+1 or 1
elseif ch=="1"then return"create"
elseif ch=="2"then return"join"
elseif k==28 or k==156 or c==13 or c==28 or c==32 or k==57 or ch==" "then
return sel==1 and"create"or"join"
end
end
end
end
local function qgn()
local sel=1
for i,key in ipairs(qe)do
if key==qsz.qi then sel=i end
end
while true do
qdw(sel)
local c,k=pk(0.1)
if c or k then
local ch=chof(c)
if k==1 or c==1 or c==27 or ch=="q"then return nil end
if ch=="o"then
qfn()
elseif ch=="l"then
if qsz.qlogin then qsz.qlogin()end
elseif ch=="t"then
if qsz.qtourMenu then qsz.qtourMenu()end
elseif k==200 or c==200 or ch=="w"or k==203 or c==203 or ch=="a"then
sel=sel>1 and sel-1 or#qe
elseif k==208 or c==208 or ch=="s"or k==205 or c==205 or ch=="d"then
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
local qgo=qgn()
if not qgo then break end
qsz.qi=qgo
if qsz.qi=="link"then
local conn=qfc()
if conn then
qsz.qbi=conn
local act=qfk(conn)
if act then
if conn=="online"then
qgj(act)
else
qfo(act)
end
qag()
end
end
else
local df=qdy()
if df then
qsz.qy=df
qdn()
qer()
qcl()
draw(now())
qsz.qbw=true
qsz.qdi=false
local qfe=now()
while qsz.qbw do
if qsz.qad or qsz.qinfo or qsz.qw.over or qsz.qw.win then
local c,k=pk(0.1)
if c or k then qck(c,k)end
else
local t=now()
if t>=qfe then
tick()
draw(t)
qfe=t+qap
end
local wt=qfe-now()
if wt<0 then wt=0 end
local c,k=pk(wt)
if c or k then qck(c,k)end
end
end
qag()
if not qsz.qdi then break end
end
end
end
bg(0)fg(0xFFFFFF)
clr()
W(TR("tankwar: closed","tankwar: 已关闭")..TR("  level ","  关卡 ")..tostring(qsz.qab or 1)..
TR("  score ","  分数 ")..tostring(qsz.qax or 0)..TR("  best ","  最高 ")..tostring(qsz.qbt or 0).."\n")
end
