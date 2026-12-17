#!/usr/bin/env python3
"""Genera los sprites provisionales y el mapa. Uso: python3 herramientas/generar_arte.py
Al reemplazar un PNG por arte propio, conserva su tamaño y acomodo."""
from PIL import Image, ImageDraw
import random, os
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
A = os.path.join(R, 'arte')
P = dict(negro='#1a1720', sombra='#2e2a38', gris1='#4a4a5a', gris2='#6f7482', gris3='#9aa0a8', blanco='#dcdcd0',
 pasto1='#4d6b3c', pasto2='#5a7a45', pasto3='#3f5a35', hoja1='#2f4a30', hoja2='#3f6339', hoja3='#587f47',
 tierra1='#7a6348', tierra2='#8d7556', asf1='#4b4b52', asf2='#56565d', linea='#b9a760',
 mad0='#3d2a22', mad1='#5f4030', mad2='#83583c', mad3='#a87a50', piso1='#8a6a4c', piso2='#7b5d43',
 muro1='#8c7f74', muro2='#a5988a', muro3='#5e554f', techo='#3b3540',
 piel='#d9a27a', piel2='#b87d5c', pelo='#3a2620', camisa='#3f6f8f', camisa2='#2f5570', pant='#3b3f5a', bota='#2a2230',
 z1='#7f9a5c', z2='#5f7845', zropa='#6b5a5a', zropa2='#4f4348', zpant='#44404f',
 c1='#a3a86a', c2='#7d8450', cropa='#8a4a3a', cropa2='#683630',
 sangre='#b3202a', sangre2='#7a1420', fuego1='#f6d64a', fuego2='#f08a2a', fuego3='#c43a1e', metal1='#7e8894', metal2='#b4bcc4', rojo='#a0443c', azul='#4a6a8a')
def c(n): 
    h=P[n]; return tuple(int(h[i:i+2],16) for i in (1,3,5))+(255,)
def lienzo(w,h): return Image.new('RGBA',(w,h),(0,0,0,0))
def rect(im,x,y,w,h,col):
    for j in range(int(y),int(y+h)):
        for i in range(int(x),int(x+w)):
            if 0<=i<im.width and 0<=j<im.height: im.putpixel((i,j),c(col))
def px(im,col,*pts):
    for x,y in pts: rect(im,x,y,1,1,col)
def contorno(im,col='negro'):
    s=im.copy()
    for y in range(im.height):
        for x in range(im.width):
            if s.getpixel((x,y))[3]==0:
                for dx,dy in((1,0),(-1,0),(0,1),(0,-1)):
                    u,v=x+dx,y+dy
                    if 0<=u<im.width and 0<=v<im.height and s.getpixel((u,v))[3]:
                        im.putpixel((x,y),c(col)); break
    return im
def guardar(im,n): im.save(os.path.join(A,n))

# ---------- personajes: 11 columnas (caminar 4, atacar 3, morir 4) x 3 filas (abajo, arriba, derecha)
def persona(d,pose,i,T,zombie=False):
    im=lienzo(16,16); b=0; l=r=0
    if pose=='cam':
        b=[0,1,0,1][i]; l=[1,0,-1,0][i]; r=-l
    y=1+(1 if b else 0)
    # piernas
    if d<2:
        rect(im,5,12,2,3-max(0,l),T['pant']); rect(im,9,12,2,3-max(0,r),T['pant'])
        rect(im,5,14-max(0,l),2,1,T['bota']); rect(im,9,14-max(0,r),2,1,T['bota'])
    else:
        rect(im,6+l,12,2,3,T['pant']); rect(im,8-l,12,2,3,T['pant'])
        rect(im,6+l,14,2,1,T['bota']); rect(im,8-l,14,2,1,T['bota'])
    # cuerpo
    if d<2:
        rect(im,4,y+7,8,4,T['ropa']); rect(im,4,y+10,8,1,T['ropa2'])
        if zombie and d==0: px(im,'sangre2',(6,y+8),(7,y+9),(7,y+8)); px(im,T['piel'],(9,y+10))
    else:
        rect(im,5,y+7,6,4,T['ropa']); rect(im,5,y+10,6,1,T['ropa2'])
    # cabeza
    rect(im,4,y+1,8,6,T['piel']); rect(im,5,y,6,1,T['pelo'])
    if d==0:
        rect(im,4,y+1,8,2,T['pelo']); px(im,T['piel'],(6,y+2),(7,y+2),(9,y+2))
        o='sangre' if zombie else 'negro'
        px(im,o,(6,y+4),(9,y+4)); rect(im,4,y+6,8,1,T['piel2'])
        if zombie: rect(im,7,y+5,3,2,'negro'); px(im,'blanco',(8,y+5)); px(im,T['piel2'],(5,y+2),(10,y+3))
    elif d==1:
        rect(im,4,y+1,8,5,T['pelo']); rect(im,5,y+6,6,1,T['piel2'])
        if zombie: px(im,T['piel2'],(6,y+3),(7,y+3),(9,y+2))
    else:
        rect(im,4,y+1,8,2,T['pelo']); rect(im,4,y+3,3,2,T['pelo']); px(im,'sangre' if zombie else 'negro',(10,y+4)); rect(im,5,y+6,7,1,T['piel2'])
    # brazos
    at = i if pose=='at' else -1
    if zombie:
        e=[0,2,1][at] if at>=0 else (1 if pose=='cam' and i%2 else 0)
        if d==0: rect(im,3,y+8,2,3+e,T['piel']); rect(im,11,y+8,2,3+e,T['piel']); 
        elif d==1: rect(im,3,y+6-e,2,3,T['piel']); rect(im,11,y+6-e,2,3,T['piel'])
        else: rect(im,9,y+7,4+e,1,T['piel']); rect(im,9,y+9,3+e,1,T['piel2'])
        if at==1 and d==0: px(im,'blanco',(4,y+12),(11,y+12))
    else:
        if d==0: rect(im,3,y+7,1,3,T['piel']); rect(im,12,y+7,1,3 if at<0 else 2,T['piel'])
        elif d==1: rect(im,3,y+7,1,3,T['piel']); rect(im,12,y+7,1,3,T['piel'])
        else: rect(im,7,y+8,2 if at<0 else 5,2,T['piel2'])
        if d!=1: rect(im,4 if d==0 else 5,y+7,1,3,'mad2'); 
        if d==1: rect(im,5,y+7,6,4,'mad2'); rect(im,6,y+8,4,1,'mad3')
    contorno(im)
    return im
def muerto(im,i,T):
    if i==0: o=lienzo(16,16); o.paste(im,(0,1)); return o
    o=lienzo(16,16)
    if i==1:
        q=im.resize((16,11),0); o.paste(q,(0,5))
    else:
        q=im.rotate(90).crop((0,0,16,16)).resize((16,10 if i==2 else 8),0); o.paste(q,(0,16-q.height))
        s=lienzo(16,16); rect(s,2,13,12,2,'sangre2'); rect(s,4,12,8,3,'sangre2')
        s.alpha_composite(o); o=s
    return o
def hoja(nombre,T,z=False):
    H=lienzo(16*11,48)
    for d in range(3):
        for i in range(4): H.paste(persona(d,'cam',i,T,z),(16*i,16*d))
        for i in range(3): H.paste(persona(d,'at',i,T,z),(16*(4+i),16*d))
        base=persona(d,'cam',0,T,z)
        for i in range(4): H.paste(muerto(base,i,T),(16*(7+i),16*d))
    guardar(H,nombre)
hoja('jugador.png',dict(piel='piel',piel2='piel2',pelo='pelo',ropa='camisa',ropa2='camisa2',pant='pant',bota='bota'))
# Compañeros de partida en LAN: misma persona con otra camisa y pelo
for n,(r1,r2,pe) in enumerate((('#b5533c','#8a3b2a','#6b4a2a'),('#4f8a4a','#386636','#1f1a1a'),('#8a5fa8','#67437f','#b08a4a')),2):
    P.update(cam_a=r1,cam_b=r2,pelo_x=pe)
    hoja(f'jugador_{n}.png',dict(piel='piel',piel2='piel2',pelo='pelo_x',ropa='cam_a',ropa2='cam_b',pant='pant',bota='bota'))
hoja('caminante.png',dict(piel='z1',piel2='z2',pelo='sombra',ropa='zropa',ropa2='zropa2',pant='zpant',bota='negro'),True)
hoja('corredor.png',dict(piel='c1',piel2='c2',pelo='mad1',ropa='cropa',ropa2='cropa2',pant='gris1',bota='negro'),True)

# ---------- bate y golpe
im=lienzo(16,5); rect(im,1,2,5,1,'mad1'); rect(im,6,1,8,3,'mad3'); rect(im,6,3,8,1,'mad2'); guardar(contorno(im),'bate.png')
im=lienzo(16,5); rect(im,1,2,5,1,'mad1'); rect(im,6,1,8,3,'mad3'); rect(im,6,3,8,1,'mad2'); px(im,'metal2',(8,0),(11,0),(13,0),(9,4),(12,4),(14,2)); guardar(contorno(im),'bate_clavos.png')

# ---------- suelo: 0-3 pasto, 4 tierra, 5 asfalto, 6 linea h, 7 linea v, 8 piso, 9 pared frente, 10 pared tope, 11 acera
rnd=random.Random(7); S=lienzo(16*12,16)
def ruido(x0,base,otros,n):
    rect(S,x0,0,16,16,base)
    for _ in range(n): px(S,rnd.choice(otros),(x0+rnd.randrange(16),rnd.randrange(16)))
for k in range(4):
    ruido(16*k,'pasto1',['pasto2','pasto3'],10)
    for _ in range([1,3,4,2][k]):
        x,y=rnd.randrange(1,14),rnd.randrange(2,14); px(S,'pasto2',(16*k+x,y),(16*k+x+1,y-1)); px(S,'pasto3',(16*k+x+1,y))
px(S,'linea',(32+4,5),(32+11,11)); px(S,'blanco',(48+7,4))
ruido(64,'tierra1',['tierra2','tierra2','mad2'],22)
for k in (5,6,7): ruido(16*k,'asf1',['asf2'],14)
rect(S,96+3,7,10,2,'linea'); rect(S,112+7,3,2,10,'linea')
rect(S,128,0,16,16,'piso1')
for j in (3,7,11,15): rect(S,128,j,16,1,'piso2')
px(S,'piso2',(133,0),(133,1),(133,2),(140,4),(140,5),(140,6),(131,8),(131,9),(131,10),(138,12),(138,13),(138,14))
rect(S,144,0,16,16,'muro1'); rect(S,144,0,16,2,'muro3'); rect(S,144,14,16,2,'muro3')
for j,o in((5,0),(9,4),(13,0)):
    rect(S,144,j,16,1,'muro3')
    for x in range(o+3,16,8): rect(S,144+x,j-3,1,3,'muro3')
rect(S,146,3,2,1,'muro2'); rect(S,154,7,3,1,'muro2'); rect(S,149,11,3,1,'muro2')
rect(S,160,0,16,16,'techo'); rect(S,160,0,16,1,'sombra'); rect(S,161,2,14,12,'sombra'); rect(S,162,3,12,10,'techo')
ruido(176,'gris2',['gris3','gris1'],8); rect(S,176,15,16,1,'gris1'); rect(S,191,0,1,16,'gris1')
guardar(S,'suelo.png')

# ---------- puntos de recurso: cada hoja tiene 2 cuadros (lleno, agotado)
def par(nombre,w,h,lleno,vacio):
    H=lienzo(w*2,h)
    for k,f in enumerate((lleno,vacio)):
        i=lienzo(w,h); f(i); contorno(i); H.paste(i,(w*k,0))
    guardar(H,nombre)
def arbol(i):
    rect(i,10,23,4,8,'mad1'); rect(i,12,23,1,7,'mad2')
    d=ImageDraw.Draw(i)
    d.ellipse((2,6,21,24),fill=c('hoja1')); d.ellipse((2,4,20,20),fill=c('hoja2')); d.ellipse((5,2,17,12),fill=c('hoja3'))
    q=random.Random(3)
    for _ in range(34):
        x,y=q.randrange(3,20),q.randrange(4,22)
        if i.getpixel((x,y))[3]: px(i,q.choice(['hoja1','hoja2','hoja3']),(x,y),(x+1,y))
def tocon(i): rect(i,9,26,6,5,'mad1'); rect(i,9,25,6,2,'mad3'); px(i,'mad2',(11,25),(12,26))
par('arbol.png',24,32,arbol,tocon)
def auto(col,cap):
    def f(i):
        rect(i,2,6,28,8,col); rect(i,8,2,14,5,col); rect(i,10,3,5,3,'azul' if not cap else 'negro'); rect(i,16,3,5,3,'azul' if not cap else 'negro')
        rect(i,2,12,28,2,'sombra'); rect(i,5,12,5,4,'negro'); rect(i,22,12,5,4,'negro'); px(i,'gris2',(7,14),(24,14))
        px(i,'fuego1' if not cap else 'sombra',(29,8),(29,9)); px(i,'mad2',(12,8),(13,9),(19,7),(20,10),(4,9),(5,8))
        if cap: rect(i,22,6,7,2,'negro'); rect(i,23,7,4,2,'gris1'); rect(i,11,8,4,3,'sombra')
    return f
par('auto.png',32,18,auto('rojo',0),auto('rojo',1))
def bote(l):
    def f(i):
        rect(i,4,5,8,10,'metal1'); rect(i,6,5,1,10,'metal2'); rect(i,9,5,1,10,'gris1')
        if l: rect(i,3,3,10,2,'metal2'); rect(i,7,2,2,1,'metal1')
        else: rect(i,4,4,8,2,'negro')
    return f
par('bote.png',16,16,bote(1),bote(0))
def arbusto(l):
    def f(i):
        d=ImageDraw.Draw(i); d.ellipse((1,4,14,14),fill=c('hoja1')); d.ellipse((2,3,12,11),fill=c('hoja2')); px(i,'hoja3',(4,5),(5,4),(8,4),(10,6),(6,7))
        if l:
            for x,y in((4,8),(8,6),(11,9),(7,11)): px(i,'sangre',(x,y),(x+1,y),(x,y+1)); px(i,'blanco',(x,y))
    return f
par('arbusto.png',16,16,arbusto(1),arbusto(0))
def estante(cols):
    def f(i):
        rect(i,1,1,14,14,'mad1'); rect(i,2,2,12,5,'mad0'); rect(i,2,8,12,5,'mad0'); rect(i,1,7,14,1,'mad3'); rect(i,1,1,14,1,'mad3')
        for k,col in enumerate(cols): rect(i,3+(k%4)*3,3+(k//4)*6,2,4,col)
    return f
par('despensa.png',16,16,estante(['rojo','blanco','linea','rojo','pasto2','rojo','blanco','linea']),estante([]))
par('estante.png',16,16,estante(['metal2','metal1','azul','metal2','metal1','fuego2','metal2','metal1']),estante([]))
def mueble(l):
    def f(i):
        if l:
            rect(i,1,3,14,6,'mad3'); rect(i,2,4,12,4,'mad2'); rect(i,1,9,14,2,'mad1'); rect(i,2,11,2,4,'mad1'); rect(i,12,11,2,4,'mad1'); rect(i,6,5,3,2,'blanco')
        else: rect(i,2,12,6,2,'mad1'); rect(i,8,10,5,2,'mad2'); rect(i,4,9,2,2,'mad2')
    return f
par('mueble.png',16,16,mueble(1),mueble(0))
def cerca(l):
    def f(i):
        if l:
            for x in (2,7,12): rect(i,x,3,2,12,'mad3'); rect(i,x+1,4,1,11,'mad2')
            rect(i,0,6,16,2,'mad2'); rect(i,0,11,16,2,'mad2')
        else: rect(i,2,11,2,4,'mad2'); rect(i,12,12,2,3,'mad2')
    return f
par('cerca.png',16,16,cerca(1),cerca(0))

# ---------- piezas de construcción (16x16, la fogata y la trampa tienen cuadros)
def muro(i):
    for x in (0,4,8,12): rect(i,x,2,4,14,'mad2'); rect(i,x,2,1,14,'mad1'); rect(i,x+2,3,1,12,'mad3'); rect(i,x+1,1,2,1,'mad3')
    rect(i,0,5,16,2,'mad1'); rect(i,0,11,16,2,'mad1'); px(i,'metal2',(2,5),(6,11),(10,5),(14,11))
im=lienzo(16,16); muro(im); guardar(im,'muro.png')
im=lienzo(16,16); rect(im,0,0,16,16,'mad0'); rect(im,2,1,12,15,'mad3'); 
for x in (5,8,11): rect(im,x,1,1,15,'mad2')
rect(im,2,4,12,2,'metal1'); rect(im,2,11,12,2,'metal1'); rect(im,11,8,2,2,'fuego1'); guardar(im,'puerta.png')
H=lienzo(48,16)
for k in range(3):
    i=lienzo(16,16); 
    for x,y in((3,11),(5,13),(9,13),(12,11)): rect(i,x-1,y,3,2,'gris2')
    rect(i,4,11,9,2,'mad1'); rect(i,5,10,7,1,'mad2')
    h=[0,1,-1][k]; rect(i,5,7-h,6,4+h,'fuego3'); rect(i,6+k%2,4-h,3,6+h,'fuego2'); rect(i,7,6-h,2,4+h,'fuego1'); px(i,'fuego2',(5+k*2,3),(10-k,5))
    H.paste(i,(16*k,0))
guardar(H,'fogata.png')
H=lienzo(32,16)
for k in range(2):
    i=lienzo(16,16); rect(i,1,1,14,14,'mad1'); rect(i,2,2,12,12,'mad0')
    for x in (3,7,11):
        for y in (4,8,12):
            if k==0: rect(i,x,y-1,2,2,'metal1'); px(i,'metal2',(x,y-2))
            else: rect(i,x,y-2,2,3,'metal2'); px(i,'sangre',(x,y-3),(x+1,y-2),(x,y))
    H.paste(i,(16*k,0))
guardar(H,'trampa.png')
im=lienzo(16,16); rect(im,1,4,14,5,'mad3'); rect(im,1,9,14,2,'mad1'); rect(im,2,11,2,4,'mad1'); rect(im,12,11,2,4,'mad1'); rect(im,3,5,5,1,'metal2'); rect(im,3,6,2,1,'mad1'); rect(im,10,3,3,3,'metal1'); px(im,'fuego2',(11,7)); contorno(im); guardar(im,'banco.png')
H=lienzo(32,16)   # grietas: daño medio, daño grave
for k,pts in enumerate(([(4,3),(5,4),(5,5),(6,6),(11,9),(10,10),(10,11)],[(4,3),(5,4),(5,5),(6,6),(7,7),(6,8),(7,9),(11,9),(10,10),(10,11),(9,12),(12,3),(11,4),(12,5),(2,12),(3,13),(3,11),(13,13),(12,12)])):
    for x,y in pts: px(H,'negro',(16*k+x,y),(16*k+x+1,y))
guardar(H,'grietas.png')

# ---------- iconos 12x12: madera chatarra comida vida hambre golpe mano martillo reparar sol luna candado pausa demoler cerrar calavera
N=['madera','chatarra','comida','vida','hambre','golpe','mano','martillo','reparar','sol','luna','candado','pausa','demoler','cerrar','calavera']
I=lienzo(12*len(N),12)
def ic(n,f):
    i=lienzo(12,12); f(i); contorno(i); I.paste(i,(12*N.index(n),0))
ic('madera',lambda i:(rect(i,1,3,10,3,'mad2'),rect(i,1,3,10,1,'mad3'),rect(i,1,7,10,3,'mad2'),rect(i,1,7,10,1,'mad3'),rect(i,9,4,2,2,'mad3'),rect(i,9,8,2,2,'mad3')))
ic('chatarra',lambda i:(rect(i,3,2,6,8,'metal1'),rect(i,1,4,10,4,'metal1'),rect(i,3,3,5,1,'metal2'),rect(i,5,5,2,2,'negro')))
ic('comida',lambda i:(rect(i,3,2,6,8,'rojo'),rect(i,3,1,6,2,'metal2'),rect(i,3,9,6,2,'metal1'),rect(i,4,5,4,2,'blanco')))
ic('vida',lambda i:(rect(i,1,3,4,3,'sangre'),rect(i,6,3,4,3,'sangre'),rect(i,2,2,2,1,'sangre'),rect(i,7,2,2,1,'sangre'),rect(i,2,6,7,1,'sangre'),rect(i,3,7,5,1,'sangre'),rect(i,4,8,3,1,'sangre'),rect(i,5,4,1,5,'sangre'),px(i,'blanco',(3,3))))
ic('hambre',lambda i:(rect(i,5,2,5,5,'mad3'),rect(i,4,3,5,4,'mad2'),rect(i,3,7,2,2,'blanco'),rect(i,1,8,3,2,'blanco')))
ic('golpe',lambda i:([rect(i,1+k,9-k,2,2,'mad3') for k in range(8)],rect(i,7,1,3,4,'mad3'),px(i,'mad1',(1,10),(2,9))))
ic('mano',lambda i:(rect(i,3,4,6,6,'piel'),rect(i,3,2,1,3,'piel'),rect(i,5,1,1,4,'piel'),rect(i,7,2,1,3,'piel'),rect(i,9,5,2,2,'piel'),rect(i,3,8,6,2,'piel2')))
ic('martillo',lambda i:(rect(i,5,4,2,7,'mad3'),rect(i,2,1,8,3,'metal2'),rect(i,2,3,8,1,'metal1')))
ic('reparar',lambda i:([rect(i,2+k,8-k,2,2,'metal2') for k in range(6)],rect(i,7,1,1,3,'metal2'),rect(i,9,3,2,2,'metal2'),px(i,'metal1',(2,9),(3,9))))
ic('sol',lambda i:(rect(i,4,4,4,4,'fuego1'),px(i,'fuego1',(5,2),(6,2),(5,9),(6,9),(2,5),(2,6),(9,5),(9,6),(3,3),(8,3),(3,8),(8,8))))
ic('luna',lambda i:(rect(i,4,1,4,1,'blanco'),rect(i,3,2,3,1,'blanco'),rect(i,2,3,3,5,'blanco'),rect(i,3,8,4,1,'blanco'),rect(i,4,9,5,1,'blanco'),rect(i,8,8,2,1,'blanco')))
ic('candado',lambda i:(rect(i,3,5,6,5,'fuego2'),rect(i,4,2,1,3,'metal2'),rect(i,7,2,1,3,'metal2'),rect(i,4,2,4,1,'metal2'),px(i,'negro',(5,7),(6,7))))
ic('pausa',lambda i:(rect(i,3,2,2,8,'blanco'),rect(i,7,2,2,8,'blanco')))
ic('demoler',lambda i:(rect(i,3,4,6,6,'rojo'),rect(i,2,2,8,1,'metal2'),rect(i,5,1,2,1,'metal2'),px(i,'blanco',(4,5),(4,6),(4,7),(7,5),(7,6),(7,7))))
ic('cerrar',lambda i:[(rect(i,2+k,2+k,2,1,'blanco'),rect(i,8-k,2+k,2,1,'blanco')) for k in range(7)])
ic('calavera',lambda i:(rect(i,2,2,8,5,'blanco'),rect(i,3,1,6,1,'blanco'),rect(i,4,7,4,3,'blanco'),rect(i,3,4,2,2,'negro'),rect(i,7,4,2,2,'negro'),px(i,'negro',(5,9),(6,9))))
guardar(I,'iconos.png')

# ---------- botones redondos (normal, presionado) y luz por escalones
H=lienzo(80,40)
for k in range(2):
    d=ImageDraw.Draw(H); x=40*k; d.ellipse((x,0,x+39,39),fill=(26,23,32,190)); d.ellipse((x+2,2,x+37,37),fill=(74,74,90,170) if k==0 else (176,130,70,210)); d.arc((x+4,4,x+35,35),190,300,fill=(220,220,208,110))
guardar(H,'boton.png')
im=lienzo(64,64); d=ImageDraw.Draw(im); d.ellipse((0,0,63,63),fill=(26,23,32,110)); d.ellipse((3,3,60,60),fill=(74,74,90,80)); guardar(im,'joystick_base.png')
im=lienzo(26,26); d=ImageDraw.Draw(im); d.ellipse((0,0,25,25),fill=(26,23,32,200)); d.ellipse((2,2,23,23),fill=(154,160,168,200)); guardar(im,'joystick_perilla.png')
L=Image.new('RGBA',(128,128),(0,0,0,0)); d=ImageDraw.Draw(L)
for k in range(8):
    r=63-k*7; v=int(255*((k+1)/8)**1.3); d.ellipse((64-r,64-r,63+r,63+r),fill=(v,v,v,255))
guardar(L,'luz.png')
# icono de la app
i=lienzo(16,16); rect(i,0,0,16,16,'sombra'); z=Image.open(os.path.join(A,'caminante.png')).crop((0,0,16,16)); i.alpha_composite(z); 
g=lienzo(24,24); rect(g,0,0,24,24,'sombra'); rect(g,0,17,24,7,'pasto3'); f=Image.open(os.path.join(A,'fogata.png')).crop((0,0,16,16)); g.alpha_composite(f,(4,7))
g.resize((192,192),0).save(os.path.join(A,'icono.png'))
fg=lienzo(36,36); fg.alpha_composite(f,(10,9)); fg.resize((432,432),0).save(os.path.join(A,'icono_frente.png'))
bg=lienzo(36,36); rect(bg,0,0,36,36,'sombra'); rect(bg,0,23,36,13,'pasto3'); bg.resize((432,432),0).save(os.path.join(A,'icono_fondo.png'))

# ================= MAPA fijo (datos/mapa.txt): se puede editar a mano =================
W,HH=64,48; q=random.Random(21)
s=[['.']*W for _ in range(HH)]; o=[[' ']*W for _ in range(HH)]
for x in range(W):
    for y in (22,23,24): s[y][x]='a'
    s[23][x]='-'; s[21][x]=s[25][x]='v'
for y in range(HH):
    for x in (30,31,32): s[y][x]='a'
    s[y][31]='|'
    if not 21<=y<=25: s[y][29]=s[y][33]='v'
for y in range(22,25):
    for x in range(30,33): s[y][x]='a'
for x in (29,33): s[21][x]=s[25][x]='v'
def casa(x,y,w,h,puertas,cosas):
    for j in range(y,y+h):
        for i in range(x,x+w):
            borde = i in(x,x+w-1) or j in (y,y+h-1)
            s[j][i]='#' if borde else '_'
    for i,j in puertas: s[j][i]='_'
    for (i,j),k in cosas.items(): o[y+j][x+i]=k
casa(9,12,10,8,[(13,19),(14,19)],{(1,1):'D',(2,1):'E',(8,1):'M',(8,5):'M',(5,1):'D'})
casa(40,10,11,9,[(45,18),(46,18),(40,14)],{(1,1):'E',(2,1):'E',(9,1):'D',(9,6):'M',(4,1):'M',(1,6):'M'})
casa(12,29,9,8,[(16,29),(20,33)],{(1,6):'D',(2,6):'D',(7,6):'E',(1,1):'M'})
casa(42,30,12,8,[(47,30),(48,30),(42,34)],{(1,6):'E',(10,1):'D',(10,6):'M',(5,6):'E',(6,6):'D'})
for x,y in((20,22),(38,24),(52,22),(8,24),(57,20)): o[y][x]='A'
for x,y in((31,9),(30,38)): o[y][x]='A'
for x,y in((21,20),(28,26),(34,20),(39,26),(50,20),(11,26),(34,36),(28,10)): o[y][x]='B'
for x in range(7,12): o[40][x]='C'
for x in range(44,50): o[41][x]='C'
for x in range(20,25): o[8][x]='C'
def libre(x,y): return s[y][x]=='.' and o[y][x]==' '
def lejos(x,y,n=1): return all(not(0<=x+i<W and 0<=y+j<HH) or (o[y+j][x+i]==' ' and s[y+j][x+i] in '.') for i in range(-n,n+1) for j in range(-n,n+1))
# claro central libre para la base, alrededor de (25,30) y (36,15)
def claro(x,y): return (22<=x<=28 and 27<=y<=35)
k=0
while k<95:
    x,y=q.randrange(1,W-1),q.randrange(2,HH-1)
    peso=1 if (x<7 or x>56 or y<8 or y>39) else .35
    if q.random()<peso and libre(x,y) and lejos(x,y) and not claro(x,y): o[y][x]='T'; k+=1
k=0
while k<26:
    x,y=q.randrange(2,W-2),q.randrange(2,HH-2)
    if libre(x,y) and lejos(x,y) and not claro(x,y): o[y][x]='F'; k+=1
for _ in range(9):
    x,y=q.randrange(2,W-5),q.randrange(2,HH-4)
    for j in range(3):
        for i in range(4):
            if s[y+j][x+i]=='.' and q.random()<.8: s[y+j][x+i]=':'
with open(os.path.join(R,'datos','mapa.txt'),'w') as f:
    f.write('\n'.join(''.join(l) for l in s)+'\n=\n'+'\n'.join(''.join(l).replace(' ','·') for l in o)+'\n')
