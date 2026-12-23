import numpy as np, json
from scipy.ndimage import gaussian_filter as G, zoom, map_coordinates, distance_transform_edt as edt
from scipy.interpolate import splprep, splev
from scipy.spatial import cKDTree
from PIL import Image
W,H=3200,2136; w=130.6
rng=np.random.default_rng(11)
def hexc(c,r): return ((c+.5+(r&1)*.5)*w,(r*.8660+.5774)*w+20)
def P(c,r): return ((c+.5)*w,(r*.866+.5774)*w+20)
Y,X=np.mgrid[0:H,0:W].astype(np.float32)
def noise(scale,seed,octaves=4):
    r=np.random.default_rng(seed); out=np.zeros((H,W),np.float32); a=1
    for o in range(octaves):
        s=max(scale/2**o,2); g=r.standard_normal((int(H/s)+5,int(W/s)+5)).astype(np.float32)
        c=np.array([Y/s+1,X/s+1]); out+=a*map_coordinates(g,c,order=3,mode='reflect'); a*=.5
    return out/out.std()
print('noise')
n1=noise(520,1,5); n2=noise(140,2,4); n3=noise(9,3,2); wx=noise(230,4,4)*20; wy=noise(230,5,4)*20
def spline(pts,n=900):
    p=np.array([P(*q) for q in pts]).T; t,_=splprep(p,s=0,k=min(3,len(pts)-1)); return np.array(splev(np.linspace(0,1,n),t)).T
def dist(line):
    m=np.ones((H,W),bool)
    d=np.concatenate([np.linspace(line[i],line[i+1],8,endpoint=False) for i in range(len(line)-1)]).astype(int)
    ok=(d[:,0]>=0)&(d[:,0]<W)&(d[:,1]>=0)&(d[:,1]<H); m[d[ok,1],d[ok,0]]=False
    return edt(m).astype(np.float32)
river=spline([(20.6,-1),(19.6,1.5),(20.2,4),(18.9,6.2),(18.7,8),(19.6,10.2),(18.3,12.6),(18.9,15),(18,18.5)])
main=spline([(-1,8.4),(3,8.1),(6.5,7.7),(10,7.4),(13,7.1),(15.2,7.05),(18.7,7.1),(21,6.4),(25,6.8)])
south=spline([(14.6,7.1),(13.9,8.6),(12.4,10),(9.3,11.2),(7.2,13.4),(6.7,18)])
north=spline([(15.2,7),(15.6,5.2),(14.6,3.2),(15,1),(14.6,-1)])
east=spline([(21,6.4),(21.8,9),(21.2,12),(22.2,18)])
lane=spline([(6.5,7.7),(6.3,10),(7.2,13.4)])
print('dist')
dr=dist(river); dm=dist(main); ds=np.minimum.reduce([dist(l) for l in (south,north,east)]); dl=dist(lane)
def hill(c,r,rx,ry,h,a=0):
    x,y=P(c,r); u=(X+wx*2-x)/(rx*w); v=(Y+wy*2-y)/(ry*w); ca,sa=np.cos(a),np.sin(a); u,v=u*ca+v*sa,-u*sa+v*ca
    return h*np.exp(-(u*u+v*v))
h=hill(4.2,3.2,3.4,1.9,95,.3)+hill(10.4,3.4,2.6,2,40)+hill(22.4,3,2.6,2.2,85,-.3)+hill(23,12.6,2.4,3,70)+hill(3,14.5,3.6,1.8,48)+hill(12.6,13.6,3,1.8,38,.1)+hill(2,8,2,1.5,15)
h+=n1*7+n2*2.2+20; h*=1-.75*np.exp(-(dr/(1.6*w))**2); h=G(h,6)
def blob(cs):
    m=np.zeros((H,W),np.float32)
    for c,r,R in cs:
        x,y=P(c,r); m=np.maximum(m,1-np.hypot(X+wx*1.5-x,Y+wy*1.5-y)/(R*w))
    return m
f=blob([(8.6,2.6,1.5),(10.2,3.2,1.8),(11.9,3.7,1.5),(11.4,1.6,1.3),(12.6,12.6,1.5),(14.4,12.2,1.6),(16,12.8,1.3),(14,14,1.7),(11,13.6,1.1),(1.2,1.2,1.6),(2.8,.4,1.4),(23.6,9.8,1.2),(22.8,1,1.6),(24.2,2.2,1.3),(1,12.3,1.2),(4,15.6,1.6),(8.8,15.8,.9),(17.2,1,1),(20.8,14.4,.9)])
road=np.minimum(dm-6,np.minimum(ds-2,dl))
forest=np.clip(G(((f>0)&(road>22)&(dr>58)).astype(np.float32),3),0,1)
vil=blob([(14.4,6.9,1.35),(15.5,6.6,1.1),(15.3,7.6,.9)])
# fields
pts=rng.uniform((-150,-150),(W+150,H+150),(34,2))
for _ in range(6):
    g=rng.uniform((-150,-150),(W+150,H+150),(6000,2)); ii=cKDTree(pts).query(g)[1]; pts=np.array([g[ii==k].mean(0) if (ii==k).any() else pts[k] for k in range(34)])
xx=X+wx*.5; yy=Y+wy*.5
d,i=cKDTree(pts).query(np.stack([xx.ravel(),yy.ravel()],1),k=2,workers=4); redge=((d[:,1]-d[:,0])*.5).reshape(H,W).astype(np.float32); rid=i[:,0].reshape(H,W)
ra=rng.normal(0,.55,34); cw=rng.uniform(150,250,34); ch=rng.uniform(62,112,34)
u=(xx-pts[rid,0])*np.cos(ra[rid])+(yy-pts[rid,1])*np.sin(ra[rid]); v=-(xx-pts[rid,0])*np.sin(ra[rid])+(yy-pts[rid,1])*np.cos(ra[rid])
cu=np.floor(u/cw[rid]+50).astype(int); fu=(u/cw[rid]+50-cu)*cw[rid]; off=((cu*37+rid*11)%10)/10
cv=np.floor(v/ch[rid]+off+50).astype(int); fv=(v/ch[rid]+off+50-cv)*ch[rid]
edge=np.minimum.reduce([fu,cw[rid]-fu,fv,ch[rid]-fv,redge]).astype(np.float32)*1.6
fid=(rid*7919+cu*104729+cv*1299709)%4099
ang=np.zeros(4099); kind=rng.choice(6,4099,p=[.26,.2,.18,.14,.12,.1])
K=kind[fid]; A=ra[rid]+np.pi/2*(1-(fid%5==0)); stripe=np.sin((X*np.cos(A)+Y*np.sin(A))*2*np.pi/np.array([13,17,11,22,14,16])[K])
nofield=np.clip(G(((vil>.05)|(forest>.4)|(dr<75)).astype(np.float32),7),0,1)
gy,gx=np.gradient(G(h,3)); 
def shade(z,az=(-.62,-.78),alt=.75):
    nx,ny,nz=-gx*z,-gy*z,1; l=np.sqrt(nx*nx+ny*ny+1); L=np.array([az[0],az[1],alt]); L/=np.linalg.norm(L); return (nx*L[0]+ny*L[1]+L[2])/l
def col(hexs): return np.array([int(hexs[k:k+2],16) for k in (1,3,5)],np.float32)/255
def mix(img,c,a): 
    c=np.asarray(c,np.float32); return img*(1-a[...,None])+c*a[...,None]
def sm(x,a,b): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def line(dv,r,s=1.3): return 1-sm(dv,r-s,r+s)
def contour(step,wid):
    g=np.hypot(gx,gy)+1e-4; k=h/step; t=np.abs(k-np.round(k))*step/g; return 1-sm(t,wid-.7,wid+.9)
fine=noise(3,8,2)
def save(img,name): 
    Image.fromarray((np.clip(img,0,1)*255+.5).astype(np.uint8)).save(name)
rw=36+n2*3
# ---------- A printed sheet
print('A')
im=np.ones((H,W,3),np.float32)*col('#e6dfcc')
s=shade(.9); s0=.75/np.hypot(1,.75); 
im=mix(im,col('#d9d2b4'),(K%3==0)*(1-nofield)*.55); im=mix(im,col('#dcd6c6'),(K%3==1)*(1-nofield)*.6)
im=mix(im,col('#a3ab86'),forest*.62)
im=mix(im,col('#8a8a63'),line(np.abs(forest-.5)*40,1.5)*.6)
im*=np.clip(1+(s-s0)*.62,.62,1.12)[...,None]
im=mix(im,col('#8f8468'),(1-sm(edge,1.2,3.2))*(1-nofield)*.35)
im=mix(im,col('#9a6a44'),contour(8,.9)*.5); im=mix(im,col('#8a5732'),contour(40,1.9)*.6)
im=mix(im,col('#54707c'),line(dr,rw+3)); im=mix(im,col('#a9bcc0'),line(dr,rw)); im=mix(im,col('#7d98a1'),line(np.abs(dr-rw*.55),.9)*.5)
im=mix(im,col('#4b4238'),line(dl,4)*.8); im=mix(im,col('#e6dfcc'),line(dl,2)); 
im=mix(im,col('#4b4238'),line(ds,8)); im=mix(im,col('#efe7d0'),line(ds,5.2)); im=mix(im,col('#4b4238'),line(dm,11.5)); im=mix(im,col('#c98f5c'),line(dm,8))
im*=(1+fine*.012+noise(700,31,3)*.012)[...,None]
for fx in (W/3,2*W/3): im*=(1-.10*np.exp(-np.abs(X-fx)/5)+.05*np.exp(-np.abs(X-fx-9)/8))[...,None]
im*=(1-.10*np.exp(-np.abs(Y-H/2)/5)+.05*np.exp(-np.abs(Y-H/2-9)/8))[...,None]
save(im,'a.png')
# ---------- B painted relief
print('B')
im=np.ones((H,W,3),np.float32)*col('#8b8a60')
pal=np.array([col(c) for c in ['#97925f','#7f8557','#a89a68','#8d7b57','#74794f','#b0a273']])
im=mix(im,[0,0,0],np.zeros((H,W),np.float32)); a=(1-nofield)*.85; im=im*(1-a[...,None])+pal[K]*a[...,None]
im*=(1+stripe*.045*(1-nofield)+n2*.025+fine*.035+n1*.02)[...,None]
im=mix(im,col('#565c3a'),(1-sm(edge,2,8))*(1-nofield)*.7)
im=mix(im,col('#474e33'),forest*.95); im=mix(im,col('#988d6c'),np.clip(vil*3,0,.75))
im=mix(im,col('#6d7350'),1-sm(dr,45,95)); s=shade(1.7); 
im=mix(im,col('#978a66'),line(dr,rw+9,5)); im=mix(im,col('#4d5f60'),line(dr,rw,2.5)); im=mix(im,col('#6b7f7d'),(1-sm(dr,0,24))*.55*(.7+.3*n3.clip(-1,1)))
im*=np.clip(1+(s-s0)*1.15,.42,1.35)[...,None]
im=mix(im,col('#b3a27a'),line(dl,6,3)*.7)
for dv,r in ((ds,9),(dm,13)): im=mix(im,col('#6a5d43'),line(dv,r+4,4)*.6); im=mix(im,col('#bfae86'),line(dv,r,2.5)*.92); im=mix(im,col('#9c8b66'),line(dv,2.5,2)*.45)
lamp=1.14-.5*np.clip(np.hypot((X-W*.47)/W,(Y-H*.42)/H*.8),0,1)**1.5*1.7
im=im*lamp[...,None]*np.array([1.03,1,.93]); g=im.mean(2,keepdims=True); im=g+(im-g)*.86
save(im,'b.png')
# ---------- B painted relief
print('D')
im=np.ones((H,W,3),np.float32)*col('#8b8a60')
pal=np.array([col(c) for c in ['#8b885f','#80835b','#968d66','#887d5d','#7a7d57','#9a9069']])
im=mix(im,[0,0,0],np.zeros((H,W),np.float32)); a=(1-nofield)*.85; im=im*(1-a[...,None])+pal[K]*a[...,None]
im*=(1+stripe*.02*(1-nofield)+n2*.025+fine*.035+n1*.02)[...,None]
im=mix(im,col('#565c3a'),(1-sm(edge,2,8))*(1-nofield)*.5)
im=mix(im,col('#474e33'),forest*.95); im=mix(im,col('#988d6c'),np.clip(vil*3,0,.75))
im=mix(im,col('#6d7350'),1-sm(dr,45,95)); s=shade(1.7); 
im=mix(im,col('#978a66'),line(dr,rw+9,5)); im=mix(im,col('#4d5f60'),line(dr,rw,2.5)); im=mix(im,col('#6b7f7d'),(1-sm(dr,0,24))*.55*(.7+.3*n3.clip(-1,1)))
im*=np.clip(1+(s-s0)*1.15,.42,1.35)[...,None]
im=mix(im,col('#b3a27a'),line(dl,6,3)*.7)
for dv,r in ((ds,9),(dm,13)): im=mix(im,col('#6a5d43'),line(dv,r+4,4)*.6); im=mix(im,col('#bfae86'),line(dv,r,2.5)*.92); im=mix(im,col('#9c8b66'),line(dv,2.5,2)*.45)
lamp=1.14-.5*np.clip(np.hypot((X-W*.47)/W,(Y-H*.42)/H*.8),0,1)**1.5*1.7
im=im*lamp[...,None]*np.array([1.03,1,.93]); g=im.mean(2,keepdims=True); im=g+(im-g)*.74
save(im,'d.png')
# ---------- C dusk
print('C')
im=np.ones((H,W,3),np.float32)*col('#454c46')
pal=np.array([col(c) for c in ['#4d544a','#424a44','#575a4c','#4c4a42','#3f4842','#5b5e51']]); im=im*(1-a[...,None])+pal[K]*a[...,None]
im*=(1+stripe*.035*(1-nofield)+n2*.03+fine*.035)[...,None]
im=mix(im,col('#262d29'),(1-sm(edge,2,7))*(1-nofield)*.6); im=mix(im,col('#222a26'),forest*.95); im=mix(im,col('#494a43'),np.clip(vil*3,0,.7))
gx0=shade(2.3,(-.86,-.5),.5); sc=.5/np.sqrt(.86**2+.5**2+.25)
im*=np.clip(1+(gx0-sc)*1.15,.4,1.75)[...,None]
im+= (np.clip(gx0-sc-.03,0,1)*.17)[...,None]*np.array([1.0,.72,.42])
im=mix(im,col('#c9c3a8'),contour(8,.7)*.10); im=mix(im,col('#c9c3a8'),contour(40,1.2)*.20)
im=mix(im,col('#1c2628'),line(dr,rw+5,4)); im=mix(im,col('#5f7277'),line(dr,rw,2.5)); im=mix(im,col('#8b979a'),(1-sm(dr,0,20))*.4)
im=mix(im,col('#6f6d5f'),line(dl,5,3)*.6)
for dv,r in ((ds,8),(dm,12)): im=mix(im,col('#1f2421'),line(dv,r+4,3)*.6); im=mix(im,col('#827d6a'),line(dv,r,2.2)*.9)
im*=(1.12-.42*np.clip(np.hypot((X-W*.47)/W,(Y-H*.42)/H*.8),0,1)**1.4*1.7)[...,None]
save(im,'c.png')
# geometry for the canvas layer
trees=[];s=25
for y in np.arange(0,H,s*.86):
    for x in np.arange(0,W,s):
        px,py=x+rng.uniform(-9,9),y+rng.uniform(-9,9); xi,yi=int(np.clip(px,0,W-1)),int(np.clip(py,0,H-1))
        if forest[yi,xi]>.55: trees.append([round(px),round(py),round(rng.uniform(13,20),1),round(rng.random(),2)])
        elif edge[yi,xi]<9 and nofield[yi,xi]<.2 and kind[fid[yi,xi]]%2==0 and road[yi,xi]>18 and rng.random()<.5: trees.append([round(px),round(py),round(rng.uniform(7,12),1),round(rng.random(),2)])
        elif 52<dr[yi,xi]<85 and road[yi,xi]>25 and rng.random()<.22: trees.append([round(px),round(py),round(rng.uniform(9,15),1),round(rng.random(),2)])
houses=[]
def add(line_,t0,t1,step,off):
    seg=np.r_[0,np.cumsum(np.hypot(*np.diff(line_,axis=0).T))]
    for u in np.arange(t0,t1,step):
        k=int(np.searchsorted(seg,u)); 
        if k>=len(line_)-1: break
        t=line_[k+1]-line_[k]; an=np.arctan2(t[1],t[0])
        for sg in (-1,1):
            if rng.random()<.12: continue
            L,B=rng.uniform(38,62),rng.uniform(25,33); o=off+B/2+rng.uniform(4,22); c=line_[k]+sg*o*np.array([-np.sin(an),np.cos(an)]); r=an+rng.normal(0,.07)+(np.pi/2 if rng.random()<.3 else 0)
            if dr[int(c[1])%H,int(c[0])%W]<75 or any(np.hypot(c[0]-q[0],c[1]-q[1])<(L+q[2])*.42+2 for q in houses): continue
            houses.append([float(c[0]),float(c[1]),L,B,float(r),float(rng.random())])
L=lambda c:float(np.hypot(*np.diff(main[:int(np.argmin(np.abs(main[:,0]-P(c,0)[0])))],axis=0).T).sum())
add(main,L(13.3),L(16.7),64,16); add(north,20,300,60,14); add(south,20,190,58,14)
for c,r in ((5.6,11.2),(21.9,7.9),(9.2,9.3)):
    x,y=P(c,r); 
    for dx,dy,l,b,a in ((0,0,58,30,.2),(52,38,44,24,1.75),(-34,50,36,22,.2)): houses.append([x+dx,y+dy,l,b,a,float(rng.random())])
houses=[q for q in houses if road[int(q[1]),int(q[0])]>2]
json.dump(dict(trees=trees,houses=houses),open('geo.json','w')); print(len(trees),len(houses))
