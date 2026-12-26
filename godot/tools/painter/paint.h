// Рисовальщик: рельеф -> буфер формы -> картина мазками или чернила с акварелью
#include <cmath>
#include <vector>
#include <cstdio>
#include <cstdint>
#include <algorithm>
#include <string>
#include <random>
using namespace std;
typedef float F; typedef vector<F> V;
struct C{F r,g,b;}; static C operator*(C a,F s){return{a.r*s,a.g*s,a.b*s};} static C operator+(C a,C b){return{a.r+b.r,a.g+b.g,a.b+b.b};} static C mul(C a,C b){return{a.r*b.r,a.g*b.g,a.b*b.b};}
static F cl(F x,F a=0,F b=1){return x<a?a:x>b?b:x;} static F mix(F a,F b,F t){return a+(b-a)*t;} static C mix(C a,C b,F t){return a*(1-t)+b*t;} static F sm(F a,F b,F x){F t=cl((x-a)/(b-a));return t*t*(3-2*t);}
static C hex(int h){auto f=[](int v){return powf(v/255.f,1.f);};return{f(h>>16&255),f(h>>8&255),f(h&255)};}
static uint32_t hs(int x,int y,int s){uint32_t h=x*374761393u+y*668265263u+s*2246822519u;h=(h^(h>>13))*1274126177u;return h^(h>>16);}
static F hf(int x,int y,int s){return (hs(x,y,s)&0xffffff)/16777216.f;}
static F vn(F x,F y,int s=0){int i=floorf(x),j=floorf(y);F u=x-i,v=y-j;u=u*u*u*(u*(u*6-15)+10);v=v*v*v*(v*(v*6-15)+10);return mix(mix(hf(i,j,s),hf(i+1,j,s),u),mix(hf(i,j+1,s),hf(i+1,j+1,s),u),v);}
static F fb(F x,F y,int o=4,int s=0){F a=.5,t=0,n=0;for(int i=0;i<o;i++){t+=a*vn(x,y,s+i*17);n+=a;F X=x*1.62f+y*1.18f+7.3f;y=-x*1.18f+y*1.62f+3.1f;x=X;a*=.5;}return t/n;}
static F rdg(F x,F y,int o=5,int s=0){F a=.5,t=0,n=0,w=1;for(int i=0;i<o;i++){F r=1-fabsf(vn(x,y,s+i*13)*2-1);r*=r;t+=a*r*w;n+=a;w=cl(r*1.6f);F X=x*1.6f+y*1.2f+5.3f;y=-x*1.2f+y*1.6f+1.7f;x=X;a*=.5;}return t/n;}
struct Rng{uint32_t s;Rng(uint32_t a=1):s(a*2654435761u|1){}F f(){s^=s<<13;s^=s>>17;s^=s<<5;return (s&0xffffff)/16777216.f;}F r(F a,F b){return a+(b-a)*f();}};

struct Img{int W,H;V d;Img(int w=0,int h=0):W(w),H(h),d((size_t)w*h*4,0.f){}
 F*p(int x,int y){return &d[((size_t)y*W+x)*4];}
 void over(int x,int y,C c,F a){if(x<0||y<0||x>=W||y>=H||a<=0)return;F*q=p(x,y);F A=a+q[3]*(1-a);if(A<=0)return;q[0]=(c.r*a+q[0]*q[3]*(1-a))/A;q[1]=(c.g*a+q[1]*q[3]*(1-a))/A;q[2]=(c.b*a+q[2]*q[3]*(1-a))/A;q[3]=A;}
 void save(const string&f){FILE*o=fopen(f.c_str(),"wb");fprintf(o,"P7\nWIDTH %d\nHEIGHT %d\nDEPTH 4\nMAXVAL 255\nTUPLTYPE RGB_ALPHA\nENDHDR\n",W,H);vector<uint8_t>b(d.size());for(size_t i=0;i<d.size();i++)b[i]=(uint8_t)(cl(d[i])*255+.5f);fwrite(b.data(),1,b.size(),o);fclose(o);}};

// опорная картина: цвет, свет, маска, направление мазка, глубина
struct Ref{F hmin=0;int W,H;vector<C>c;V L,m,dx,dy,z,wet,snow,h,cv;Ref(int w,int h_):W(w),H(h_),c(w*h_),L(w*h_,0),m(w*h_,0),dx(w*h_,1),dy(w*h_,0),z(w*h_,1e9),wet(w*h_,0),snow(w*h_,0),h(w*h_,0),cv(w*h_,0){}};
static void blur(V&a,int W,int H,int r){if(r<1)return;V b(a.size());for(int n=0;n<2;n++){for(int y=0;y<H;y++){F s=0;for(int x=-r;x<=r;x++)s+=a[y*W+min(max(x,0),W-1)];for(int x=0;x<W;x++){b[y*W+x]=s/(2*r+1);s+=a[y*W+min(x+r+1,W-1)]-a[y*W+max(x-r,0)];}}
 for(int x=0;x<W;x++){F s=0;for(int y=-r;y<=r;y++)s+=b[min(max(y,0),H-1)*W+x];for(int y=0;y<H;y++){a[y*W+x]=s/(2*r+1);s+=b[min(y+r+1,H-1)*W+x]-b[max(y-r,0)*W+x];}}}}

// ===== живопись без контура: слои кроющих мазков от крупных к мелким =====
static void gouache(Img&o,const Ref&R,vector<F>sz,F lenK,uint32_t seed,F jit=.05){Rng g(seed);int W=R.W,H=R.H;
 for(size_t k=0;k<sz.size();k++){F w=sz[k];F st=w*(k==0?.55f:.62f);int nx=W/st+1,ny=H/st+1;vector<int>ord(nx*ny);for(size_t i=0;i<ord.size();i++)ord[i]=i;for(size_t i=ord.size()-1;i>0;i--)swap(ord[i],ord[(size_t)(g.f()*i)]);
  for(int id:ord){F x=(id%nx+g.f())*st,y=(id/nx+g.f())*st;int X=x,Y=y;if(X<0||Y<0||X>=W||Y>=H)continue;int q=Y*W+X;if(R.m[q]<.5)continue;C c=R.c[q];
   if(k){F*p=o.p(X,Y);F df=fabsf(p[0]-c.r)+fabsf(p[1]-c.g)+fabsf(p[2]-c.b);if(p[3]>.9&&df<(k==1?.09f:.13f))continue;}
   F n=(g.f()-.5f)*jit*2,t=(g.f()-.5f)*jit;c={cl(c.r+n+t*.6f),cl(c.g+n),cl(c.b+n-t*.6f)};
   F L=w*lenK*g.r(.7,1.4);int sd=g.s;F ja=(g.f()-.5f)*.5f;
   for(int dir=-1;dir<=1;dir+=2){F px=x,py=y,ox=R.dx[q]*dir,oy=R.dy[q]*dir;{F a=ja,cs=cosf(a),sn=sinf(a);F t0=ox*cs-oy*sn;oy=ox*sn+oy*cs;ox=t0;}
    for(F s=0;s<L*.5f;s+=.8f){int a=px,b=py;if(a<0||b<0||a>=W||b>=H||R.m[b*W+a]<.4)break;int qq=b*W+a;C e=R.c[qq];if(k&&s>w&&fabsf(e.r-c.r)+fabsf(e.g-c.g)+fabsf(e.b-c.b)>.34f)break;
     F dx=R.dx[qq]*dir,dy=R.dy[qq]*dir;if(dx*ox+dy*oy<0){dx=-dx;dy=-dy;}ox=mix(ox,dx,.12f);oy=mix(oy,dy,.12f);F l=hypotf(ox,oy)+1e-6f;ox/=l;oy/=l;
     F tp=1-powf(s/(L*.5f),3)*.6f;F hw=w*.5f*tp;for(F u=-hw;u<=hw;u+=.75f){F br=.62f+.38f*hf((int)(u*1.4f+50),0,sd);F ed=cl((hw-fabsf(u))*1.2f);F al=cl(br*ed*(1-.35f*s/(L*.5f)));F sh=(hf((int)(u*1.4f+50),1,sd)-.5f)*.035f;o.over((int)(px-oy*u),(int)(py+ox*u),{c.r+sh,c.g+sh,c.b+sh},al);}
     px+=ox*.8f;py+=oy*.8f;}}}}}

// ===== перо =====
struct Ink{int W,H;V a;Ink(int w,int h):W(w),H(h),a(w*h,0){}
 void dot(F x,F y,F r,F s){int x0=floorf(x-r-1),x1=ceilf(x+r+1),y0=floorf(y-r-1),y1=ceilf(y+r+1);for(int j=max(y0,0);j<=min(y1,H-1);j++)for(int i=max(x0,0);i<=min(x1,W-1);i++){F d=hypotf(i+.5f-x,j+.5f-y);F v=cl(r+.5f-d)*s;F&q=a[j*W+i];q=max(q,v);}}
 void line(const vector<pair<F,F>>&p,F w,F s,int sd){F t=0,T=0;for(size_t i=1;i<p.size();i++)T+=hypotf(p[i].first-p[i-1].first,p[i].second-p[i-1].second);for(size_t i=1;i<p.size();i++){F dx=p[i].first-p[i-1].first,dy=p[i].second-p[i-1].second,l=hypotf(dx,dy);for(F q=0;q<l;q+=.6f){F u=(t+q)/T;F pr=.55f+.75f*vn((t+q)*.05f,sd*.37f,sd);dot(p[i-1].first+dx*q/l,p[i-1].second+dy*q/l,w*.5f*pr*(.35f+.65f*sinf(3.1416f*cl(u*.94f+.03f))),s);}t+=l;}}
};
static void hatch(Ink&I,const Ref&R,F step,F len,F w,F thr,F str,uint32_t seed){Rng g(seed);V occ(R.W*R.H,0);for(F y=0;y<R.H;y+=step)for(F x=0;x<R.W;x+=step){F px=x+g.f()*step,py=y+g.f()*step;int X=px,Y=py;if(X<0||Y<0||X>=R.W||Y>=R.H)continue;int q=Y*R.W+X;if(R.m[q]<.5||occ[q]>0)continue;F lt=R.L[q]+R.snow[q]*.12f+(fb(px*.02f,py*.02f,2,9)-.5f)*.25f;F d=(thr-lt)/thr;if(d<=0||g.f()>d*2.2f+.15f)continue;
  vector<pair<F,F>>p;F L=len*(.5f+d*1.2f)*g.r(.6,1.3);F ox=R.dx[q],oy=R.dy[q];for(F s=0;s<L;s+=1.5f){int a=px,b=py;if(a<0||b<0||a>=R.W||b>=R.H)break;int k=b*R.W+a;if(R.m[k]<.5||(occ[k]>0&&occ[k]!=(F)(seed+x*7+y*13)))break;if(!p.empty()&&fabsf(R.z[k]-R.z[q])>90)break;if(R.L[k]>thr+.15f)break;p.push_back({px,py});ox=mix(ox,R.dx[k],.25f);oy=mix(oy,R.dy[k],.25f);px+=ox*1.5f;py+=oy*1.5f;}
  if(p.size()<4)continue;I.line(p,w*(.7f+d*.7f),str*cl(.55f+d*.7f),g.s);for(auto&e:p)for(int j=-2;j<=2;j++)for(int i=-2;i<=2;i++){int a=e.first+i,b=e.second+j;if(a>=0&&b>=0&&a<R.W&&b<R.H)occ[b*R.W+a]=seed+x*7+y*13;}}}
// контуры: перепады глубины и край рисунка
static void contour(Ink&I,const Ref&R,F jump,F w,int sd){int W=R.W,H=R.H;auto Z=[&](int x,int y){return (x<0||y<0||x>=W||y>=H||R.m[y*W+x]<.5)?1e5f:R.z[y*W+x];};for(int y=1;y<H-1;y++)for(int x=1;x<W-1;x++){int q=y*W+x;if(R.m[q]<.5||R.h[q]<R.hmin)continue;F z=Z(x,y);F d=max(max(Z(x,y-1),Z(x-1,y)),Z(x+1,y))-z;if(d<jump)continue;F big=cl((d-jump)/(jump*5));F n=vn(x*.018f,y*.018f,sd);if(big<.5&&n<.36f)continue;F r=w*(.35f+.65f*big)*(.45f+.95f*vn(x*.04f,y*.04f,sd+3));I.dot(x+(vn(x*.09f,y*.09f,sd+5)-.5f)*1.6f,y+(vn(x*.09f,y*.09f,sd+6)-.5f)*1.6f,r*.5f,.6f+.4f*big);}}

// ===== акварель: прозрачные заливки, тёмная кромка, зерно бумаги =====
static void wash(Img&o,const Ref&R,int seed,F warp=1){int W=R.W,H=R.H,N=W*H;V L=R.L;blur(L,W,H,3);const F T[4]={.74f,.50f,.31f,.13f};vector<V>M(4,V(N));V E(N,0);
 for(int k=0;k<4;k++){for(int y=0;y<H;y++)for(int x=0;x<W;x++){int i=y*W+x;F n=(fb(x*.012f,y*.012f,4,seed+k*7)-.5f)*.30f*warp+(vn(x*.11f,y*.11f,seed+k)-.5f)*.05f;M[k][i]=sm(T[k]+.022f,T[k]-.022f,L[i]+n);}V b=M[k];blur(b,W,H,3);for(int i=0;i<N;i++)E[i]+=M[k][i]*cl((1-b[i])*2)*(k==0?.10f:.13f);}
 V mb=R.m;blur(mb,W,H,4);
 for(int y=0;y<H;y++)for(int x=0;x<W;x++){int i=y*W+x;if(R.m[i]<=0)continue;C a=R.c[i];/* локальный цвет без света */F sn=R.snow[i];F gr=vn(x*.7f,y*.7f,seed+40)*.5f+vn(x*.33f,y*.33f,seed+41)*.5f;F pool=fb(x*.008f,y*.008f,3,seed+50);
  C p=mix(C{1,.985f,.945f},a,cl(.62f+pool*.5f)*(1-sn*.9f));C cool=mix(C{.82f,.80f,.89f},C{.84f,.90f,.97f},sn),deep=mix(C{.74f,.73f,.86f},C{.74f,.83f,.94f},sn);
  p=mul(p,mix(C{1,1,1},mix(C{.93f,.89f,.86f},C{.93f,.96f,1},sn),M[0][i]));p=mul(p,mix(C{1,1,1},cool,M[1][i]));p=mul(p,mix(C{1,1,1},deep,M[2][i]));p=mul(p,mix(C{1,1,1},deep,M[3][i]));
  F ed=E[i]*(1-sn*.5f)+R.m[i]*cl(1-mb[i])*.22f;p=p*(1-ed);F k=1+(gr-.5f)*.10f*(1+M[1][i]);p=p*k;F*q=o.p(x,y);q[0]=cl(p.r);q[1]=cl(p.g);q[2]=cl(p.b);q[3]=R.m[i];}}
static void inkOver(Img&o,const Ink&I,C c){for(int y=0;y<o.H;y++)for(int x=0;x<o.W;x++)o.over(x,y,c,I.a[y*o.W+x]);}

// ===== рельеф =====
struct Land{int N;F S;V h;Land(int n,F s):N(n),S(s),h(n*n,0){}F at(F x,F z)const{x=cl(x/S*(N-1),0,N-1.001f);z=cl(z/S*(N-1),0,N-1.001f);int i=x,j=z;F u=x-i,v=z-j;return mix(mix(h[j*N+i],h[j*N+i+1],u),mix(h[(j+1)*N+i],h[(j+1)*N+i+1],u),v);}};
static void erode(Land&T,int drops,uint32_t seed,F ks=.3f,F cap=4){Rng g(seed);int N=T.N;F cs=T.S/(N-1);auto&h=T.h;for(auto&v:h)v/=cs;for(int n=0;n<drops;n++){F x=g.r(1,N-2),z=g.r(1,N-2),dx=0,dz=0,sp=1,wt=1,sd=0;for(int l=0;l<48;l++){int i=x,j=z;F u=x-i,v=z-j;int q=j*N+i;F a=h[q],b=h[q+1],c=h[q+N],d=h[q+N+1];F gx=(b-a)*(1-v)+(d-c)*v,gz=(c-a)*(1-u)+(d-b)*u;F H=a*(1-u)*(1-v)+b*u*(1-v)+c*(1-u)*v+d*u*v;dx=dx*.08f-gx*.92f;dz=dz*.08f-gz*.92f;F m=hypotf(dx,dz);if(m<1e-5f)break;dx/=m;dz/=m;F X=x+dx,Z=z+dz;if(X<1||Z<1||X>=N-2||Z>=N-2)break;i=X;j=Z;F U=X-i,W=Z-j;int r=j*N+i;F nh=h[r]*(1-U)*(1-W)+h[r+1]*U*(1-W)+h[r+N]*(1-U)*W+h[r+N+1]*U*W,D=nh-H;F cp=max(-D*sp*wt*cap,.01f);if(sd>cp||D>0){F am=D>0?min(D,sd):(sd-cp)*.3f;sd-=am;h[q]+=am*(1-u)*(1-v);h[q+1]+=am*u*(1-v);h[q+N]+=am*(1-u)*v;h[q+N+1]+=am*u*v;}else{F am=min((cp-sd)*ks,-D);sd+=am;int I=x,J=z;for(int b1=-2;b1<=2;b1++)for(int a1=-2;a1<=2;a1++){int p=I+a1,o=J+b1;if(p<0||o<0||p>=N||o>=N)continue;static const F wt5[5]={.054f,.244f,.404f,.244f,.054f};h[o*N+p]-=am*wt5[a1+2]*wt5[b1+2];}}sp=sqrtf(max(0.f,sp*sp-D*4));wt*=.985f;x=X;z=Z;}}for(auto&v:h)v*=cs;}
