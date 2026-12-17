#!/usr/bin/env python3
"""Arma datos/mapa.txt (96x72). Uso: python3 herramientas/generar_mapa.py
Sobrescribe el mapa: si ya lo editaste a mano, no lo corras."""
import os, random
from collections import deque
R=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..')
W,H=96,72; q=random.Random(11)
s=[['.']*W for _ in range(H)]; o=[['·']*W for _ in range(H)]
zonas=[]; edificios=[]; entradas=[]; INICIO=(54,43); reservado=set()
def dentro(x,y): return 0<=x<W and 0<=y<H
def suelo(x,y,w,h,c,solo=None):
    for j in range(y,y+h):
        for i in range(x,x+w):
            if dentro(i,j) and (solo is None or s[j][i] in solo): s[j][i]=c
def pon(c,*ps):
    for x,y in ps:
        assert dentro(x,y) and o[y][x]=='·',('ocupado',c,x,y,o[y][x]); o[y][x]=c
def fila(c,x0,y,x1,paso=1): pon(c,*[(x,y) for x in range(x0,x1+1,paso)])
def col(c,x,y0,y1,paso=1): pon(c,*[(x,y) for y in range(y0,y1+1,paso)])
def reserva(x,y,w,h):
    for j in range(y,y+h):
        for i in range(x,x+w): reservado.add((i,j))
def zona(nombre,x,y,w,h,peligro): zonas.append((nombre,x,y,w,h,peligro))
def edificio(x,y,w,h,pared,techo,letrero,puertas,piso='_',cosas={},ventanas=True):
    for j in range(y,y+h):
        for i in range(x,x+w):
            b=i in(x,x+w-1) or j in(y,y+h-1)
            s[j][i]='#' if b else piso
            if b and ventanas and j==y+h-1 and x<i<x+w-1 and (i-x)%3==2: s[j][i]='W'
    for i,j in puertas:
        s[j][i]=piso
        # Deja libre el paso frente a cada puerta
        for d in range(1,3):
            for dx,dy in((0,1),(0,-1),(1,0),(-1,0)): reservado.add((i+dx*d,j+dy*d))
    for (i,j),c in cosas.items(): pon(c,(x+i,y+j))
    edificios.append((x,y,w,h,pared,techo,letrero)); reserva(x-1,y-1,w+2,h+2)

# ---------------- río, puentes
def rio_x(y):  # orilla izquierda, con meandros
    import math
    return int(round(63+2.2*math.sin(y/7.0)+1.2*math.sin(y/3.3+1)))
for y in range(H):
    a=rio_x(y); n=4+(1 if y%11<5 else 0)
    if y>58: n+=min(y-58,6)
    suelo(a,y,n,1,'~')
# ---------------- calles
def calle_h(y,x0,x1,ancho=3,banqueta=True):
    if banqueta: suelo(x0,y-1,x1-x0+1,ancho+2,'v','.:')
    suelo(x0,y,x1-x0+1,ancho,'a')
    for x in range(x0,x1+1):
        if x%2==0: s[y+ancho//2][x]='-'
def calle_v(x,y0,y1,ancho=3,banqueta=True):
    if banqueta: suelo(x-1,y0,ancho+2,y1-y0+1,'v','.:')
    suelo(x,y0,ancho,y1-y0+1,'a')
    for y in range(y0,y1+1):
        if y%2==0: s[y][x+ancho//2]='|'
calle_h(34,0,95); calle_v(43,0,71); calle_v(80,14,59)
suelo(42,33,5,5,'a'); suelo(79,33,5,5,'a')
for x,y in [(41,34),(41,35),(41,36),(47,34),(47,35),(47,36),(78,34),(78,35),(78,36),(84,34),(84,35),(84,36)]: s[y][x]='z'  # cruces peatonales
calle_h(16,14,42,2,False); suelo(14,15,28,1,'v'); suelo(14,18,28,1,'v')
# puentes: el de la carretera y uno angosto de madera al norte
for y in range(33,38):
    for x in range(60,72):
        if s[y][x] in '~av-.': s[y][x]='H' if y in(33,37) else s[y][x] if s[y][x] in 'a-' else 'a'
for y in (11,12):
    for x in range(58,72):
        if s[y][x]=='~': s[y][x]='H'
        elif s[y][x]=='.': s[y][x]=':'
suelo(47,11,12,2,':','.'); suelo(70,11,3,4,':','.')
# ---------------- parque central (inicio): despejado, cerca de todo, se defiende por los cuatro lados
zona('Parque central',47,37,15,14,0)
reserva(46,37,16,13)
for x in (47,60):
    for y in (38,48): pon('f',(x,y))
pon('b',(49,38),(58,38)); pon('n',(52,38),(55,38))
# ---------------- plaza, frente al parque
suelo(29,38,12,11,'q'); zona('Plaza',28,37,14,13,1); reserva(28,37,14,13)
pon('U',(34,42)); reserva(33,41,4,4)
pon('b',(32,40),(37,40),(32,46),(37,46)); pon('f',(30,39),(39,39),(30,47),(39,47)); pon('B',(29,43),(40,44),(34,48))
# ---------------- barrio
zona('El barrio',13,5,29,24,2)
edificio(15,7,9,7,'ladrillo','teja','',[(19,13)],cosas={(1,1):'D',(2,1):'D',(7,1):'M',(1,5):'M',(7,4):'E'})
edificio(28,6,11,8,'verde','pizarra','',[(33,13),(28,10)],cosas={(1,1):'E',(2,1):'E',(9,1):'D',(8,1):'D',(5,3):'M',(9,6):'M'})
edificio(15,20,10,7,'blanco','azul','',[(20,20),(24,23)],cosas={(1,1):'D',(1,5):'M',(5,5):'D',(8,1):'E',(8,5):'M'})
edificio(29,20,9,8,'ladrillo','teja','',[(33,20)],cosas={(1,1):'M',(7,1):'D',(1,6):'E',(2,6):'E',(7,6):'M',(4,6):'D'})
fila('C',14,28,26); fila('C',26,9,26); pon('C',(26,8),(26,10),(26,11),(26,21),(26,22),(26,24),(26,25),(26,26),(26,27))
pon('A',(21,15),(36,18),(39,11)); pon('B',(25,14),(27,19),(14,15),(40,19))
pon('f',(18,18),(31,15),(40,15))
# ---------------- bosque y cabaña del leñador: mucha madera, un solo acceso
zona('El bosque',0,0,13,46,1)
suelo(3,24,9,10,':','.'); suelo(8,28,6,2,':','.'); suelo(12,28,2,6,':','.')
edificio(3,22,7,6,'verde','pizarra','',[(6,27)],cosas={(1,1):'L',(2,1):'L',(5,1):'D',(5,4):'E'},ventanas=False)
pon('L',(4,30),(5,30),(10,26)); reserva(2,28,10,5)
# ---------------- granja: comida y madera, campo abierto
zona('La granja',3,47,36,24,2)
edificio(7,49,12,8,'granero','teja','GRANERO',[(12,56),(13,56),(18,52)],piso=':',cosas={(1,1):'p',(2,1):'p',(10,1):'p',(9,6):'p',(1,5):'L',(1,6):'L',(5,1):'R'},ventanas=False)
edificio(25,50,9,7,'blanco','azul','',[(29,56)],cosas={(1,1):'D',(2,1):'D',(7,1):'E',(7,5):'M',(1,5):'M'})
for y in range(60,68):
    for x in range(8,28):
        if x%5!=2 and y!=64:
            s[y][x]='='
            if (x+y)%2==0: pon('Y',(x,y))
        else: s[y][x]=':'
fila('C',6,58,16); fila('C',20,58,30); fila('C',6,69,30); col('C',6,59,68); pon('C',(30,59),(30,60),(30,61),(30,66),(30,67),(30,68))
suelo(17,57,3,3,':','.'); suelo(31,62,11,3,':','.'); pon('R',(23,58) if o[58][23]=='·' else (33,60)); pon('p',(32,58),(33,58),(32,66))
# ---------------- iglesia y cementerio: muros de piedra ya hechos, pero casi sin recursos
zona('La iglesia',47,51,15,20,2)
edificio(48,53,9,12,'piedra','pizarra','IGLESIA',[(52,64),(48,58)],cosas={(2,4):'b',(6,4):'b',(2,6):'b',(6,6):'b',(2,8):'b',(6,8):'b',(1,1):'E',(7,1):'M'})
for y in (54,57,60,63,66,69):
    for x in (58,60):
        if s[y][x]=='.' : pon('t' if (x+y)%4 else 'x',(x,y))
pon('t',(49,68),(51,68),(54,68),(56,68)); pon('f',(50,66),(47,52))
# ---------------- embarcadero: península con una sola entrada, lejos de todo
zona('El embarcadero',62,59,14,13,1)
suelo(66,62,7,6,'.'); suelo(58,64,8,2,'H','~'); suelo(59,64,3,2,':','.')
for x,y in((61,64),(62,64),(63,64),(64,64),(65,64),(61,65),(62,65),(63,65),(64,65),(65,65)):
    if s[y][x]!=':': s[y][x]='H'
for y in range(61,69):
    for x in range(73,80):
        if s[y][x]=='.' and (x<75): s[y][x]='~'
pon('L',(71,63)); pon('D',(71,66)); pon('f',(67,62)); reserva(66,62,7,6)
# ---------------- del otro lado del río: lo valioso y lo peligroso
zona('Gasolinera',70,22,13,12,3)
suelo(69,28,10,5,'a','.v'); suelo(79,28,1,5,'a')
edificio(69,20,9,7,'blanco','lamina','GAS',[(73,26)],piso='k',cosas={(1,1):'N',(3,1):'N',(5,1):'N',(7,1):'N',(1,4):'N',(7,4):'K'})
pon('G',(71,30),(74,30),(77,30)); pon('A',(72,32)); pon('f',(70,28),(78,28)); pon('B',(69,27))
zona('Deshuesadero',84,5,12,28,3)
suelo(85,7,10,14,'c','.'); 
for y in (8,11,14,17):
    for x in (86,89,92):
        if not (y==11 and x==89): pon('A',(x,y))
pon('K',(94,9),(94,12)); pon('i',(85,10),(88,13),(91,16),(94,19))
edificio(85,22,10,9,'lamina','lamina','TALLER',[(85,26),(90,30)],piso='c',cosas={(1,1):'K',(2,1):'K',(8,1):'K',(8,2):'K',(4,3):'A',(8,7):'i',(1,7):'i',(6,1):'E',(5,1):'E'})
fila('C',84,6,95); col('C',84,7,15); col('C',84,18,20); suelo(83,16,3,2,'c','.v')
zona('La clínica',67,0,16,16,4)
edificio(69,2,13,10,'blanco','blanco','CLÍNICA',[(75,11),(76,11),(81,6)],piso='k',cosas={(1,1):'K',(2,1):'K',(3,1):'K',(6,1):'K',(7,1):'K',(10,1):'D',(11,1):'D',(4,4):'M',(8,4):'M',(1,8):'D',(2,8):'D',(11,8):'K',(4,7):'M'})
suelo(73,12,7,3,'a','.:'); pon('A',(77,13)); pon('f',(73,13))
zona('Supermercado',70,38,26,21,4)
suelo(84,38,11,4,'a','.'); suelo(70,38,9,4,'a','.')
edificio(84,42,12,16,'ladrillo','lamina','SÚPER',[(88,57),(89,57),(84,50),(84,51),(90,42),(91,42)],piso='k',cosas={})
for y in (45,48,52,55):
    for x in (87,88,89,90,91,92): pon('N',(x,y))
pon('D',(85,43),(86,43),(94,43),(94,44)); pon('K',(94,55),(94,56))
pon('A',(85,39),(89,39),(92,39),(71,39),(75,40)); pon('B',(95,40),(70,41)); pon('f',(87,41),(78,39),(86,59)); pon('i',(83,44))
suelo(84,58,12,3,'v','.'); suelo(70,45,9,12,'q','.'); pon('b',(72,47),(76,47),(72,54),(76,54)); pon('f',(74,50)); pon('A',(80,52),(81,29),(80,18))
# ---------------- carretera: choques que dejan paso
pon('A',(15,34),(16,36),(33,36),(55,34),(62,36),(89,35),(43,5),(44,24),(43,52),(44,64)); pon('i',(14,36),(57,35),(42,25))
pon('B',(10,33),(27,33),(48,33),(38,37),(59,37),(41,9),(47,27),(41,56))
pon('f',(24,33),(42,20),(46,30),(42,62),(47,15),(57,33))
zona('La carretera',0,32,96,7,1)
# ---------------- accesos de la horda
for n,x,y in (('la carretera oeste',0,35),('la carretera este',95,35),('la calle norte',44,0),('la calle sur',44,71),('el bosque',0,11),('la orilla este',95,66)): entradas.append((n,x,y)); reserva(x-2,y-2,5,5)
# ---------------- vegetación: densa en el bosque y las orillas, rala en lo habitado
def cerca_de(x,y,letras,r=1): return any(dentro(x+i,y+j) and o[y+j][x+i] in letras for i in range(-r,r+1) for j in range(-r,r+1))
def libre(x,y): return s[y][x]=='.' and o[y][x]=='·' and (x,y) not in reservado
puntos=[(x,y) for x in range(W) for y in range(1,H)]; q.shuffle(puntos)
for x,y in puntos:
    if not libre(x,y): continue
    bosque = x<13 and y<46 or y<5 and x<42
    d = .62 if bosque else .34 if (y<32 and 47<=x<=62) or (x>83 and y>60) or (70<=x<=79 and y>57) or (47<=y and x<6) else .13
    if abs(y-11)<=1 and x<14: d*=.25  # vereda que cruza el bosque
    if q.random()<d and not cerca_de(x,y,'TPSLCA',1) : o[y][x]='P' if bosque and q.random()<.6 else 'S' if q.random()<.12 else 'T'
k=0
for x,y in puntos:
    if k<34 and libre(x,y) and not cerca_de(x,y,'TPSF',1): o[y][x]='F'; k+=1
for x,y in puntos:   # adornos sin choque
    if o[y][x]=='·' and s[y][x]=='.':
        r=q.random()
        if r<.05: o[y][x]='h'
        elif r<.07: o[y][x]='l'
        elif r<.082 and (x,y) not in reservado: o[y][x]='r'
    elif o[y][x]=='·' and s[y][x] in 'avqk' and q.random()<.025: o[y][x]=q.choice('gm')
    elif o[y][x]=='·' and s[y][x]=='~' and q.random()<.05: o[y][x]='j'
for y in range(H):   # suelo de bosque
    for x in range(W):
        if s[y][x]=='.' and (x<11+q.randrange(3) and y<44+q.randrange(3) or y<3+q.randrange(3) and x<42): s[y][x]=','
# ---------------- comprobar que todo se alcanza
SOL=set('TPSLCAMBEDNGKRUbtxfpinr'); ANCHO=dict(A=2,R=2,U=2)
def mapa_solido():
    b=[[s[y][x] in '#W~' for x in range(W)] for y in range(H)]
    for y in range(H):
        for x in range(W):
            c=o[y][x]
            if c in SOL:
                for i in range(ANCHO.get(c,1)):
                    if x+i<W: b[y][x+i]=True
                    if c=='U': b[y+1][x+i]=True
    return b
def alcanza(b):
    v={INICIO}; c=deque(v)
    while c:
        x,y=c.popleft()
        for i,j in((x+1,y),(x-1,y),(x,y+1),(x,y-1)):
            if dentro(i,j) and not b[j][i] and (i,j) not in v: v.add((i,j)); c.append((i,j))
    return v
quitados=0
while True:
    b=mapa_solido(); v=alcanza(b); malos=[]
    for y in range(H):
        for x in range(W):
            if o[y][x] in 'TPSF' and not any((x+i,y+j) in v for i,j in((1,0),(-1,0),(0,1),(0,-1))): malos.append((x,y))
    if not malos: break
    for x,y in malos: o[y][x]='·'
    quitados+=len(malos)
for n,x,y in entradas: assert (x,y) in v,('entrada sin camino',n)
for y in range(H):
    for x in range(W):
        if o[y][x] in 'LCAMBEDNGKRY': assert any((x+i,y+j) in v for i,j in((1,0),(-1,0),(0,1),(0,-1),(2,0))),('inalcanzable',o[y][x],x,y)
encerradas=[(x,y) for y in range(H) for x in range(W) if not b[y][x] and (x,y) not in v]
from collections import Counter
print('quitados',quitados,'casillas encerradas',len(encerradas),encerradas[:8]); print(Counter(c for l in o for c in l if c!='·'))
with open(os.path.join(R,'datos','mapa.txt'),'w') as f:
    f.write('[suelo]\n'+'\n'.join(map(''.join,s))+'\n[objetos]\n'+'\n'.join(map(''.join,o)))
    f.write('\n[zonas]\n'+'\n'.join(f'{n} | {x} {y} {w} {h} | {p}' for n,x,y,w,h,p in zonas))
    f.write('\n[edificios]\n'+'\n'.join(f'{x} {y} {w} {h} | {p} {t} | {l}' for x,y,w,h,p,t,l in edificios))
    f.write('\n[accesos]\n'+'\n'.join(f'{n} | {x} {y}' for n,x,y in entradas)+f'\n[inicio]\n{INICIO[0]} {INICIO[1]}\n')
