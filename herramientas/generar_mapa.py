#!/usr/bin/env python3
"""Arma datos/mapa.txt (192x136): primero el pueblo (96x72) y luego las afueras a su alrededor. Uso: python3 herramientas/generar_mapa.py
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
# ---------------- las afueras: el pueblo queda al centro de un mapa cuatro veces más grande
import math
OX,OY=48,32; VW,VH=W,H; W,H=192,136
viejo_s,viejo_o=s,o
s=[['.']*W for _ in range(H)]; o=[['·']*W for _ in range(H)]
for y in range(VH):
    for x in range(VW): s[y+OY][x+OX]=viejo_s[y][x]; o[y+OY][x+OX]=viejo_o[y][x]
zonas=[(n,x+OX,y+OY,w,h,p) for n,x,y,w,h,p in zonas]
edificios=[(x+OX,y+OY,w,h,p,t,l) for x,y,w,h,p,t,l in edificios]
reservado={(x+OX,y+OY) for x,y in reservado}; INICIO=(INICIO[0]+OX,INICIO[1]+OY)
vehiculos=[]   # (tipo, x, y): lugares posibles; en cada partida se usan algunos
def estaciona(tipo,*ps):
    for x,y in ps: assert o[y][x]=='·',(tipo,x,y,o[y][x]); vehiculos.append((tipo,x,y)); reserva(x-1,y-1,3,3)
# río completo y lago
def costa(x): return 123+2.4*math.sin(x/9.0)+1.2*math.sin(x/3.7)
for y in list(range(OY))+list(range(OY+VH,H)):
    a=rio_x(y-OY)+OX; n=5 if y<OY else 10+(y-OY-VH)//2
    suelo(a,y,n,1,'~')
for x in range(104,W):
    for y in range(108,H):
        if x<118: ancho_l=118-(y-118) if y>=118 else 999
        if (x>=118 and y>costa(x)) or (x<118 and y>=118 and x>=118-(y-117)): s[y][x]='~'
        elif x>=120 and y>costa(x)-8-2*math.sin(x/6.0) and s[y][x]=='.': s[y][x]='s'
# anillo de calles alrededor del pueblo
def puente_h(y,x0,x1):
    agua=[x for x in range(x0,x1+1) if any(s[y+k][x]=='~' for k in range(-1,4))]
    return agua
def calle_larga(y,x0,x1):
    agua=puente_h(y,x0,x1); calle_h(y,x0,x1)
    for x in range(x0,x1+1):
        if agua and min(agua)-1<=x<=max(agua)+1: s[y-1][x]='H'; s[y+3][x]='H'
calle_larga(14,20,172); calle_larga(107,30,178)
calle_larga(66,0,47); calle_larga(66,144,W-1)
calle_v(91,0,31); calle_v(91,104,H-1); calle_v(128,92,108); calle_v(44,14,109); calle_v(147,14,109)
for x,y in ((91,14),(91,107),(44,14),(44,66),(44,107),(147,14),(147,66),(147,107),(128,107)): suelo(x-1,y-1,5,5,'a')
zona('La carretera',0,64,W,7,1)
def z_ya(x,y): return any(a<=x<a+w and b<=y<b+h for _,a,b,w,h,_ in zonas)
# ---------------- la mina: cerro de roca con un túnel (escondite posible del camión)
zona('La mina',0,0,34,13,3)
for y in range(0,13):
    for x in range(0,33):
        if y<12 and not (12<=x<=16 and y>=11) and (x<30 or (x+y)%3): s[y][x]='^'
edificio(5,1,23,11,'piedra','pizarra','MINA',[(13,11),(14,11),(15,11)],piso=':',cosas={(1,1):'K',(2,1):'K',(5,1):'d',(8,1):'i',(1,8):'L',(2,8):'L',(1,4):'d',(20,9):'K',(21,9):'K',(21,1):'i'},ventanas=False)
for y in range(2,7): s[y][16]='#'
suelo(12,12,5,2,':','.^v'); pon('f',(11,12)); estaciona('camion',(21,5))
# ---------------- la fábrica: chatarra
zona('La fábrica',50,0,39,13,3)
edificio(56,1,26,11,'lamina','lamina','FÁBRICA',[(68,11),(69,11),(70,11),(56,6),(56,7)],piso='c',cosas={(1,1):'K',(2,1):'K',(3,1):'K',(22,1):'K',(23,1):'K',(24,1):'K',(5,4):'E',(6,4):'E',(5,7):'E',(6,7):'E',(10,4):'i',(11,4):'i',(17,4):'E',(18,4):'E',(17,7):'E',(18,7):'E',(24,9):'K',(1,9):'i',(13,1):'D',(21,9):'i'})
suelo(50,3,6,9,'c','.'); pon('A',(51,4),(52,9)); pon('i',(84,4),(85,4),(84,8),(86,10)); pon('B',(54,11)); pon('f',(66,12),(73,12))
# ---------------- skatepark
zona('El skatepark',95,19,13,12,1); suelo(96,20,11,10,'c','.~'); reserva(95,19,13,12)
pon('a',(97,22),(103,26)); pon('b',(96,20),(106,20)); pon('f',(96,29),(106,29)); pon('k',(101,23),(99,27)); pon('B',(106,23))
estaciona('patineta',(99,24),(102,21),(105,28),(98,29))
# ---------------- la colonia nueva
zona('La colonia nueva',117,0,29,31,2)
edificio(119,2,10,9,'blanco','teja','',[(124,10)],cosas={(1,1):'D',(2,1):'D',(8,1):'M',(1,7):'M',(8,6):'E',(5,3):'M'})
edificio(133,2,11,9,'verde','azul','',[(138,10)],cosas={(1,1):'E',(2,1):'E',(9,1):'D',(8,1):'D',(1,7):'M',(9,7):'M'})
edificio(119,20,9,9,'ladrillo','pizarra','',[(123,20)],cosas={(1,7):'D',(2,7):'D',(7,7):'M',(7,2):'E',(1,2):'M'})
edificio(133,20,10,9,'blanco','azul','',[(137,20)],cosas={(1,7):'M',(8,7):'D',(7,7):'D',(8,2):'E',(1,2):'E'})
pon('A',(129,12),(130,19)); pon('B',(131,12),(118,19)); pon('f',(126,12),(140,12),(126,19),(141,19)); pon('n',(122,12),(136,12))
estaciona('bicicleta',(136,11),(125,18)); estaciona('patineta',(121,11))
# ---------------- la feria
zona('La feria',151,18,41,24,3); suelo(153,20,36,20,'q','.'); reserva(152,19,38,22)
pon('w',(169,28)); pon('e',(156,23),(181,23),(156,35),(181,35))
edificio(167,33,9,6,'granero','teja','TIRO',[(171,38)],cosas={(1,1):'D',(2,1):'D',(6,1):'D',(7,1):'D',(1,4):'M',(7,4):'M'},ventanas=False)
pon('b',(164,22),(174,22),(163,31),(176,31)); pon('f',(154,20),(162,20),(176,20),(188,20),(154,30),(188,30),(162,39),(178,39)); pon('B',(161,24),(179,24)); pon('D',(160,28),(161,28),(178,28),(179,28)); pon('n',(168,21),(170,21))
fila('C',153,41,188); suelo(168,41,5,1,'q')
for x in range(168,173): o[41][x]='·'
suelo(150,29,4,3,'q','.'); suelo(168,17,4,3,'q','.v'); estaciona('bicicleta',(165,20))
# ---------------- campamento militar: lo mejor y lo más peligroso
zona('Campamento militar',151,44,41,20,4); suelo(153,46,37,16,':','.'); reserva(152,45,39,18)
for x in range(153,190,1):
    if x not in (168,169,170,171): pon('s',(x,62))
    if x not in (160,161,162): pon('s',(x,45))
for y in range(47,61):
    if y not in (52,53,54): pon('s',(152,y))
pon('q',(155,48),(155,51),(155,57),(160,57)); pon('K',(159,48),(160,48),(186,58),(187,58),(187,59)); pon('D',(159,51),(160,51)); pon('i',(165,60),(166,60),(173,60)); pon('f',(167,61),(173,61),(163,46)); pon('A',(184,61))
edificio(174,47,13,9,'piedra','lamina','CUARTEL',[(180,55),(181,55),(174,51)],piso='c',cosas={(1,1):'K',(2,1):'K',(3,1):'K',(9,1):'K',(10,1):'K',(11,1):'K',(11,7):'E',(10,7):'E',(1,7):'D',(5,4):'M',(6,4):'M'},ventanas=False)
suelo(168,62,4,3,':','.v'); estaciona('moto',(169,50))
# ---------------- la pista de aterrizaje y su hangar (escondite posible del camión)
zona('La pista',151,72,41,32,3); suelo(152,90,39,6,'a','.')
for x in range(153,191,3): s[92][x]='d'
for x in range(152,191): s[89][x]='c' if s[89][x]=='.' else s[89][x]; s[96][x]='c' if s[96][x]=='.' else s[96][x]
edificio(158,74,20,12,'lamina','blanco','HANGAR',[(166,85),(167,85),(168,85),(169,85)],piso='c',cosas={(1,1):'K',(2,1):'K',(18,1):'K',(17,1):'K',(1,9):'i',(2,9):'i',(18,9):'E',(17,9):'E',(1,5):'M',(13,1):'i'},ventanas=False)
suelo(164,86,8,4,'c','.'); reserva(151,86,41,12); pon('v',(179,92),(183,82)); pon('k',(156,91),(160,94),(172,91)); pon('f',(163,87),(172,87),(152,88),(189,88)); pon('i',(155,87),(156,87))
suelo(150,91,3,3,'a','.v'); estaciona('camion',(167,79)); estaciona('moto',(176,88))
# ---------------- la playa
zona('La playa',118,110,74,26,1)
edificio(134,111,10,7,'blanco','azul','MARISCOS',[(139,117)],cosas={(1,1):'N',(2,1):'N',(3,1):'N',(8,1):'D',(7,1):'D',(1,5):'M',(8,5):'M'})
edificio(180,111,8,8,'blanco','teja','FARO',[(183,118)],piso='k',cosas={(1,1):'K',(6,1):'D',(1,6):'L',(6,6):'E'},ventanas=False)
for y in range(119,132):
    for x in (156,157,158):
        if s[y][x] in '~s': s[y][x]='H'
for x,y in ((124,115),(131,113),(148,114),(154,112),(163,114),(171,113),(176,120),(146,120),(129,119)):
    if s[y][x] in 's.' and o[y][x]=='·': pon('y',(x,y))
for x,y in ((127,118),(133,120),(151,117),(161,118),(168,117),(173,117)):
    if s[y][x]=='s' and o[y][x]=='·': pon('u',(x,y))
pon('o',(141,120),(164,120)); pon('B',(137,119)); pon('b',(145,118),(153,116)); pon('f',(140,119),(155,118),(159,118)); estaciona('bicicleta',(150,113))
# ---------------- el motel
zona('El motel',58,111,31,25,2)
edificio(61,112,26,8,'verde','teja','MOTEL',[(63,119),(68,119),(73,119),(78,119),(83,119)],cosas={(1,1):'M',(3,1):'D',(6,1):'M',(8,1):'E',(11,1):'M',(13,1):'D',(16,1):'M',(18,1):'E',(21,1):'M',(24,1):'D'})
for x in (66,71,76,81):
    for y in range(113,119): s[y][x]='#' if y!=116 else '_'
suelo(60,121,28,8,'a','.'); reserva(59,120,30,10)
for x in range(61,87,3):
    for y in (122,123): s[y][x]='e'
pon('A',(62,122),(74,123),(80,122)); pon('f',(60,120),(74,120),(87,120),(60,129),(87,129)); pon('B',(65,120),(85,120)); suelo(88,124,3,3,'a','.v'); estaciona('moto',(69,124)); pon('n',(70,120),(76,120))
# ---------------- el maizal: laberinto de maíz alto con un granero en medio (escondite posible del camión)
zona('El maizal',0,111,42,25,2)
MX,MY,MC,MF=3,112,12,7; suelo(MX,MY,MC*3+1,MF*3+1,'M')
suelo(0,111,42,25,'.',':')
centro={(c,f) for c in (5,6,7) for f in (2,3,4)}; visto={(5,0)}; pila=[(5,0)]
def celda_maiz(c,f): suelo(MX+1+c*3,MY+1+f*3,2,2,':')
def abre(a,b):
    (c,f),(g,h)=a,b
    if c==g: suelo(MX+1+c*3,MY+3+min(f,h)*3,2,1,':')
    else: suelo(MX+3+min(c,g)*3,MY+1+f*3,1,2,':')
def vecinas(a): return [(a[0]+i,a[1]+j) for i,j in((1,0),(-1,0),(0,1),(0,-1)) if 0<=a[0]+i<MC and 0<=a[1]+j<MF and (a[0]+i,a[1]+j) not in centro]
celda_maiz(5,0)
while pila:
    op=[v for v in vecinas(pila[-1]) if v not in visto]
    if not op: pila.pop(); continue
    v=q.choice(op); visto.add(v); celda_maiz(*v); abre(pila[-1],v); pila.append(v)
for _ in range(14): a=(q.randrange(MC),q.randrange(MF)); [abre(a,v) for v in q.sample(vecinas(a),1) if a not in centro]
suelo(MX+1+5*3,MY+1+2*3,8,8,':')
edificio(MX+1+5*3,MY+1+2*3,8,6,'granero','teja','',[(MX+3+5*3,MY+6+2*3),(MX+4+5*3,MY+6+2*3),(MX+5+5*3,MY+6+2*3)],piso=':',cosas={},ventanas=False)
suelo(MX+4+5*3,MY+9+2*3,2,1,':')   # salida del claro hacia el laberinto
suelo(MX+1+5*3,MY,2,1,':'); suelo(MX+1+5*3,110,2,2,':','.v'); suelo(MX+1+5*3,107,12,3,':','.v')
estaciona('camion',(MX+5+5*3,MY+3+2*3)); reserva(MX,MY,MC*3+1,MF*3+1)
def salidas(c,f): return sum(s[MY+1+f*3+j][MX+1+c*3+i]==':' for i,j in ((2,0),(-1,0),(0,2),(0,-1)))
for c in range(MC):   # premio en cada callejón sin salida
    for f in range(MF):
        if (c,f) not in centro and salidas(c,f)==1 and (c,f)!=(5,0): o[MY+1+f*3][MX+1+c*3]=q.choice('pKDL')
# ---------------- la escuela: aquí falta un camión
zona('La escuela',3,36,39,28,3)
edificio(7,37,31,14,'ladrillo','azul','ESCUELA',[(21,50),(22,50),(23,50),(37,44),(37,45)],piso='k',cosas={(1,1):'E',(2,1):'E',(11,1):'E',(12,1):'E',(18,1):'E',(19,1):'E',(29,1):'D',(28,1):'D',(27,1):'N',(26,1):'N'})
for x in (15,24):
    for y in range(38,43): s[y][x]='#'
for x in range(8,37): s[43][x]='#' if x not in (11,12,19,20,30,31) else 'k'
for x0 in (9,17,26):
    for j in (39,41):
        for i in (0,2,4): 
            if o[j][x0+i]=='·': pon('M',(x0+i,j))
pon('K',(8,44),(9,44),(10,44),(26,44),(27,44),(28,44),(33,44),(34,44)); pon('b',(14,48),(29,48))
suelo(8,53,15,9,'o','.'); pon('c',(9,57),(21,57)); suelo(26,53,15,9,'a','.'); reserva(5,51,37,12)
for x in range(27,40,3):
    for y in (54,55): s[y][x]='e'
pon('f',(6,52),(24,52),(24,61),(39,52)); pon('b',(12,52),(17,52)); pon('A',(28,54),(37,54)); pon('k',(33,56),(35,56)); pon('B',(25,62)); suelo(21,51,3,2,'v','.'); suelo(30,62,4,3,'a','.v'); suelo(41,56,3,3,'a','.v')
estaciona('bicicleta',(25,54),(19,52)); estaciona('patineta',(15,60))
# ---------------- gasolinera del oeste
zona('Gasolinera del oeste',2,71,22,13,2); suelo(3,70,18,7,'a','.v')
edificio(5,78,10,6,'blanco','lamina','GAS',[(9,78),(10,78)],piso='k',cosas={(1,1):'N',(1,4):'N',(3,4):'N',(5,4):'N',(8,4):'K',(8,1):'D'})
pon('G',(6,73),(10,73),(14,73)); pon('f',(4,71),(19,71)); pon('A',(17,74)); pon('B',(16,78)); reserva(2,70,20,8); estaciona('moto',(18,79))
# ---------------- campamento de verano
zona('El campamento',6,88,32,16,1); suelo(14,91,16,10,':','.'); reserva(13,90,18,12)
pon('q',(15,91),(21,91),(26,91),(15,99)); pon('L',(20,96),(22,96),(24,97),(18,95)); pon('b',(20,98),(24,95)); pon('D',(27,99),(28,99)); pon('f',(19,93)); suelo(30,95,13,2,':','.v'); estaciona('bicicleta',(28,96))
zona('El bosque viejo',0,18,43,18,1)
# ---------------- vehículos en el pueblo
estaciona('bicicleta',(50+OX,46+OY),(26+OX,19+OY),(36+OX,61+OY)); estaciona('patineta',(57+OX,46+OY),(38+OX,44+OY)); estaciona('moto',(83+OX,25+OY),(92+OX,25+OY-5))
# ---------------- choques y farolas de las calles nuevas
pon('A',(25,15),(38,14),(75,16),(115,14),(150,15),(33,108),(55,107),(100,109),(140,108),(170,107),(12,67),(30,66),(155,68),(180,66),(44,25),(45,82),(44,100),(148,38),(147,60),(147,80),(92,8),(91,125),(129,100))
for x in range(24,172,14): 
    if s[13][x]=='v' and o[13][x]=='·': pon('f',(x,13))
for x in range(52,178,14):
    if s[110][x]=='v' and o[110][x]=='·': pon('f',(x,110))
for y in range(22,106,13):
    for x in (43,150):
        if s[y][x]=='v' and o[y][x]=='·': pon('f',(x,y))
for x in (6,20,34,158,172,186):
    if s[65][x]=='v' and o[65][x]=='·': pon('f',(x,65))
# ---------------- accesos de la horda
entradas=[]
for n,x,y in (('la carretera oeste',0,67),('la carretera este',W-1,67),('la calle norte',92,0),('la calle sur',92,H-1),('el bosque viejo',0,27),('la costa',W-1,113)): entradas.append((n,x,y)); reserva(x-2,y-2,5,5)
# ---------------- vegetación: densa en los bosques y las orillas, rala en lo habitado
def cerca_de(x,y,letras,r=1): return any(dentro(x+i,y+j) and o[y+j][x+i] in letras for i in range(-r,r+1) for j in range(-r,r+1))
def libre(x,y): return s[y][x]=='.' and o[y][x]=='·' and (x,y) not in reservado
def bosque(x,y): u,v=x-OX,y-OY; return (u<13 and 0<=v<46 and u>=0) or (0<=v<5 and 0<=u<42) or (x<43 and 18<=y<36) or (x<4 and y<110)
def densidad(x,y):
    u,v=x-OX,y-OY
    if bosque(x,y): return .5
    if 0<=u<VW and 0<=v<VH:
        return .3 if (v<32 and 47<=u<=62) or (u>83 and v>60) or (70<=u<=79 and v>57) or (47<=v and u<6) else .12
    return .22 if not z_ya(x,y) else .09
puntos=[(x,y) for x in range(W) for y in range(1,H)]; q.shuffle(puntos)
for x,y in puntos:
    if not libre(x,y): continue
    d=densidad(x,y); b=bosque(x,y)
    if (abs(y-OY-11)<=1 and OX<=x<OX+14) or (abs(y-27)<=1 and x<44): d*=.25  # veredas que cruzan los bosques
    if q.random()<d and not cerca_de(x,y,'TPSLCA',1) : o[y][x]='P' if b and q.random()<.6 else 'S' if q.random()<.12 else 'T'
k=0
for x,y in puntos:
    if k<100 and libre(x,y) and not cerca_de(x,y,'TPSF',1): o[y][x]='F'; k+=1
for x,y in puntos:   # adornos sin choque
    if o[y][x]=='·' and s[y][x]=='.':
        r=q.random()
        if r<.05: o[y][x]='h'
        elif r<.07: o[y][x]='l'
        elif r<.08 and (x,y) not in reservado: o[y][x]='r'
    elif o[y][x]=='·' and s[y][x] in 'avqk' and q.random()<.02: o[y][x]=q.choice('gm')
    elif o[y][x]=='·' and s[y][x]=='~' and y<118 and q.random()<.05: o[y][x]='j'
for y in range(H):   # suelo de bosque
    for x in range(W):
        if s[y][x]=='.' and (bosque(x,y) or bosque(x+q.randrange(-2,3),y+q.randrange(-2,3))): s[y][x]=','
# ---------------- comprobar que todo se alcanza
SOL=set('TPSLCAMBEDNGKRUbtxfpinracweqsvyuokd'); ANCHO=dict(A=2,R=2,U=2,a=2,w=3,e=3,q=3,v=4,o=3)
def mapa_solido():
    b=[[s[y][x] in '#W~^M' for x in range(W)] for y in range(H)]
    for y in range(H):
        for x in range(W):
            c=o[y][x]
            if c in SOL:
                for i in range(ANCHO.get(c,1)):
                    if x+i<W: b[y][x+i]=True
                    if c in 'Ue': b[y+1][x+i]=True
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
# El camión mide dos casillas: debe poder salir de cada escondite hasta el pueblo
def alcanza_ancho(b,desde):
    cabe=lambda x,y: dentro(x,y) and dentro(x+1,y+1) and not(b[y][x] or b[y][x+1] or b[y+1][x] or b[y+1][x+1])
    ini=[(desde[0]+i,desde[1]+j) for i in(0,-1) for j in(0,-1) if cabe(desde[0]+i,desde[1]+j)]; v=set(ini); c=deque(ini)
    while c:
        x,y=c.popleft()
        for i,j in((x+1,y),(x-1,y),(x,y+1),(x,y-1)):
            if cabe(i,j) and (i,j) not in v: v.add((i,j)); c.append((i,j))
    return v
if os.environ.get('VER'):
    va=alcanza_ancho(b,INICIO); print('\n'.join(''.join('+' if (x,y) in va else s[y][x] if b[y][x] and s[y][x] in '#^M~' else o[y][x] if b[y][x] else ' ' for x in range(0,60)) for y in range(84,H)))
for t,x,y in vehiculos:
    assert (x,y) in v,('vehículo encerrado',t,x,y)
    if t=='camion': assert any((INICIO[0]+i,INICIO[1]+j) in alcanza_ancho(b,(x,y)) for i in (0,-1) for j in (0,-1)),('el camión no cabe',x,y)
from collections import Counter
print('quitados',quitados,'casillas encerradas',len(encerradas),encerradas[:8]); print(Counter(c for l in o for c in l if c!='·'))
with open(os.path.join(R,'datos','mapa.txt'),'w') as f:
    f.write('[suelo]\n'+'\n'.join(map(''.join,s))+'\n[objetos]\n'+'\n'.join(map(''.join,o)))
    f.write('\n[zonas]\n'+'\n'.join(f'{n} | {x} {y} {w} {h} | {p}' for n,x,y,w,h,p in zonas))
    f.write('\n[edificios]\n'+'\n'.join(f'{x} {y} {w} {h} | {p} {t} | {l}' for x,y,w,h,p,t,l in edificios))
    f.write('\n[vehiculos]\n'+'\n'.join(f'{t} | {x} {y}' for t,x,y in vehiculos))
    f.write('\n[accesos]\n'+'\n'.join(f'{n} | {x} {y}' for n,x,y in entradas)+f'\n[inicio]\n{INICIO[0]} {INICIO[1]}\n')
