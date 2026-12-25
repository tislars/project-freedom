"""Rough combat trial behind ADR-059. Run: python3 combat_sim.py [runs]
Two rifles, a machine gun and scouts against three riflemen and a machine gun in cover, on a hex grid, with
simple commanders that look one action ahead. No sight, noise, alarm, engineers or tank. EX=1 adds a fifth enemy.
Settings: HP=1 a hidden shot pins (0: full damage instead), NW=1 no watch for your side ("watch" is then doing nothing),
R5=0 rescued with 3 and lost the second time (2: with 5, 1: with 5 and never lost for it).
Throwaway: the real rules in game/sim/ replace it."""
import os, random, sys
from collections import Counter
from multiprocessing import Pool

BASE, LIGHT, HEAVY, PIN_BONUS = 75, 15, 30, 25
PINNED_SHOOTER = int(os.environ.get('PS', 50))
E_STR = int(os.environ.get('ES', 6))        # ordinary enemy riflemen
AREA = int(os.environ.get('AR', 1))         # Suppress also pins foot enemies next to the target
SETUP = int(os.environ.get('SET', 1))       # Suppress only without moving first
SPREAD = int(os.environ.get('SP', 0))       # enemies not next to each other
EXTRA = int(os.environ.get('EX', 0))        # a fifth enemy, riflemen in the second line
STORM, GRENADE = 6, 3
HP=int(os.environ.get('HP',1)); R5=int(os.environ.get('R5',0)); NW=int(os.environ.get('NW',1))
MARK = 25   # tested, made no difference, cut from the design
LEASH = int(os.environ.get('LE', 1))   # defenders stay this close to their post; 99 = they come at you
DIRS = [(1,0),(1,-1),(0,-1),(-1,0),(-1,1),(0,1)]
#            strength speed range lo hi actions
KIT = {
 'rifles':    (10,3,3,3,5,{'storm','grenade'}),
 'mg':        (10,2,4,3,5,{'suppress'}),
 'scouts':    (8, 4,3,3,3,{'takedown'}),
 'engineers': (10,3,2,3,5,set()),
 'e_rifles':  (E_STR, 3,3,3,5,set()),
 'e_mg':      (E_STR, 2,4,3,5,{'suppress'}),
}

def chance(cover, flank=False, tpin=False, spin=False, marked=False, hidden=False):
    if hidden: return 100
    c = BASE - (0 if flank else cover)
    c += PIN_BONUS*tpin + MARK*marked - PINNED_SHOOTER*spin
    return max(5, min(100, c))

def dist(a,b):
    dq,dr=a[0]-b[0],a[1]-b[1]
    return max(abs(dq),abs(dr),abs(dq+dr))
def direction(a,b):
    """nearest of six directions from a to b"""
    x=(b[0]-a[0])+(b[1]-a[1])/2; y=(b[1]-a[1])*0.8660254
    return max(range(6),key=lambda i:(DIRS[i][0]+DIRS[i][1]/2)*x+DIRS[i][1]*0.8660254*y)
def in_front(u,h): return min((direction(u.pos,h)-u.face)%6,(u.face-direction(u.pos,h))%6)<=1

class Unit:
    def __init__(s,kind,side,pos,face,hidden=False):
        s.kind,s.side,s.pos,s.face,s.hidden=kind,side,pos,face,hidden
        s.str,s.speed,s.range,s.lo,s.hi,acts=KIT[kind]
        s.acts=set(acts); s.pin=False; s.watch=False; s.marked=False; s.done=False
        s.post=pos; s.grenades=2; s.down=0; s.was_down=False; s.lost=False
    @property
    def up(s): return s.str>0

class Fight:
    def __init__(s,cover,units,rng,ban=(),unaware=False,leash=LEASH):
        s.leash=leash; s.calm=0
        s.cover,s.units,s.rng=cover,units,rng; s.turn=0; s.used=Counter(); s.unaware=unaware
        for u in units: u.acts-=set(ban) if u.side==0 else set()
        s.ban=set(ban)
    def foes(s,u): return [e for e in s.units if e.side!=u.side and e.up]
    def ch(s,a,t,frm=None):
        frm=frm or a.pos
        cv=s.cover.get(t.pos,0)
        return chance(cv,not in_front(t,frm),t.pin,a.pin,t.marked,a.hidden)
    def pinit(s,t):
        if t.up: t.pin=True; t.watch=False
    def hurt(s,t,d):
        t.str-=d
        if t.str<=0:
            t.str=0; t.pin=t.watch=False
            if t.side==0:
                if t.was_down and R5!=1: t.lost=True
                else: t.down=2; t.was_down=True
    def shoot(s,a,t):
        c=s.ch(a,t); hid=a.hidden
        a.face=direction(a.pos,t.pos); a.hidden=False
        if s.rng.randrange(100)<c: (s.hurt(t,a.hi if hid and HP==0 else s.rng.randint(a.lo,a.hi)), s.pinit(t) if hid and HP else None)
        if t.up and not t.pin and t.face!=direction(t.pos,a.pos) and not s.unaware: t.face=direction(t.pos,a.pos)
        t.marked=False
    def reach(s,u):
        occ={x.pos for x in s.units if x.up and x is not u}
        paths={u.pos:[]}; fr=[u.pos]
        for _ in range(1 if u.pin else u.speed):
            nx=[]
            for h in fr:
                for d in DIRS:
                    n=(h[0]+d[0],h[1]+d[1])
                    if n in paths or n in occ or not (0<=n[0]+n[1]//2<=13 and 0<=n[1]<=11): continue
                    if u.side and dist(n,u.post)>s.leash: continue
                    paths[n]=paths[h]+[n]; nx.append(n)
            fr=nx
        return paths
    def move(s,u,path):
        for h in path:
            u.face=direction(u.pos,h); u.pos=h
            if not u.hidden:
                for e in s.foes(u):
                    if e.watch and dist(e.pos,h)<=e.range and in_front(e,h):
                        e.watch=False; s.shoot(e,u)
                        if not u.up: return False
        return True
    def threat(s,u,pos):
        """expected damage at pos from foes that can hit it where they stand"""
        t=0
        for e in s.foes(u):
            d=dist(e.pos,pos)
            if d<=e.range+(0 if e.pin else 1):
                c=chance(s.cover.get(pos,0),False,False,e.pin)
                t+=c/100*4
        return t
    def options(s,u):
        foes=s.foes(u); best=(-1e9,None)
        follow={}
        if 'suppress' in u.acts and u.side==0:   # a planner pins the enemy that a friend can then storm or flank
            for f in s.units:
                if f.side==0 and f.up and not f.done and f is not u:
                    r=s.reach(f)
                    for t in foes:
                        if 'storm' in f.acts and any(dist(h,t.pos)==1 for h in r): follow[t]=max(follow.get(t,0),6)
                        elif any(dist(h,t.pos)<=f.range and not in_front(t,h) for h in r): follow[t]=max(follow.get(t,0),2)
        for pos,path in s.reach(u).items():
            risk=0
            if path and not u.hidden:
                for e in foes:
                    if e.watch and any(dist(e.pos,h)<=e.range and in_front(e,h) for h in path): risk+=2.4
            fear=0.45 if u.side else 0.45/(1+s.calm)   # no shot for a turn: go closer
            base=-fear*s.threat(u,pos)-0.9*risk-0.02*len(path)
            if u.side==0: base-=0.35*min(dist(pos,e.pos) for e in foes)
            v=base+(0.8 if u.side else 0.1)
            if v>best[0]: best=(v,(path,'watch',None))
            for t in foes:
                d=dist(pos,t.pos)
                w=1.5 if t.kind in('e_mg','mg') else 1.0
                def score(p,lo,hi):
                    n=hi-lo+1; ex=sum(min(t.str,x) for x in range(lo,hi+1))/n
                    k=sum(x>=t.str for x in range(lo,hi+1))/n
                    return p*(ex+4*k)*w
                if d<=u.range:
                    p=s.ch(u,t,pos)/100; lo=u.hi if u.hidden and HP==0 else u.lo
                    v=base+score(p,lo,u.hi)
                    if v>best[0]: best=(v,(path,'shoot',t))
                    if 'suppress' in u.acts and not t.pin and not (SETUP and path):
                        v=base+2.6*w*(1+AREA*0.7*sum(dist(x.pos,t.pos)==1 and not x.pin for x in foes))+1.2*(s.cover.get(t.pos,0)>0)+follow.get(t,0)
                        if v>best[0]: best=(v,(path,'suppress',t))
                    if 'mark' in u.acts and not t.marked and not t.pin:
                        v=base+1.6*w
                        if v>best[0]: best=(v,(path,'mark',t))
                if d<=2 and 'grenade' in u.acts and u.grenades:
                    v=base+score(1,GRENADE,GRENADE)-0.8
                    if v>best[0]: best=(v,(path,'grenade',t))
                if d==1 and 'storm' in u.acts and (t.pin or u.hidden):
                    v=base+score(1,STORM,STORM)-fear*max(0,s.threat(u,t.pos)-s.threat(u,pos))
                    if v>best[0]: best=(v,(path,'storm',t))
                if d==1 and 'takedown' in u.acts and u.hidden:
                    v=base+score(1,STORM,STORM)-fear*max(0,s.threat(u,t.pos)-s.threat(u,pos))
                    if v>best[0]: best=(v,(path,'takedown',t))
        # rescue
        if u.side==0:
            for f in s.units:
                if f.side==0 and f.down and not f.lost:
                    for pos,path in s.reach(u).items():
                        if dist(pos,f.pos)==1:
                            v=6-0.45*s.threat(u,pos)
                            if v>best[0]: best=(v,(path,'rescue',f))
        return best
    def act(s,u,o):
        path,a,t=o; u.done=True; u.watch=False
        if not s.move(u,path): return
        if u.side==0: s.used[a]+=1; s.hot|=a not in('watch','mark')
        if a=='watch':
            u.watch=(not u.pin) and (u.side==1 or not NW); f=s.foes(u)
            if f: u.face=direction(u.pos,min(f,key=lambda e:dist(e.pos,u.pos)).pos)
        elif a=='shoot': s.shoot(u,t)
        elif a=='suppress':
            for x in s.foes(u):
                if x is t or (AREA and dist(x.pos,t.pos)==1): x.pin=True; x.watch=False
            u.face=direction(u.pos,t.pos); u.hidden=False
        elif a=='mark': t.marked=True
        elif a=='grenade': u.grenades-=1; u.hidden=False; s.hurt(t,GRENADE)
        elif a in('storm','takedown'):
            s.hurt(t,STORM); u.face=direction(u.pos,t.pos)
            if a=='storm': u.hidden=False
            if not t.up: u.pos=t.pos
        elif a=='rescue': t.str=5 if R5 else 3; t.down=0; t.done=True
    def side_turn(s,side):
        for u in s.units:
            if u.side==side: u.done=not u.up; u.watch=False
        while s.foes(next(x for x in s.units if x.side==side)):
            todo=[u for u in s.units if u.side==side and u.up and not u.done]
            if not todo: break
            best=max(((s.options(u),i) for i,u in enumerate(todo)),key=lambda x:(x[0][0],-x[1]))
            s.act(todo[best[1]],best[0][1])
        for u in s.units:
            if u.side==side:
                u.pin=False
                if side==0 and u.down:
                    u.down-=1
                    if u.down==0: u.lost=True
            else: u.marked=False
    def run(s,cap=15):
        hurt0=sum(u.str for u in s.units if u.side==0)
        while s.turn<cap:
            s.turn+=1
            s.hot=False; s.side_turn(0); s.unaware=False; s.calm=0 if s.hot else s.calm+1
            if not any(u.side and u.up for u in s.units): break
            s.side_turn(1)
            if not any(u.side==0 and u.up for u in s.units): break
        win=not any(u.side and u.up for u in s.units)
        me=[u for u in s.units if u.side==0]
        lost=sum(u.lost or (not win and not u.up) for u in me)
        return win,s.turn,hurt0-sum(u.str for u in me),lost,sum(u.was_down for u in me),s.used

def off(c,r): return (c-r//2,r)          # column,row -> axial
COVER={off(8,2):30,off(8,6):30,off(11,5):15,off(8,3):30,off(8,5):30,off(9,4):30,off(9,6):15,off(4,3):15,off(4,6):15,off(5,4):15,off(2,4):15,off(3,5):15,off(7,8):15,off(9,8):15}
def enemies(watch):
    e=[Unit('e_rifles',1,off(8,3),3),Unit('e_mg',1,off(9,4),3),Unit('e_rifles',1,off(8,5),3),Unit('e_rifles',1,off(9,6),3)]
    if SPREAD: e[0].pos=e[0].post=off(8,2); e[2].pos=e[2].post=off(8,6); e[3].pos=e[3].post=off(9,8)
    if EXTRA: e.append(Unit('e_rifles',1,off(11,5),3))
    for x in e: x.watch=watch
    return e
TEAM=['rifles','rifles','mg','scouts']
START={'front':[off(2,3),off(2,5),off(2,4),off(1,4)],
       'flank':[off(8,9),off(9,10),off(4,3),off(7,10)],
       'ambush':[off(8,7),off(10,4),off(5,4),off(10,6)]}
def one(a):
    mode,ban,seed,start,leash=a
    me=[Unit(k,0,p,0,mode=='ambush' or (mode=='quiet' and k=='rifles')) for k,p in zip(TEAM,START[start])]
    return Fight(COVER,me+enemies(mode!='ambush'),random.Random(seed),ban,mode=='ambush',leash).run()

def report(pool,name,mode,start,ban=(),n=400,leash=LEASH):
    R=pool.map(one,[(mode,ban,i,start,leash) for i in range(n)],chunksize=20)
    W=[r[0] for r in R]; m=lambda k:sum(r[k] for r in R)/n
    t=sorted(r[1] for r in R); u=Counter()
    for r in R: u+=r[5]
    tot=sum(u.values())
    print(f"{name:34s} win {100*sum(W)/n:4.0f}%  turns {m(1):4.1f} (10-90%: {t[n//10]}-{t[9*n//10]})  strength lost {m(2):4.1f}  downs {m(4):.2f}  units lost {m(3):.2f}  0 lost {100*sum(r[3]==0 for r in R)/n:3.0f}%")
    print("      "+", ".join(f"{k} {100*v/tot:.0f}%" for k,v in u.most_common()))

def duel():
    print(f"== One target, strength {E_STR}, heavy cover: actions until out (50,000 runs)")
    rng=random.Random(1)
    for name,c,fix in [('frontal',45,0),('frontal, pinned',70,0),('flank',75,0),('flank, pinned',100,0),('hidden shot, then flank',None,0)]:
        out=Counter()
        for _ in range(50000):
            s,k=E_STR,0
            while s>0:
                k+=1
                if c is None and k==1: s-=5
                elif rng.randrange(100)<(c or 75): s-=rng.randint(3,5)
            out[k]+=1
        print(f"{name:26s} mean {sum(k*v for k,v in out.items())/50000:.1f}  within 2: {out[2]/500+out[1]/500:.0f}%  within 3: {sum(out[i] for i in (1,2,3))/500:.0f}%  5 or more: {sum(v for k,v in out.items() if k>4)/500:.0f}%")

if __name__=='__main__':
    n=int(sys.argv[1]) if len(sys.argv)>1 else 400
    simple=('storm','grenade','suppress','mark','takedown')
    print(f'== Settings: pinned shooter -{PINNED_SHOOTER}, enemy strength {E_STR}, extra enemy {EXTRA}, spread {SPREAD}, leash {LEASH}, area pin {AREA}, set-up {SETUP}')
    with Pool() as p:
        print(f"== Skirmish: 2 rifles, machine gun, scouts against 3 rifles and a machine gun ({n} runs each)")
        report(p,'Frontal, only shooting','x','front',simple,n)
        report(p,'Frontal, all actions','x','front',(),n)
        report(p,'Flank, seen, only shooting','x','flank',simple,n)
        report(p,'Flank + pin, seen','x','flank',(),n)
        report(p,'Flank + pin, rifles unseen','quiet','flank',(),n)
        report(p,'Ambush, all hidden','ambush','ambush',(),n)
