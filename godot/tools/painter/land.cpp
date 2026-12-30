// Земля большого края. Готовой картинки целиком нет: рисуем цветную основу в 1/3 размера и поля в 1/4,
// а дороги, реки, траву и бумагу поверх неё в полном размере рисует игра (shaders/map_land.gdshader).
//   ./land <описание.txt> <куда>   описание готовит tools/regions/build_region.py
#include "paint.h"
#include <map>
struct Pt{F x,y;};
struct Line{string kind;F w;vector<Pt>p;};
struct Blob{F x,y,a,b,s;};
static F WW,HH;
// расстояние до ломаной в условных пикселях, делённое на ширину дороги
static void stamp(V&d,int W,int H,F K,const Line&l,F mx){for(size_t i=0;i+1<l.p.size();i++){F ax=l.p[i].x/K,ay=l.p[i].y/K,bx=l.p[i+1].x/K-ax,by=l.p[i+1].y/K-ay,L=bx*bx+by*by+1e-6f,m=mx*l.w/K;
 for(int y=max(0,(int)(min(ay,ay+by)-m));y<=min(H-1,(int)(max(ay,ay+by)+m));y++)for(int x=max(0,(int)(min(ax,ax+bx)-m));x<=min(W-1,(int)(max(ax,ax+bx)+m));x++){F t=cl(((x-ax)*bx+(y-ay)*by)/L),q=hypotf(x-ax-bx*t,y-ay-by*t)*K/l.w;F&o=d[(size_t)y*W+x];o=min(o,q);}}}
int main(int c,char**v){FILE*f=fopen(v[1],"r");string dir=v[2];char w[64];vector<Line>roads,rivers,beds;map<string,vector<Blob>>lands;vector<Blob>lakes;
 while(fscanf(f,"%63s",w)==1){string k=w;if(k=="size"){if(fscanf(f,"%f %f",&WW,&HH)!=2)return 1;}
  else if(k=="road"||k=="river"||k=="bed"){Line l;l.kind=k;int n;if(fscanf(f,"%f %d",&l.w,&n)!=2)return 1;for(int i=0;i<n;i++){Pt p;if(fscanf(f,"%f %f",&p.x,&p.y)!=2)return 1;l.p.push_back(p);}(k=="road"?roads:k=="river"?rivers:beds).push_back(l);}
  else{Blob b;if(k=="land"){if(fscanf(f,"%63s",w)!=1)return 1;}if(fscanf(f,"%f %f %f %f %f",&b.x,&b.y,&b.a,&b.b,&b.s)!=5)return 1;(k=="lake"?lakes:lands[w]).push_back(b);}}
 fclose(f);
 auto field=[&](const vector<Line>&ls,F K,F mx){int W=ceilf(WW/K),H=ceilf(HH/K);V d((size_t)W*H,1e4f);for(auto&l:ls)stamp(d,W,H,K,l,mx);return d;};
 auto lake=[&](F x,F y){F q=1e4;for(auto&b:lakes){F u=hypotf((x-b.x)/b.a,(y-b.y)/b.b);q=min(q,31+(u-1)*min(b.a,b.b));}return q;};
 auto wgt=[&](const char*k,F x,F y,F n){F r=0;for(auto&b:lands[k]){F dx=(x-b.x)/b.a,dy=(y-b.y)/b.b;if(fabsf(dx)>1.6f||fabsf(dy)>1.6f)continue;r=max(r,b.s*(1-sm(.62f,1.12f,hypotf(dx,dy)+n)));}return r;};
 // --- цветная основа
 {const F K=3;int W=ceilf(WW/K),H=ceilf(HH/K);V dr=field(rivers,K,240),dro=field(roads,K,90),db=field(beds,K,1.6f);
  V hh((size_t)W*H);
  #pragma omp parallel for
  for(int y=0;y<H;y++)for(int x=0;x<W;x++){F X=x*K,Y=y*K;F d=min(dr[(size_t)y*W+x],lake(X,Y));F n=fb(X*.0024f,Y*.0038f,3,5);F riv=sm(150,30,d);hh[(size_t)y*W+x]=(n-.5f)*150*(1-riv*.7f)-riv*16-sm(46,34,d)*14;}
  Ref R(W,H);R.hmin=1e9;
  #pragma omp parallel for
  for(int y=0;y<H;y++)for(int x=0;x<W;x++){size_t i=(size_t)y*W+x;F X=x*K,Y=y*K;F gx=(hh[(size_t)y*W+min(x+1,W-1)]-hh[(size_t)y*W+max(x-1,0)])/(2*K),gy=(hh[(size_t)min(y+1,H-1)*W+x]-hh[(size_t)max(y-1,0)*W+x])/(2*K);
   F nl=1/sqrtf(1+gx*gx*2+gy*gy*2);F L=cl(.79f+(gx*.62f+gy*.35f)*.62f*nl);
   F n1=fb(X*.0032f,Y*.0045f,4,11),n2=fb(X*.012f,Y*.017f,4,12),nn=(fb(X*.006f,Y*.006f,3,70)-.5f)*.7f,nor=sm(6300,3000,Y+(n1-.5f)*1400);
   C c=mix(hex(0xb8b56a),hex(0xd2be7e),cl(n1*2.2f-.65f));c=mix(c,hex(0x93a45a),cl((n2-.45f)*2.2f)*.42f);C cn=mix(hex(0xa9ab84),hex(0xc3b894),cl(n1*2.2f-.6f));c=mix(c,cn,nor*.75f);
   F fo=wgt("forest",X,Y,nn),si=wgt("silver",X,Y,nn),dy=wgt("dry",X,Y,nn),rk=wgt("rock",X,Y,(n2-.5f)*.7f),ma=wgt("marsh",X,Y,(n2-.5f)*.8f),tw=wgt("town",X,Y,nn),fi=wgt("field",X,Y,nn*.6f);
   c=mix(c,mix(hex(0xd6b878),hex(0xc99f62),cl(n1*2.4f-.7f)),dy*.86f);c=mix(c,hex(0xdcc58f),dy*cl((n2-.48f)*3)*.5f);
   c=mix(c,mix(hex(0xc2c6ae),hex(0xaeb8a6),cl(n1*2-.5f)),si*.72f);
   c=mix(c,mix(hex(0x71834c),hex(0x6f7f64),nor),fo*.72f);
   c=mix(c,mix(hex(0xc4ab7c),hex(0xb0a894),nor),rk*.74f);
   c=mix(c,hex(0x7f9670),ma*.55f);c=mix(c,hex(0xc8b283),tw*.42f);
   // полосы пашни: лоскуты с разным цветом
   if(fi>.02f){F ca=.92f,sa=.39f,u=(X*ca+Y*sa)/250,q=(-X*sa+Y*ca)/170;u+=(vn(q*.7f,3,5)-.5f)*.7f;int a=floorf(u),b=floorf(q+(vn(u*.6f,9,6)-.5f)*.5f);F h=hf(a,b,91);F fu=u-floorf(u),fq=q+(vn(u*.6f,9,6)-.5f)*.5f;fq-=floorf(fq);F in=sm(.02f,.05f,min(min(fu,1-fu),min(fq,1-fq)*.8f));C fc=h<.3f?hex(0xdcc06c):h<.55f?hex(0xb9ba62):h<.78f?hex(0xc9a566):hex(0x9fb05e);F st=.5f+.5f*sinf((h<.5f?q:u)*62);c=mix(c,fc*(1-.07f*st),fi*in*(h<.86f?.62f:.0f));if(in<.6f)L-=.10f*fi*(1-in);}
   F bd=1-sm(.55f,1.1f,db[i]+(n2-.5f)*.9f);if(db[i]<3)c=mix(c,hex(0xe0c793),bd*.7f);
   F dw=min(dr[i],lake(X,Y));c=mix(c,hex(0x8da35c),sm(170,60,dw)*.35f*(1-dy*.7f));
   F tr=sm(60,20,dro[i]);c=mix(c,hex(0xc9b483),tr*.28f);L=mix(L,.80f,tr*.5f);
   R.c[i]=mix(c,C{1,.97f,.88f},.10f);R.L[i]=min(1.f,.80f+(L-.80f)*.55f+.03f);R.m[i]=1;}
  // заливки акварели, как wash() в paint.h, но с шагом K, чтобы пятна были того же размера, что у гор
  size_t N=(size_t)W*H;V L=R.L;blur(L,W,H,1);const F T[4]={.74f,.50f,.31f,.13f};vector<V>M(4,V(N));V E(N,0);const int seed=7;
  for(int k=0;k<4;k++){
   #pragma omp parallel for
   for(int y=0;y<H;y++)for(int x=0;x<W;x++){F X=x*K,Y=y*K;size_t i=(size_t)y*W+x;F n=(fb(X*.012f,Y*.012f,4,seed+k*7)-.5f)*.15f+(vn(X*.11f,Y*.11f,seed+k)-.5f)*.05f;M[k][i]=sm(T[k]+.03f,T[k]-.03f,L[i]+n);}
   V b=M[k];blur(b,W,H,1);for(size_t i=0;i<N;i++)E[i]+=M[k][i]*cl((1-b[i])*2)*(k==0?.08f:.07f);}
  Img o(W,H);
  #pragma omp parallel for
  for(int y=0;y<H;y++)for(int x=0;x<W;x++){size_t i=(size_t)y*W+x;F X=x*K,Y=y*K;F pool=fb(X*.008f,Y*.008f,3,seed+50);C p=mix(C{1,.985f,.945f},R.c[i],cl(.62f+pool*.5f));C cool{.93f,.93f,.95f},deep{.88f,.88f,.93f};   // мягче, чем у гор: на ровной земле глубокие тени выглядят пятнами
   p=mul(p,mix(C{1,1,1},C{.96f,.94f,.91f},M[0][i]));p=mul(p,mix(C{1,1,1},cool,M[1][i]));p=mul(p,mix(C{1,1,1},deep,M[2][i]));p=mul(p,mix(C{1,1,1},deep,M[3][i]));p=p*(1-E[i]);F*q=o.p(x,y);q[0]=cl(p.r);q[1]=cl(p.g);q[2]=cl(p.b);q[3]=1;}
  o.save(dir+"/land_w.pam");
  // --- поля: R дорога, G вода со знаком, B каменистость (штрихи вместо травы)
  const F Q=4;int w=ceilf(WW/Q),h=ceilf(HH/Q);V a=field(roads,Q,70),b=field(rivers,Q,150);Img g(w,h);
  #pragma omp parallel for
  for(int y=0;y<h;y++)for(int x=0;x<w;x++){size_t i=(size_t)y*w+x;F X=x*Q,Y=y*Q;F n2=(fb(X*.012f,Y*.017f,3,12)-.5f)*.7f;F st=max(max(wgt("rock",X,Y,n2),wgt("dry",X,Y,n2)*.55f),wgt("town",X,Y,n2)*.8f);F*q=g.p(x,y);q[0]=cl(a[i]/64);q[1]=cl(min(b[i],lake(X,Y))/128);q[2]=cl(st);q[3]=1;}
  g.save(dir+"/fields_w.pam");printf("land %d %d fields %d %d\n",W,H,w,h);}
 // --- бесшовная плитка: R трава пером, G штрихи склона, B зерно бумаги
 {const int S=1024;Ink A(S,S),B(S,S);Rng g(5);auto put=[&](Ink&I,vector<pair<F,F>>p,F wd,F s,int sd){for(int j=-1;j<=1;j++)for(int i=-1;i<=1;i++){auto q=p;bool in=false;for(auto&e:q){e.first+=i*S;e.second+=j*S;if(e.first>-20&&e.second>-20&&e.first<S+20&&e.second<S+20)in=true;}if(in)I.line(q,wd,s,sd);}};
  for(int k=0;k<1250;k++){F x=g.f()*S,y=g.f()*S,s=g.r(4,8);int sd=g.s;for(int q=-1;q<=1;q++)put(A,{{x+q*2.4f,y},{x+q*3.4f,y-s*.6f},{x+q*4.6f+1,y-s*(q?.8f:1.1f)}},1.f,.6f,sd+q);}
  for(int k=0;k<330;k++){F x=g.f()*S,y=g.f()*S;int sd=g.s;if(k%5==0){F r=g.r(3,7);vector<pair<F,F>>p;for(int q=0;q<=9;q++){F a=q/9.f*6.283f,rr=r*(1+.3f*(vn(q*1.3f,k,9)-.5f));p.push_back({x+cosf(a)*rr*1.3f,y+sinf(a)*rr*.75f});}put(B,p,1.1f,.6f,sd);}else for(int q=0;q<4;q++){F X=x+q*7,Y=y+q*1.5f;put(B,{{X,Y},{X+3,Y+4},{X+5,Y+9+g.f()*5}},1.f,.5f,sd+q);}}
  Img o(S,S);auto per=[&](int x,int y,F f,int s){int n=lroundf(S*f);F a=(F)x/S*n,b=(F)y/S*n;int i=floorf(a),j=floorf(b);F u=a-i,v=b-j;u=u*u*(3-2*u);v=v*v*(3-2*v);auto H=[&](int p,int q){return hf(((p%n)+n)%n,((q%n)+n)%n,s);};return mix(mix(H(i,j),H(i+1,j),u),mix(H(i,j+1),H(i+1,j+1),u),v);};
  for(int y=0;y<S;y++)for(int x=0;x<S;x++){F*q=o.p(x,y);q[0]=A.a[y*S+x];q[1]=B.a[y*S+x];q[2]=per(x,y,.7f,40)*.5f+per(x,y,.33f,41)*.5f;q[3]=1;}o.save(dir+"/tile_w.pam");}
}
