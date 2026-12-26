// Земля для раскрытия пейзажа.
//   ./field near  — кусок карты вокруг смотровой точки, в 4 раза подробнее
//   ./field vale  — дно долины, которое видно с уступа (лежит плашмя и уходит к горам)
#include "paint.h"
#include <functional>
typedef vector<pair<F,F>> Ln;
static Ln curve(const Ln&p){Ln o;for(size_t i=0;i+1<p.size();i++){auto a=p[i?i-1:0],b=p[i],c=p[i+1],d=p[min(i+2,p.size()-1)];for(int k=0;k<16;k++){F t=k/16.f,t2=t*t,t3=t2*t;auto f=[&](F A,F B,F C_,F D){return .5f*(2*B+(C_-A)*t+(2*A-5*B+4*C_-D)*t2+(3*B-A-3*C_+D)*t3);};o.push_back({f(a.first,b.first,c.first,d.first),f(a.second,b.second,c.second,d.second)});}}o.push_back(p.back());return o;}
#include "roads.h"
static const Ln VROAD={{1010,2080},{1120,1960},{1290,1880},{1330,1760},{1180,1660},{980,1610},{900,1520},{930,1420},{960,1330}};
static const Ln VROAD2={{960,1330},{1120,1240},{1400,1190},{1700,1100},{1960,920}};
static const Ln VRIVER={{2100,1080},{1840,1160},{1640,1290},{1660,1440},{1520,1540},{1180,1510},{1020,1480},{760,1530},{560,1650},{420,1820},{120,1900},{-60,2000}};
int W,H;F K,X0,Y0;
struct Dist{V d,dx,dy;Dist(const Ln&l,F mx):d(W*H,1e4f),dx(W*H,0),dy(W*H,0){for(size_t i=0;i+1<l.size();i++){F ax=(l[i].first-X0)*K,ay=(l[i].second-Y0)*K,bx=(l[i+1].first-X0)*K-ax,by=(l[i+1].second-Y0)*K-ay,L=bx*bx+by*by+1e-6f,s=sqrtf(L),m=mx*K;for(int y=max(0,(int)(min(ay,ay+by)-m));y<=min(H-1,(int)(max(ay,ay+by)+m));y++)for(int x=max(0,(int)(min(ax,ax+bx)-m));x<=min(W-1,(int)(max(ax,ax+bx)+m));x++){F t=cl(((x-ax)*bx+(y-ay)*by)/L),q=hypotf(x-ax-bx*t,y-ay-by*t)/K;int k=y*W+x;if(q<d[k]){d[k]=q;dx[k]=bx/s;dy[k]=by/s;}}}}};
int main(int c,char**v){string n=c>1?v[1]:"near";bool near=n=="near";
 if(near){W=2480;H=1760;K=4;X0=905;Y0=1120;}else{W=2048;H=2048;K=1;X0=0;Y0=0;}
 Ln A=curve(near?ROAD:VROAD),B=curve(near?ROAD2:VROAD2),Rv=curve(near?RIVER:VRIVER);Dist da(A,90),db(B,60),dr(Rv,160);
 auto forest=[&](F x,F y){F f=0;auto e=[&](F cx,F cy,F a,F b,F s){F q=hypotf((x-cx)/a,(y-cy)/b);f=max(f,s*(1-sm(.6f,1.1f,q+(fb(x*.006f,y*.006f,3,70)-.5f)*.7f)));};if(near)e(1500,1130,420,170,.9f),e(720,1230,430,200,.9f);else e(300,1300,420,260,1),e(1750,1500,420,190,1),e(420,2000,360,110,.9f),e(1700,1900,420,150,.9f),e(1350,960,560,150,.9f),e(500,960,460,130,.9f);return f;};
 V hh(W*H);auto hill=[&](F X,F Y,F D){F n=fb(X*.0024f,Y*.0038f,near?6:3,5);F riv=sm(150,30,D);return (n-.5f)*150*(1-riv*.7f)-riv*16-sm(46,34,D+(vn(X*.03f,Y*.03f,8)-.5f)*8)*14+(near?(fb(X*.09f,Y*.13f,3,6)-.5f)*7:0);};
 for(int y=0;y<H;y++)for(int x=0;x<W;x++)hh[y*W+x]=hill(X0+x/K,Y0+y/K,dr.d[y*W+x]);
 Ref R(W,H);R.hmin=1e9;V road(W*H,0),wat(W*H,0);
 for(int y=0;y<H;y++)for(int x=0;x<W;x++){int i=y*W+x;F X=X0+x/K,Y=Y0+y/K;F gx=(hh[y*W+min(x+2,W-1)]-hh[y*W+max(x-2,0)])*K/4,gy=(hh[min(y+2,H-1)*W+x]-hh[max(y-2,0)*W+x])*K/4;F nl=1/sqrtf(1+gx*gx*2+gy*gy*2);F L=cl(.79f+(gx*.62f+gy*.35f)*.62f*nl);
  F n1=fb(X*.0032f,Y*.0045f,4,11),n2=fb(X*.012f,Y*.017f,near?5:3,12),nor=near?sm(1750,1250,Y+(n1-.5f)*500):.35f+.5f*sm(1500,900,Y);
  C c=mix(hex(0xb8b56a),hex(0xd2be7e),cl(n1*2.2f-.65f));c=mix(c,hex(0x93a45a),cl((n2-.45f)*2.2f)*.42f);C cn=mix(hex(0xa9ab84),hex(0xc3b894),cl(n1*2.2f-.6f));c=mix(c,cn,nor*(near?.85f:.45f));if(near)c=mix(c,hex(0x9aa468),sm(.50f,.68f,fb(X*.05f,Y*.07f,4,44))*.45f);
  F f=forest(X,Y);c=mix(c,mix(hex(0x71834c),hex(0x6f7f64),nor),f*.75f);
  if(!near){F fl=sm(.60f,.63f,vn(X*.011f,Y*.017f,91))*(1-f)*sm(60,80,dr.d[i]);c=mix(c,vn(floorf(X*.011f),floorf(Y*.017f),5)<.5f?hex(0xd9c273):hex(0xb9ba62),fl*.55f);}
  F rk=0;if(near){auto e=[&](F cx,F cy,F a,F b){F q=hypotf((X-cx)/a,(Y-cy)/b);rk=max(rk,1-sm(.55f,1.05f,q+(n2-.5f)*.7f));};e(640,1680,540,230);e(1830,1620,560,240);e(1950,900,680,260);c=mix(c,mix(hex(0xc4ab7c),hex(0xb0a894),nor),rk*.75f);}
  F jr=(vn(X*.05f,Y*.05f,21)-.5f)*7+(near?(vn(X*.4f,Y*.4f,23)-.5f)*2.2f:0);F rd=da.d[i]+jr;F w1=near?sm(15,12,rd):sm(11,8,rd);F r2=db.d[i]+(vn(X*.05f,Y*.05f,22)-.5f)*6;w1=max(w1,sm(10,8,r2)*.8f);
  F rs=near?1.f:.8f,dd=dr.d[i]/rs+(fb(X*.018f,Y*.018f,3,8)-.5f)*26;F wt=sm(32,29,dd);F bank=sm(48,36,dd)*(1-wt);w1*=(1-sm(40,34,dd));
  c=mix(c,hex(0xe3cb95),w1*.95f);c=mix(c,hex(0x9c8258),bank*.75f);if(bank>.3)L=min(L,.45f+.3f*sm(38,48,dd));C wc=mix(hex(0x4f8f98),hex(0x2f6a80),sm(26,4,dd));c=mix(c,wc,wt);
  if(near&&w1>.2f){F pb=vn(X*.55f,Y*.7f,71);c=mix(c,hex(0xc3a873),w1*sm(.55f,.75f,fb(X*.12f,Y*.12f,3,73))*.6f);L-=w1*sm(.80f,.88f,pb)*.35f;}
  if(w1>.4f)L=mix(L,.80f,.7f);L=mix(L,.72f+.1f*(n2-.5f),wt);F rut=w1*(sm(2.6f,1.2f,fabsf(rd-5.5f)))*.4f;c=c*(1-rut*.35f);
  R.c[i]=c;R.L[i]=L;R.m[i]=1;road[i]=w1;wat[i]=wt;R.z[i]=0;F dx=1,dy=(n1-.5f)*.5f;R.dx[i]=dx;R.dy[i]=dy;}
 Ink Kk(W,H),I(W,H);F pw=near?1.7f:1;
 auto iso=[&](Ink&I,const V&a,F t,F w,int sd,F gap){for(int y=1;y<H-1;y++)for(int x=1;x<W-1;x++){int i=y*W+x;bool s=a[i]>t;if(s!=(a[i+1]>t)||s!=(a[i+W]>t)){F X=X0+x/K,Y=Y0+y/K;F n=vn(X*.03f,Y*.03f,sd);if(n<gap)continue;I.dot(x,y,w*pw*(.35f+.6f*vn(X*.05f,Y*.05f,sd+2)),.75f);}}};
 V rb(W*H),rw(W*H);for(int y=0;y<H;y++)for(int x=0;x<W;x++){int i=y*W+x;F X=X0+x/K,Y=Y0+y/K;rw[i]=-(dr.d[i]/(near?1:.8f)+(fb(X*.018f,Y*.018f,3,8)-.5f)*26);F r1=da.d[i]+(vn(X*.05f,Y*.05f,21)-.5f)*7+(near?(vn(X*.4f,Y*.4f,23)-.5f)*2.2f:4),r2=db.d[i]+(vn(X*.05f,Y*.05f,22)-.5f)*6+4;rb[i]=rw[i]>-38?-99:-min(r1,r2);}
 iso(Kk,rb,-14,1.0f,31,.22f);iso(Kk,rw,-31,1.5f,32,.05f);iso(Kk,rw,-40,.7f,33,.42f);I.a=Kk.a;Rng g(5);
 // травинки пучками, штрихи склонов, камешки
 int T=near?5200:3600;for(int k=0;k<T;k++){F x=g.f()*W,y=g.f()*H;int i=(int)y*W+(int)x;if(wat[i]>.05||road[i]>.05||dr.d[i]<52)continue;F X=X0+x/K,Y=Y0+y/K;F n=fb(X*(near?.03f:.007f),Y*(near?.03f:.007f),3,44);if(n<(near?.44f:.46f))continue;F s=near?g.r(9,24):g.r(4,8);int m=near?2:1;for(int q=-m;q<=m;q++){F sp=near?s*.22f:2.4f;Ln p={{x+q*sp,y},{x+q*sp*1.5f,y-s*.6f},{x+q*sp*2.2f+1,y-s*(q?.8f:1.1f)}};I.line(p,near?2.f:1.f,near?.5f:.6f,g.s+q);if(k%3==0)Kk.line(p,near?1.8f:1.f,.5f,g.s+q);}}
 if(near)for(int k=0;k<420;k++){F x=g.f()*W,y=g.f()*H;int i=(int)y*W+(int)x;F r=g.r(3,9);if(road[i]>.6f&&k%3)continue;Ln p;for(int q=0;q<=9;q++){F a=q/9.f*6.283f;F rr=r*(1+.3f*(vn(q*1.3f,k,9)-.5f));p.push_back({x+cosf(a)*rr*1.25f,y+sinf(a)*rr*.75f});}I.line(p,1.8f,.7f,g.s);for(int Y=y-r;Y<=y+r;Y++)for(int X=x-r*1.4f;X<=x+r*1.4f;X++)if(X>=0&&Y>=0&&X<W&&Y<H&&hypotf((X-x)/1.25f,(Y-y)/.75f)<r){int j=Y*W+X;R.c[j]=mix(hex(0xb7ab98),hex(0xd4c8ae),hf(k,1,3));R.L[j]=.72f-(X-x)/r*.22f+(y-Y)/r*.12f;}}
 for(int k=0;k<(near?1500:700);k++){F x=g.f()*W,y=g.f()*H;int i=(int)y*W+(int)x;if(R.L[i]>.68f||R.L[i]<.1f||wat[i]>.05||road[i]>.05||dr.d[i]<60)continue;F z=near?2.2f:1;for(int q=0;q<4;q++){F X=x+q*7*z,Y=y+q*1.5f*z;Ln p={{X,Y},{X+3*z,Y+4*z},{X+5*z,Y+(9+g.f()*5)*z}};I.line(p,near?1.8f:1.f,.45f,g.s+q);}}
 Img w(W,H);{Ref Q=R;for(auto&c:Q.c)c=mix(c,C{1,.97f,.88f},.10f);for(size_t i=0;i<Q.L.size();i++)if(wat[i]<.3&&dr.d[i]>52)Q.L[i]=min(1.f,Q.L[i]+.07f);wash(w,Q,7,.5f);}inkOver(w,I,hex(0x3a281c));w.save("out/"+n+"_w.pam");
 Img d(W,H);for(int i=0;i<W*H;i++){d.d[i*4]=Kk.a[i];d.d[i*4+1]=1;d.d[i*4+3]=1;}d.save("out/"+n+"_s.pam");
 if(!near){FILE*f=fopen("out/vale_trees.json","w");fprintf(f,"[");Rng q(77);bool first=true;V oc((W/6+1)*(H/6+1),0);for(int k=0;k<90000;k++){F x=q.r(10,W-10),y=q.r(820,H-10);int i=(int)y*W+(int)x;F fr=forest(x,y);if(q.f()>(fr>.3f?fr*fr*.5f:.007f)||wat[i]>.02||da.d[i]<22||db.d[i]<20||dr.d[i]<40)continue;if(hypotf((x-960)/260.f,(y-1270)/90.f)<1)continue;F md=fr>.3?15:34;bool ok=true;int cx=x/6,cy=y/6,rr=ceilf(md/6);for(int b=-rr;b<=rr&&ok;b++)for(int a=-rr;a<=rr;a++){int X=cx+a,Y=cy+b;if(X>=0&&Y>=0&&X<=W/6&&Y<=H/6&&oc[Y*(W/6+1)+X]>0&&hypotf(a*1.f,b*1.f)*6<md){ok=false;break;}}if(!ok)continue;oc[cy*(W/6+1)+cx]=1;int t=q.f()<.72f?(int)(q.f()*4):4+(int)(q.f()*4);fprintf(f,"%s[%d,%d,%d,%.2f]",first?"":",",(int)x,(int)y,t,q.r(.8f,1.25f));first=false;}fprintf(f,"]");fclose(f);}
 printf("%s %d %d\n",n.c_str(),W,H);}
