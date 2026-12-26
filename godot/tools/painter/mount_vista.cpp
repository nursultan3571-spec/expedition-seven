#include "paint.h"
struct Pk{F x,z,h;};
struct Pal{C lit,mid,foot,snowc;F snow,foothills;};
struct Spec{string n;F W,D,H;int seed;F pitch;vector<Pk>r;vector<vector<Pk>>spurs;Pal p;F pxw;F haze;C hc;F slope;int N=300;F rg=.30f;F er=.55f;};
// W,D — размер основания в пикселях картины, H — высота
static void build(const Spec&s,Land&T){int N=T.N;auto seg=[&](F x,F z,const vector<Pk>&r,F sl){F b=-1e9;for(size_t i=0;i+1<r.size();i++){F ax=r[i].x,az=r[i].z,bx=r[i+1].x-ax,bz=r[i+1].z-az;F t=cl(((x-ax)*bx+(z-az)*bz)/(bx*bx+bz*bz));F d=hypotf(x-ax-bx*t,z-az-bz*t);F h=mix(r[i].h,r[i+1].h,t*t*(3-2*t))*s.H;F rr=h/sl*1.75f+1;F p=cl(1-d/rr);F v=h*powf(p,1.55f)-(d>rr?(d-rr)*.4f:0);b=max(b,v);}return b;};
 for(int j=0;j<N;j++)for(int i=0;i<N;i++){F x=i*T.S/(N-1),z=j*T.S/(N-1);F u=x/s.W,q=s.W*.055f;F wx=x+(fb(x/q*.35f,z/q*.35f,4,s.seed)-.5f)*q*2.6f,wz=z+(fb(x/q*.35f+9,z/q*.35f,4,s.seed+5)-.5f)*q*2.6f;F h=seg(wx,wz,s.r,s.slope);for(auto&p:s.spurs)h=max(h,seg(wx,wz,p,s.slope*1.12f));F rr=rdg(x/s.W*4.2f+wx/s.W*.8f,z/s.W*3.4f+wz/s.W*.8f,4,s.seed+20);h+=(rr-.42f)*s.H*s.rg*cl(h/(s.H*.35f)+.15f);h+=(fb(x/s.W*26,z/s.W*26,3,s.seed+31)-.5f)*s.H*.02f;F e=min(min(x,s.W-x)/(s.W*.10f),min(z/(s.D*.12f),(s.D-z)/(s.D*.10f)));if(s.er<.1f){F q=hypotf((x-s.W*.5f)/(s.W*.47f),(z-s.D*.5f)/(s.D*.47f));h=min(h,1e9f);h=(h*.45f+s.H*.75f)*powf(cl(1-q*q),1.1f)-(q>1?(q-1)*s.H:0)-s.H*.03f;}else h-=(1-sm(0,1,e))*s.H*.55f;T.h[j*N+i]=max(h,-s.H*.1f);(void)u;}
 erode(T,N*N*s.er,s.seed+3);}
static void render(const Spec&s,const Land&T,Ref&R,F y0){int W=R.W,H=R.H,N=T.N;F sp=sinf(s.pitch),cp=cosf(s.pitch);C sunD;F k=1/sqrtf(.62f*.62f+.62f*.62f+.42f*.42f);sunD={-.62f*k,.62f*k,.30f*k};
 // тень и затенение впадин
 V sh(N*N),ao(N*N);F cs=T.S/(N-1);for(int j=0;j<N;j++)for(int i=0;i<N;i++){F x=i*cs,z=j*cs,h=T.h[j*N+i]+1;F v=1;for(F t=cs*2;t<s.H*1.6f;t*=1.13f){F q=T.at(x+sunD.r*t,z+sunD.b*t)-(h+sunD.g*t);if(x+sunD.r*t<0)break;v=min(v,1-cl(q/(t*.10f+1)));}sh[j*N+i]=v;F o=0;for(int a=0;a<8;a++){F c=cosf(a*.785f),n=sinf(a*.785f),m=0;for(F t=cs*2;t<s.H*.35f;t*=1.7f)m=max(m,(T.at(x+c*t,z+n*t)-h)/t);o+=m/sqrtf(1+m*m);}ao[j*N+i]=1-o/8;}
 auto smp=[&](const V&a,F x,F z){x=cl(x/cs,0,N-1.001f);z=cl(z/cs,0,N-1.001f);int i=x,j=z;F u=x-i,v=z-j;return mix(mix(a[j*N+i],a[j*N+i+1],u),mix(a[(j+1)*N+i],a[(j+1)*N+i+1],u),v);};
 for(int X=0;X<W;X++){F x=(X+.5f)/W*s.W;F ym=1e9,pz=0;bool first=true;F stp=cs*.6f;for(F z=s.D;z>=0;z-=stp){F h=T.at(x,z);F ys=y0-(s.D-z)*sp-max(h,-20.f)*cp;if(first){ym=ys;first=false;pz=z;continue;}if(ys<ym){for(int Y=ceilf(ys-.5f);Y+.5f<ym;Y++){if(Y<0||Y>=H)continue;F t=cl((ym-(Y+.5f))/(ym-ys+1e-6f));F zz=mix(pz,z,ys<ym-6?1.f:t),hh=T.at(x,zz);int q=Y*W+X;F e=cs*1.0f;F gx=(T.at(x+e,zz)-T.at(x-e,zz))/(2*e),gz=(T.at(x,zz+e)-T.at(x,zz-e))/(2*e);F sl=hypotf(gx,gz);F ed=s.H*.035f+(fb(x*.02f,zz*.03f,3,s.seed+8)-.5f)*s.H*.10f;F a=sm(ed-3,ed+s.H*.05f,hh+(fb(x*.05f,Y*.05f,3,s.seed+9)-.5f)*s.H*.10f);if(a<=0)continue;F nl=1/sqrtf(1+sl*sl);F nd=(-gx*sunD.r+sunD.g-gz*sunD.b)*nl;F A=smp(ao,x,zz),S=smp(sh,x,zz);F L=cl((.10f+.30f*A)*(.7f+.3f*nl)+.78f*max(nd,0.f)*S);L=cl((L-.12f)*1.18f);
     F hr=hh/s.H;F n1=fb(x*.006f,zz*.006f+hh*.004f,4,s.seed+60),n2=vn(hh*.045f+n1*5,x*.002f,s.seed+61);C c=mix(s.p.lit,s.p.mid,cl(n1*1.5f-.25f+(n2-.5f)*.5f));F ft=sm(s.p.foothills+.12f,s.p.foothills-.08f,hr+(n1-.5f)*.25f+(sl-1.f)*.10f);c=mix(c,s.p.foot,ft);
     F sn=sm(-.03f,.03f,hr-s.p.snow-(n1-.5f)*.22f-(sl-1.25f)*.16f);R.snow[q]=sn;R.c[q]=c;R.L[q]=L;R.m[q]=a;R.z[q]=(s.D-zz)*1.f;R.h[q]=hh;F dx=-gx,dy=(-gz*sp+(sl*sl)*cp);F l=hypotf(dx,dy);if(sl<.12f||l<1e-4f){dx=1;dy=0;l=1;}R.dx[q]=dx/l;R.dy[q]=dy/l;}
    ym=ys;}pz=z;}}}
// цвет для живописи: свет тёплый, тень холодная
static void light(const Spec&s,Ref&R){for(size_t i=0;i<R.c.size();i++){if(R.m[i]<=0)continue;C a=mix(R.c[i],s.p.snowc,R.snow[i]);F L=R.L[i];C sh=mix(C{.36f,.38f,.55f},C{.45f,.55f,.74f},R.snow[i]);C lo=mix(mul(a,sh)*1.25f,sh*.9f,.38f);C md=mul(a,C{.80f,.78f,.80f});C hi=mix(mul(a,C{1.12f,1.04f,.90f}),C{1,.93f,.78f},.16f);C c=L<.42f?mix(lo,md,sm(.06f,.42f,L)):mix(md,hi,sm(.42f,.86f,L));c=mix(c,s.hc,s.haze);R.c[i]={cl(c.r),cl(c.g),cl(c.b)};}}
static void bake(const Spec&s,const string&out){Land T(s.N,max(s.W,s.D));build(s,T);int W=s.pxw;F k=s.pxw/s.W;(void)k;F sp=sinf(s.pitch),cp=cosf(s.pitch);int H=ceilf(s.D*sp+s.H*1.25f*cp)+10;Ref R(W,H);F y0=H-4;render(s,T,R,y0);
 // обрезка сверху
 int top=H;for(int y=0;y<H&&top==H;y++)for(int x=0;x<W;x++)if(R.m[y*W+x]>.5){top=y;break;}top=max(0,top-14);
 Ref Q(W,H-top);auto cp_=[&](auto&a,auto&b){copy(a.begin()+top*W,a.end(),b.begin());};cp_(R.c,Q.c);cp_(R.L,Q.L);cp_(R.m,Q.m);cp_(R.dx,Q.dx);cp_(R.dy,Q.dy);cp_(R.z,Q.z);cp_(R.snow,Q.snow);cp_(R.h,Q.h);
 Q.hmin=s.H*.13f;Ink I(Q.W,Q.H),K(Q.W,Q.H);F q=sqrtf(s.pxw/700.f);contour(I,Q,14*q,3.0f*q,s.seed);K.a=I.a;hatch(I,Q,7,30*q,1.5f,.46f,.85f,s.seed+1);hatch(K,Q,11,30*q,1.4f,.40f,.8f,s.seed+2);
 Img w(Q.W,Q.H);wash(w,Q,s.seed);if(s.haze>0)for(size_t i=0;i<w.d.size();i+=4){w.d[i]=mix(w.d[i],s.hc.r,s.haze);w.d[i+1]=mix(w.d[i+1],s.hc.g,s.haze);w.d[i+2]=mix(w.d[i+2],s.hc.b,s.haze);}
 C ic=mix(hex(0x2c1e18),s.hc,s.haze*.8f);inkOver(w,I,ic);w.save(out+s.n+"_w.pam");

#ifndef INK_ONLY
 light(s,Q);Img g(Q.W,Q.H);gouache(g,Q,{26*q,13*q,7*q,3.6f*q},3.0f,s.seed);for(size_t i=0;i<Q.m.size();i++)g.d[i*4+3]*=sm(.15f,.75f,Q.m[i]);g.save(out+s.n+"_g.pam");
#endif

 Img d(Q.W,Q.H);for(size_t i=0;i<K.a.size();i++){d.d[i*4]=K.a[i];d.d[i*4+1]=Q.m[i];d.d[i*4+2]=0;d.d[i*4+3]=1;}d.save(out+s.n+"_s.pam");printf("%s %d %d\n",s.n.c_str(),Q.W,Q.H);}
#include "specs_vista.h"
int main(int c,char**v){auto S=specs();for(auto&s:S)if(c<2||s.n==v[1])bake(s,"out/");}
