#include "paint.h"
#include <functional>
typedef vector<pair<F,F>> Ln;
static Ln curve(const Ln&p){Ln o;for(size_t i=0;i+1<p.size();i++){auto a=p[i?i-1:0],b=p[i],c=p[i+1],d=p[min(i+2,p.size()-1)];for(int k=0;k<16;k++){F t=k/16.f,t2=t*t,t3=t2*t;auto f=[&](F A,F B,F C_,F D){return .5f*(2*B+(C_-A)*t+(2*A-5*B+4*C_-D)*t2+(3*B-A-3*C_+D)*t3);};o.push_back({f(a.first,b.first,c.first,d.first),f(a.second,b.second,c.second,d.second)});}}o.push_back(p.back());return o;}
#include "roads.h"
const int W=2400,H=3700;
struct Dist{V d,dx,dy;Dist(const Ln&l,F mx):d(W*H,1e4f),dx(W*H,0),dy(W*H,0){for(size_t i=0;i+1<l.size();i++){F ax=l[i].first,ay=l[i].second,bx=l[i+1].first-ax,by=l[i+1].second-ay,L=bx*bx+by*by+1e-6f,s=sqrtf(L);for(int y=max(0,(int)(min(ay,ay+by)-mx));y<=min(H-1,(int)(max(ay,ay+by)+mx));y++)for(int x=max(0,(int)(min(ax,ax+bx)-mx));x<=min(W-1,(int)(max(ax,ax+bx)+mx));x++){F t=cl(((x-ax)*bx+(y-ay)*by)/L),q=hypotf(x-ax-bx*t,y-ay-by*t);int k=y*W+x;if(q<d[k]){d[k]=q;dx[k]=bx/s;dy[k]=by/s;}}}}};
static F forest(F x,F y){F f=0;auto e=[&](F cx,F cy,F a,F b,F s){F q=hypotf((x-cx)/a,(y-cy)/b);f=max(f,s*(1-sm(.6f,1.1f,q+(fb(x*.006f,y*.006f,3,70)-.5f)*.7f)));};e(700,2790,560,230,1);e(1700,2640,420,260,1);e(1500,1130,420,170,.9f);e(720,1230,430,200,.9f);e(500,3350,320,170,.7f);e(2050,3200,260,240,.7f);return f;}
int main(){Ln A=curve(ROAD),B=curve(ROAD2),Rv=curve(RIVER);Dist da(A,90),db(B,60),dr(Rv,160);
 V hh(W*H);for(int y=0;y<H;y++)for(int x=0;x<W;x++){F n=fb(x*.0024f,y*.0038f,2,5);F riv=sm(150,30,dr.d[y*W+x]);hh[y*W+x]=(n-.5f)*150*(1-riv*.7f)-riv*16-sm(46,34,dr.d[y*W+x]+(vn(x*.03f,y*.03f,8)-.5f)*8)*14;}
 Ref R(W,H);R.hmin=1e9;V road(W*H,0),wat(W*H,0),edge(W*H);
 for(int y=0;y<H;y++)for(int x=0;x<W;x++){int i=y*W+x;F gx=hh[y*W+min(x+2,W-1)]-hh[y*W+max(x-2,0)],gy=hh[min(y+2,H-1)*W+x]-hh[max(y-2,0)*W+x];gx/=4;gy/=4;F nl=1/sqrtf(1+gx*gx*2+gy*gy*2);F L=cl(.79f+(gx*.62f+gy*.35f)*.62f*nl);
  F n1=fb(x*.0032f,y*.0045f,4,11),n2=fb(x*.012f,y*.017f,3,12),nor=sm(1750,1250,y+(n1-.5f)*500);
  C c=mix(hex(0xb8b56a),hex(0xd2be7e),cl(n1*2.2f-.65f));c=mix(c,hex(0x93a45a),cl((n2-.45f)*2.2f)*.42f);C cn=mix(hex(0xa9ab84),hex(0xc3b894),cl(n1*2.2f-.6f));c=mix(c,cn,nor*.85f);
  F f=forest(x,y);c=mix(c,mix(hex(0x71834c),hex(0x6f7f64),nor),f*.75f);
  // каменистое подножие у перевала
  F rk=0;auto e=[&](F cx,F cy,F a,F b){F q=hypotf((x-cx)/a,(y-cy)/b);rk=max(rk,1-sm(.55f,1.05f,q+(n2-.5f)*.7f));};e(560,2060,640,300);e(1870,2000,600,300);e(640,1680,540,230);e(1830,1620,560,240);e(1240,1850,260,420);e(1950,900,680,260);c=mix(c,mix(hex(0xc4ab7c),hex(0xb0a894),nor),rk*.75f);
  // болотистая низина
  F sw=1-sm(.5f,1.f,hypotf((x-1560)/300.f,(y-2960)/130.f)+(n2-.5f)*.8f);c=mix(c,hex(0x7f9670),sw*.7f);F pud=sw*sm(.56f,.62f,vn(x*.022f,y*.045f,33));
  F rd=da.d[i]+(vn(x*.05f,y*.05f,21)-.5f)*7;F w1=sm(15,12,rd);F r2=db.d[i]+(vn(x*.05f,y*.05f,22)-.5f)*6;w1=max(w1,sm(10,8,r2)*.8f);
  F dd=dr.d[i]+(fb(x*.018f,y*.018f,3,8)-.5f)*26;F wt=max(sm(32,29,dd),pud*.85f);F bank=sm(48,36,dd)*(1-wt);w1*=(1-sm(40,34,dd));
  c=mix(c,hex(0xe3cb95),w1*.95f);c=mix(c,hex(0x9c8258),bank*.75f);if(bank>.3)L=min(L,.45f+.3f*sm(38,48,dd));C wc=mix(hex(0x4f8f98),hex(0x2f6a80),sm(26,4,dd));c=mix(c,wc,wt);
  if(w1>.4f)L=mix(L,.80f,.7f);L=mix(L,.72f+.1f*(n2-.5f),wt);F rut=w1*(sm(2.6f,1.2f,fabsf(rd-5.5f)))*.4f;c=c*(1-rut*.35f);
  R.c[i]=c;R.L[i]=L;F ed=min(min(x,W-x),min(y,H-y))+(fb(x*.012f,y*.012f,4,91)-.5f)*150-40;edge[i]=sm(0,8,ed);R.m[i]=edge[i];road[i]=w1;wat[i]=wt;R.z[i]=0;
  F dx=1,dy=(n1-.5f)*.5f;if(wt>.3){dx=dr.dx[i];dy=dr.dy[i];if(pud>.3){dx=1;dy=0;}}else if(w1>.4){bool a=da.d[i]<db.d[i];dx=a?da.dx[i]:db.dx[i];dy=a?da.dy[i]:db.dy[i];}else{F s=cl(hypotf(gx,gy)*2.2f);dx=mix(dx,-gy,s*.6f);dy=mix(dy,gx,s*.6f);if(dx<0){dx=-dx;dy=-dy;}}F l=hypotf(dx,dy)+1e-5f;R.dx[i]=dx/l;R.dy[i]=dy/l;}
 // перо: дорога, берега, рябь, травинки, дуги холмов
 Ink K(W,H),I(W,H);
 auto iso=[&](Ink&I,const V&a,F t,F w,int sd,F gap){for(int y=1;y<H-1;y++)for(int x=1;x<W-1;x++){int i=y*W+x;if(edge[i]<.5)continue;bool s=a[i]>t;if(s!=(a[i+1]>t)||s!=(a[i+W]>t)){F n=vn(x*.03f,y*.03f,sd);if(n<gap)continue;I.dot(x,y,w*(.35f+.6f*vn(x*.05f,y*.05f,sd+2)),.75f);}}};
 V rb(W*H),rw(W*H);for(int y=0;y<H;y++)for(int x=0;x<W;x++){int i=y*W+x;rw[i]=-(dr.d[i]+(fb(x*.018f,y*.018f,3,8)-.5f)*26);F r1=da.d[i]+(vn(x*.05f,y*.05f,21)-.5f)*7,r2=db.d[i]+(vn(x*.05f,y*.05f,22)-.5f)*6+4;rb[i]=rw[i]>-38?-99:-min(r1,r2);}
 iso(K,rb,-14,1.0f,31,.22f);iso(K,rw,-31,1.5f,32,.05f);iso(K,rw,-40,.7f,33,.42f);
 Rng g(5);for(size_t i=0;i+1<Rv.size();i++)for(int k=0;k<3;k++){F t=g.f(),o=(g.f()-.5f)*38;F ax=mix(Rv[i].first,Rv[i+1].first,t),ay=mix(Rv[i].second,Rv[i+1].second,t);F dx=Rv[i+1].first-Rv[i].first,dy=Rv[i+1].second-Rv[i].second,l=hypotf(dx,dy)+1e-5f;dx/=l;dy/=l;Ln p;F n=g.r(8,20);for(int q=0;q<6;q++)p.push_back({ax-dy*o+dx*(q/5.f-.5f)*n*2,ay+dx*o+dy*(q/5.f-.5f)*n*2+sinf(q*1.3f)*.8f});K.line(p,1.1f,.6f,g.s);}
 I.a=K.a;
 for(int k=0;k<5200;k++){F x=g.f()*W,y=g.f()*H;int i=(int)y*W+(int)x;if(edge[i]<.9||wat[i]>.05||road[i]>.05||dr.d[i]<52)continue;F n=fb(x*.007f,y*.007f,3,44);if(n<.46f)continue;F s=g.r(4,8);bool both=k%3==0;for(int q=-1;q<=1;q++){Ln p={{x+q*2.4f,y},{x+q*3.4f,y-s*.6f},{x+q*4.6f+1,y-s*(q?.8f:1.1f)}};I.line(p,1.0f,.6f,g.s+q);if(both)K.line(p,1.0f,.5f,g.s+q);}}
 for(int k=0;k<900;k++){F x=g.f()*W,y=g.f()*H;int i=(int)y*W+(int)x;if(edge[i]<.9||R.L[i]>.68f||R.L[i]<.1f||wat[i]>.05||road[i]>.05||dr.d[i]<60)continue;for(int q=0;q<4;q++){F X=x+q*7,Y=y+q*1.5f;Ln p={{X,Y},{X+3,Y+4},{X+5,Y+9+g.f()*5}};I.line(p,1.0f,.5f,g.s+q);}}
 Img w(W,H);{Ref Q=R;for(auto&c:Q.c)c=mix(c,C{1,.97f,.88f},.10f);for(size_t i=0;i<Q.L.size();i++)if(wat[i]<.3&&dr.d[i]>52)Q.L[i]=min(1.f,Q.L[i]+.07f);wash(w,Q,7,.5f);}inkOver(w,I,hex(0x3a281c));w.save("out/gr_w.pam");
 for(int i=0;i<W*H;i++){C a=R.c[i];F L=R.L[i];C lo=mul(a,C{.66f,.74f,.84f}),hi=mul(a,C{1.08f,1.02f,.92f});a=mix(lo,hi,sm(.34f,.88f,L));R.c[i]={cl(a.r),cl(a.g),cl(a.b)};}
 Img o(W,H);gouache(o,R,{44,22,11,6},3.2f,9,.045f);for(int i=0;i<W*H;i++)o.d[i*4+3]*=sm(.1f,.8f,R.m[i]);o.save("out/gr_g.pam");
 Img d(W,H);for(int i=0;i<W*H;i++){d.d[i*4]=K.a[i];d.d[i*4+1]=1;d.d[i*4+3]=1;}d.save("out/gr_s.pam");
 // расстановка леса
 FILE*f=fopen("trees.json","w");fprintf(f,"[");Rng q(77);bool first=true;V oc((W/8+1)*(H/8+1),0);for(int k=0;k<60000;k++){F x=q.r(50,W-50),y=q.r(70,H-50);int i=(int)y*W+(int)x;F fr=forest(x,y);F pr=fr>.3f?fr*fr*.55f:.006f;if(q.f()>pr||edge[i]<.9||wat[i]>.02||da.d[i]<34||db.d[i]<26||dr.d[i]<54)continue;F md=fr>.3?17:40;bool ok=true;int cx=x/8,cy=y/8,rr=ceilf(md/8);for(int b=-rr;b<=rr&&ok;b++)for(int a=-rr;a<=rr;a++){int X=cx+a,Y=cy+b;if(X>=0&&Y>=0&&X<=W/8&&Y<=H/8&&oc[Y*(W/8+1)+X]>0&&hypotf(a*1.f,b*1.7f)*8<md){ok=false;break;}}if(!ok)continue;oc[cy*(W/8+1)+cx]=1;F nor=sm(2350,1700,y);F con=.35f+.65f*nor;con+=(vn(x*.008f,y*.008f,55)-.5f)*1.1f;int t=q.f()<con?(int)(q.f()*4):4+(int)(q.f()*4);fprintf(f,"%s[%d,%d,%d,%.2f]",first?"":",",(int)x,(int)y,t,q.r(.8f,1.2f));first=false;}fprintf(f,"]");fclose(f);}
