"""Render the transcribed route graph. Coordinates follow the supplied map."""
from pathlib import Path
from collections import defaultdict
from html import escape
import json
root=Path(__file__).resolve().parents[1]/'docs/maps'
data=json.loads((root/'kairos.json').read_text())
nodes={k:(name,x,y) for k,name,x,y in data['nodes']}
assert len(nodes)==24
svg=['''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1100 1370" font-family="DejaVu Sans,sans-serif" text-anchor="middle" fill="#30281f">
<rect width="1100" height="1370" fill="#f7ecd3"/>
<rect x="12" y="12" width="1076" height="1346" fill="none" stroke="#998160" stroke-width="2"/>
<text x="550" y="60" font-family="Georgia,serif" font-size="39">Кайрос · Путь на север</text>
<text x="550" y="93" font-size="17">СХЕМА ПЕРЕХОДОВ    ·    ВСЕ НАЗВАНИЯ РАБОЧИЕ</text>
<defs><marker id="arrow" markerWidth="6" markerHeight="6" refX="4" refY="3" orient="auto"><path d="M0 0 L5 3 L0 6Z" fill="#73482e"/></marker></defs>
<path d="M14 120H1086V262L640 223L14 271Z" fill="#dfb5a2"/>
<path d="M14 271L640 223L1086 262V355L480 395L14 356Z" fill="#d2ccba"/>
<path d="M14 356L480 395L1086 355V625H14Z" fill="#d9dfb7"/>
<path d="M14 625H1086V868H14Z" fill="#edd59d"/>
<path d="M14 868H1086V1260H14Z" fill="#dfe4c3"/>''']
def xy(k):
 _,x,y=nodes[k]
 return x*1.29, y*1.19+55
edges=[(a,b,0) for a,targets in data['forward'].items() for b in targets]+[(a,b,1) for a,b in data['lateral']]+[(a,b,2) for a,b in data['secret']]
for a,b,kind in edges:
 x,y=xy(a); u,v=xy(b)
 attr=['stroke="#73482e"','stroke="#635346" stroke-dasharray="9 7"','stroke="#bd730e" stroke-dasharray="3 7"'][kind]
 svg.append(f'<path d="M{x} {y} L{u} {v}" stroke-width="4" {attr}/>')
 if kind!=1:
  svg.append(f'<path d="M{x} {y} L{(x+u)/2} {(y+v)/2}" stroke="transparent" stroke-width="3" marker-end="url(#arrow)"/>')
for k,(name,_,_) in nodes.items():
 x,y=xy(k)
 color={'A':'#32603d','B':'#922f23','19':'#945609'}.get(k,'#403a30')
 display={'A':'А','B':'Б'}.get(k,k)
 shape='<path d="M0 -22 L22 0 L0 22 L-22 0Z"/>' if k in ['18','20'] else '<circle r="17"/>'
 dx,dy={'03':(-56,36),'04':(6,38),'19':(73,6),'B':(131,7),'05':(55,35),'01':(-37,36)}.get(k,(0,38))
 svg.append(f'<g transform="translate({x} {y})" fill="{color}">{shape}<text y="5" fill="white" font-size="14">{display}</text><text x="{dx}" y="{dy}" font-size="18" stroke="#f7ecd3" stroke-width="6" stroke-linejoin="round" paint-order="stroke">{escape(name)}</text></g>')
svg.append('<text x="550" y="1300" font-size="18">→ Вперёд　　 ┄ В обе стороны　　 ⋯ Тайный путь　　 ◇ Проход через горы</text><text x="550" y="1332" font-size="15">Путь от А к Б · Нумерация служит для сверки связей</text></svg>')
(root/'kairos.svg').write_text('\n'.join(svg))
for secret in (False,True):
 adj=defaultdict(list)
 for a,b,k in edges:
  if k==2 and not secret:continue
  adj[a].append(b)
  if k==1:adj[b].append(a)
 def walk(path):
  if path[-1]=='B':yield path
  else:
   for n in adj[path[-1]]:
    if n not in path:yield from walk(path+[n])
 routes=list(walk(['A']))
 print(secret,len(routes),min(map(len,routes)),max(map(len,routes)),set.intersection(*map(set,routes)))
 assert set.union(*map(set,routes))==set(nodes)-({'19'} if not secret else set())
