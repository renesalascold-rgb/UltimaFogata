#!/usr/bin/env python3
"""Genera los sprites provisionales (el mapa sale de generar_mapa.py). Uso: python3 herramientas/generar_arte.py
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

# ---------- suelo.png: 16 columnas x 4 filas. Las posiciones se usan en scripts/mapa.gd
P.update(bos1='#3d5733',bos2='#34492d',bos3='#4a6639',agua1='#2f5568',agua2='#3a667a',agua3='#5c8c9a',orilla='#8a7a58',
 adoq1='#7d7468',adoq2='#8f8577',adoq3='#665e54',azul1='#b4bab4',azul2='#a2a9a5',cem1='#6d6a66',cem2='#787570',ara1='#5d4632',ara2='#6e553c',trigo1='#c9a24a',trigo2='#a8812f',
 lad1='#8f5040',lad2='#a56450',lad3='#673a30',bla1='#b9b4a4',bla2='#cbc7b8',bla3='#8a8678',ver1='#5f7a66',ver2='#6f8c75',ver3='#48604f',lam1='#6b7a86',lam2='#8593a0',lam3='#4f5b66',
 gra1='#8a3f34',gra2='#9c4d3f',gra3='#652d27',pie1='#7f7c78',pie2='#94918c',pie3='#5b5956',vid1='#4d7488',vid2='#86acba',
 tej1='#8a4a38',tej2='#a35c44',tej3='#6b372b',piz1='#4e5560',piz2='#5f6773',piz3='#3b4049',azt1='#3f5f7c',azt2='#517596',azt3='#304a62',lat1='#7a8288',lat2='#8f989e',lat3='#5d646a',blt1='#a8a89e',blt2='#bcbcb2',blt3='#85857c')
rnd=random.Random(7); S=lienzo(16*16,16*4)
def ruido(cx,cy,base,otros,n):
    rect(S,16*cx,16*cy,16,16,base)
    for _ in range(n): px(S,rnd.choice(otros),(16*cx+rnd.randrange(16),16*cy+rnd.randrange(16)))
def mata(x,y,c1,c2): px(S,c1,(x,y),(x+1,y-1),(x+2,y)); px(S,c2,(x+1,y))
for k in range(4):
    ruido(k,0,'pasto1',['pasto2','pasto3'],12)
    for _ in range([1,3,4,2][k]): mata(16*k+rnd.randrange(1,13),rnd.randrange(2,14),'pasto2','pasto3')
ruido(4,0,'tierra1',['tierra2','tierra2','mad2'],22)
for k in (5,6,7): ruido(k,0,'asf1',['asf2'],16)
rect(S,96+3,7,10,2,'linea'); rect(S,112+7,3,2,10,'linea')
rect(S,128,0,16,16,'piso1')
for j in (3,7,11,15): rect(S,128,j,16,1,'piso2')
px(S,'piso2',(133,0),(133,1),(133,2),(140,4),(140,5),(140,6),(131,8),(131,9),(131,10),(138,12),(138,13),(138,14))
ruido(9,0,'gris2',['gris3','gris1'],6); rect(S,144,15,16,1,'gris1'); rect(S,159,0,1,16,'gris1')
rect(S,160,0,16,16,'adoq1')     # adoquin
for j in range(4):
    rect(S,160,j*4+3,16,1,'adoq3')
    for i in range(3): rect(S,160+((i*6+j*3)%16),j*4,1,3,'adoq3'); px(S,'adoq2',(160+((i*6+j*3+2)%16),j*4))
for j in range(2):              # azulejo
    for i in range(2): rect(S,176+i*8,j*8,8,8,'azul1' if (i+j)%2 else 'azul2')
rect(S,176,7,16,1,'gris3'); rect(S,183,0,1,16,'gris3')
ruido(12,0,'cem1',['cem2'],14); px(S,'sombra',(196,9),(197,10),(198,10),(199,11))
for k in (13,14):
    ruido(k,0,'bos1',['bos2','bos3','mad1'],22); mata(16*k+3+k%3*3,9,'bos3','bos2'); mata(16*k+9,4,'bos3','bos2')
ruido(15,0,'ara1',['ara2'],8)
for j in (2,6,10,14): rect(S,240,j,16,1,'mad0'); rect(S,240,j+1,16,1,'ara2')
# fila 1: frentes de pared (liso, ventana) por estilo, tope, puente, cruce, baranda
ESTILOS=['ladrillo','blanco','verde','lamina','granero','piedra']
TONOS=dict(ladrillo='lad',blanco='bla',verde='ver',lamina='lam',granero='gra',piedra='pie')
for n,e in enumerate(ESTILOS):
    t=TONOS[e]
    for v in range(2):
        x=32*n+16*v; rect(S,x,16,16,16,t+'1'); 
        if e in('ladrillo','piedra'):
            for j,o in((4,0),(8,4),(12,0)):
                rect(S,x,16+j,16,1,t+'3')
                for i in range(o+3,16,8): rect(S,x+i,16+j-3,1,3,t+'3')
            rect(S,x+2,18,2,1,t+'2'); rect(S,x+9,22,3,1,t+'2')
        elif e=='blanco': rect(S,x,17,16,4,t+'2'); rect(S,x,28,16,1,t+'3')
        else:
            for i in range(0,16,4): rect(S,x+i,16,1,16,t+'3'); rect(S,x+i+1,16,1,16,t+'2')
        rect(S,x,16,16,1,'sombra'); rect(S,x,30,16,2,t+'3')
        if v:
            rect(S,x+3,19,10,8,'sombra'); rect(S,x+4,20,8,6,'vid1'); rect(S,x+7,20,1,6,'sombra'); px(S,'vid2',(x+4,20),(x+5,20),(x+4,21),(x+8,20),(x+9,20),(x+8,21)); rect(S,x+3,27,10,1,t+'2')
            if e in('granero','verde'): rect(S,x+3,22,10,1,'mad2')
x=192; rect(S,x,16,16,16,'techo'); rect(S,x,16,16,1,'sombra'); rect(S,x+1,18,14,12,'sombra'); rect(S,x+2,19,12,10,'techo')
x=208; rect(S,x,16,16,16,'mad2')                                  # puente de madera
for i in range(0,16,4): rect(S,x+i,16,1,16,'mad0'); rect(S,x+i+1,16,1,16,'mad3')
px(S,'metal1',(x+2,18),(x+10,18),(x+2,29),(x+10,29))
ruido(14,1,'asf1',['asf2'],10)                                    # cruce
for i in range(1,16,5): rect(S,224,16+i,16,3,'gris3')
ruido(15,1,'asf1',['asf2'],16); px(S,'sombra',(243,20),(244,21),(245,21),(246,22),(247,23),(247,24),(248,25),(250,25))
# fila 2: agua animada (4 cuadros) y detalles planos: pasto alto, flores, grieta, mancha, nenufar, papeles
for k in range(4):
    x=16*k; rect(S,x,32,16,16,'agua1')
    for (i,j,l) in ((2,3,5),(10,7,4),(5,12,5),(12,14,3)): rect(S,x+(i+k*2)%16,32+j,min(l,16-(i+k*2)%16),1,'agua2')
    px(S,'agua3',(x+(4+k*2)%16,35),(x+(11+k*2)%16,39))
def det(k): return 16*k,32
x,y=det(4)
for i,h in((3,5),(5,8),(7,6),(9,9),(11,5)): rect(S,x+i,y+14-h,1,h,'pasto2' if i%4==1 else 'hoja3')
x,y=det(5)
for i,j,cl in((3,5,'blanco'),(10,3,'linea'),(6,11,'rojo'),(12,10,'blanco')): px(S,cl,(x+i,y+j),(x+i+1,y+j)); px(S,'hoja2',(x+i,y+j+1))
x,y=det(6); px(S,'sombra',(x+3,y+4),(x+4,y+5),(x+5,y+5),(x+6,y+6),(x+7,y+7),(x+7,y+8),(x+8,y+9),(x+10,y+9),(x+11,y+10),(x+6,y+9),(x+5,y+10))
x,y=det(7); rect(S,x+5,y+6,6,4,'sangre2'); rect(S,x+4,y+7,8,2,'sangre2'); px(S,'sangre2',(x+2,y+5),(x+13,y+11),(x+12,y+4)); 
x,y=det(8); rect(S,x+4,y+5,6,5,'hoja2'); rect(S,x+3,y+6,8,3,'hoja2'); px(S,'hoja3',(x+5,y+6),(x+6,y+6)); px(S,'agua1',(x+8,y+5),(x+8,y+6)); px(S,'blanco',(x+7,y+7))
guardar(S,'suelo.png')

# ---------- bordes.png: pasto que invade la casilla (fila 0) y orilla del río (fila 1). Columna = vecinos N1 E2 S4 O8
B=lienzo(256,32); rb=random.Random(5)
for m in range(16):
    for f,(c1,c2) in enumerate((('pasto1','pasto3'),('orilla','tierra1'))):
        for lado in range(4):
            if not m>>lado&1: continue
            for i in range(16):
                h=rb.choice([1,2,2,3] if f==0 else [2,2,3])
                for d in range(h):
                    u,v=[(i,d),(15-d,i),(i,15-d),(d,i)][lado]
                    px(B,c2 if d==h-1 else c1,(16*m+u,16*f+v))
guardar(B,'bordes.png')

# ---------- techos.png: por estilo, 3x3 piezas (orillas y centro)
TECHOS=['teja','pizarra','azul','lamina','blanco']; TT=dict(teja='tej',pizarra='piz',azul='azt',lamina='lat',blanco='blt')
Z=lienzo(48*len(TECHOS),48)
for n,e in enumerate(TECHOS):
    t=TT[e]; x=48*n; rect(Z,x,0,48,48,t+'1')
    if e in('teja','azul','pizarra'):
        for j in range(0,48,4):
            rect(Z,x,j+3,48,1,t+'3')
            for i in range(0,48,6): rect(Z,x+(i+(j//4%2)*3)%48,j,1,3,t+'3'); px(Z,t+'2',(x+(i+(j//4%2)*3+2)%48,j))
    elif e=='lamina':
        for i in range(0,48,4): rect(Z,x+i,0,1,48,t+'3'); rect(Z,x+i+1,0,1,48,t+'2')
    else:
        rect(Z,x,0,48,48,t+'1')
        for j in range(0,48,16): rect(Z,x,j+15,48,1,t+'3'); rect(Z,x+j+15,0,1,48,t+'3')
    rect(Z,x,0,48,2,t+'2'); rect(Z,x,0,1,48,'sombra'); rect(Z,x+47,0,1,48,'sombra'); rect(Z,x,0,48,1,'sombra'); rect(Z,x,45,48,2,t+'3'); rect(Z,x,47,48,1,'sombra'); rect(Z,x+1,1,1,46,t+'2')
guardar(Z,'techos.png')

# ---------- adornos con volumen
def adorno(n,w,h,f): i=lienzo(w,h); f(i); contorno(i); guardar(i,'adorno_'+n+'.png')
adorno('farola',16,32,lambda i:(rect(i,7,8,2,22,'gris1'),rect(i,5,29,6,2,'gris1'),rect(i,4,3,8,5,'gris2'),rect(i,5,5,6,3,'fuego1'),rect(i,6,2,4,1,'gris1')))
adorno('banca',16,16,lambda i:(rect(i,1,5,14,3,'mad3'),rect(i,1,9,14,3,'mad2'),rect(i,2,12,2,3,'gris1'),rect(i,12,12,2,3,'gris1')))
adorno('maceta',16,16,lambda i:(rect(i,4,10,8,5,'tej1'),rect(i,3,9,10,2,'tej2'),rect(i,4,3,8,6,'hoja2'),px(i,'sangre',(5,4),(9,5),(7,7)),px(i,'hoja3',(6,3),(10,4))))
def fuente(i):
    d=ImageDraw.Draw(i); d.ellipse((1,6,30,30),fill=c('pie1')); d.ellipse((3,8,28,27),fill=c('pie3')); d.ellipse((4,9,27,26),fill=c('agua1')); d.ellipse((11,11,20,19),fill=c('pie2')); rect(i,14,4,4,10,'pie1'); rect(i,12,3,8,2,'pie2'); px(i,'agua3',(7,15),(8,15),(22,20),(23,20),(10,22),(19,23))
adorno('fuente',32,32,fuente)
adorno('lapida',16,16,lambda i:(rect(i,4,4,8,10,'pie1'),rect(i,5,3,6,1,'pie1'),rect(i,5,4,1,9,'pie2'),rect(i,6,7,4,1,'pie3'),rect(i,6,9,4,1,'pie3'),rect(i,3,14,10,1,'tierra1')))
adorno('cruz',16,16,lambda i:(rect(i,7,2,2,12,'pie1'),rect(i,4,5,8,2,'pie1'),rect(i,7,2,1,11,'pie2'),rect(i,4,14,8,1,'tierra1')))
adorno('barril',16,16,lambda i:(rect(i,4,3,8,12,'rojo'),rect(i,5,3,1,12,'tej2'),rect(i,4,6,8,1,'lad3'),rect(i,4,11,8,1,'lad3'),rect(i,4,2,8,2,'gris1')))
adorno('paca',16,16,lambda i:(rect(i,1,4,14,10,'trigo1'),rect(i,1,11,14,3,'trigo2'),rect(i,4,4,1,10,'mad1'),rect(i,11,4,1,10,'mad1'),px(i,'trigo2',(7,6),(8,8),(6,9),(13,7))))
adorno('roca',16,16,lambda i:(rect(i,3,7,10,7,'pie1'),rect(i,5,5,6,3,'pie1'),rect(i,5,6,4,2,'pie2'),rect(i,4,12,9,2,'pie3')))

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

def pino(i):
    rect(i,11,26,3,5,'mad1')
    for y0,w in((4,4),(9,7),(14,9),(19,11)):
        for d in range(7): l=max(1,w*(d+2)//8); rect(i,12-l,y0+d,l*2,1,'hoja1' if d>4 else 'hoja2'); px(i,'hoja3',(12-l,y0+d))
def tocon2(i): rect(i,10,26,5,5,'mad1'); rect(i,10,25,5,2,'mad3')
par('pino.png',24,32,pino,tocon2)
def seco(i):
    rect(i,10,12,4,19,'mad1'); rect(i,11,12,1,18,'mad2')
    for p in ((9,13),(8,12),(7,11),(6,10),(5,10),(14,15),(15,14),(16,13),(17,12),(18,10),(12,9),(12,8),(13,6),(11,11),(8,9),(7,7),(17,9)): rect(i,p[0],p[1],2,2,'mad1')
par('arbol_seco.png',24,32,seco,tocon2)
def lena(l):
    def f(i):
        for x,y in (((2,10),(7,10),(4,6),(9,6),(6,2)) if l else ((3,11),)): rect(i,x,y,5,4,'mad2'); rect(i,x+1,y+1,3,2,'mad3'); px(i,'mad1',(x+2,y+1))
    return f
par('lena.png',16,16,lena(1),lena(0))
def anaquel(l):
    def f(i):
        rect(i,0,1,16,14,'gris3'); rect(i,1,2,14,4,'sombra'); rect(i,1,7,14,4,'sombra'); rect(i,0,12,16,2,'gris2')
        if l:
            for n in range(5): rect(i,1+n*3,3,2,3,['rojo','fuego1','blanco','pasto2','azul'][n]); rect(i,1+n*3,8,2,3,['blanco','rojo','azul','fuego2','blanco'][n])
    return f
par('anaquel.png',16,16,anaquel(1),anaquel(0))
def casillero(l):
    def f(i):
        rect(i,2,1,12,14,'metal1'); rect(i,2,1,12,1,'metal2')
        for x in (3,8): 
            if l: rect(i,x,3,4,11,'lam2'); rect(i,x+1,4,2,1,'gris1'); px(i,'fuego1',(x+3,8))
            else: rect(i,x,3,4,11,'negro')
    return f
par('casillero.png',16,16,casillero(1),casillero(0))
def bomba(l):
    def f(i):
        rect(i,3,5,9,18,'rojo'); rect(i,3,5,2,18,'tej2'); rect(i,2,22,11,2,'gris1'); rect(i,5,8,5,4,'blanco' if l else 'negro'); rect(i,4,3,7,2,'blanco')
        if l: rect(i,12,10,1,8,'negro'); rect(i,12,9,2,2,'gris1')
        else: rect(i,5,14,5,6,'negro'); px(i,'gris2',(6,15),(8,18))
    return f
par('bomba.png',16,24,bomba(1),bomba(0))
def tractor(l):
    def f(i):
        rect(i,4,8,14,8,'pasto1' if l else 'pasto3'); rect(i,17,3,9,13,'pasto1' if l else 'pasto3'); rect(i,18,4,6,5,'vid1' if l else 'negro'); rect(i,6,4,2,4,'gris1'); d=ImageDraw.Draw(i); d.ellipse((18,10,29,21),fill=c('negro')); d.ellipse((21,13,26,18),fill=c('linea')); d.ellipse((3,14,10,21),fill=c('negro')); px(i,'linea',(6,17),(7,17)); px(i,'fuego1' if l else 'sombra',(4,10))
    return f
par('tractor.png',32,22,tractor(1),tractor(0))
def trigo(l):
    def f(i):
        for n,x in enumerate(range(0,16,2)):
            y=[3,5,2,4,6,3,5,4][n]
            if l: rect(i,x,y+3,1,13-y,'trigo2'); rect(i,x,y,2,4,'trigo1'); px(i,'fuego1',(x,y+1))
            else: rect(i,x,13,1,3,'trigo2')
    return f
H=lienzo(32,16)
for k,f in enumerate((trigo(1),trigo(0))): i=lienzo(16,16); f(i); H.paste(i,(16*k,0))
guardar(H,'trigo.png')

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
N=['madera','chatarra','comida','vida','hambre','golpe','mano','martillo','reparar','sol','luna','candado','pausa','demoler','cerrar','calavera','mapa','fogata','estrella','meteoro']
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
ic('mapa',lambda i:(rect(i,1,2,10,8,'tierra2'),rect(i,4,2,1,8,'mad2'),rect(i,8,2,1,8,'mad2'),rect(i,2,4,2,2,'hoja3'),rect(i,5,6,3,1,'agua3'),px(i,'sangre',(9,7),(10,8),(10,6),(9,5))))
ic('fogata',lambda i:(rect(i,3,9,6,1,'mad2'),rect(i,4,5,4,4,'fuego3'),rect(i,5,3,2,5,'fuego2'),rect(i,5,6,2,2,'fuego1')))
ic('estrella',lambda i:(rect(i,5,1,2,10,'fuego1'),rect(i,1,5,10,2,'fuego1'),rect(i,3,3,6,6,'fuego1'),rect(i,5,5,2,2,'blanco')))
ic('meteoro',lambda i:(rect(i,2,5,5,5,'gris2'),rect(i,3,6,2,2,'blanco'),px(i,'fuego1',(7,4),(8,3),(9,2)),px(i,'fuego2',(6,3),(7,2),(8,5),(9,4),(10,1))))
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
# ---------- armas: 22x11, apuntan a la derecha, el mango va a la izquierda
P.update(acero1='#8f99a6',acero2='#c6ced6',acero3='#555d69',fue1='#ffd75a',fue2='#f07a24',fue3='#b8321c',hie1='#dff6ff',hie2='#8fd0ee',hie3='#4a86b8',tru1='#fff7a8',tru2='#b9a0ff',tru3='#6a4fc0',san1='#ff6a78',san2='#c01f36',san3='#6e1024',
 cer1='#e6e4ee',cer2='#b3b0c4',cer3='#6d6a86',vio1='#d6a6ff',vio2='#9a55e8',cia1='#a8fff2',cia2='#3fd0c4',neg2='#2c2838',ros1='#ff9ad8')
def arma(n,f):
    i=lienzo(22,11); f(i); contorno(i); guardar(i,'arma_'+n+'.png')
arma('revolver',lambda i:(rect(i,3,4,3,5,'mad2'),rect(i,5,3,5,4,'acero3'),rect(i,6,4,3,2,'acero1'),rect(i,10,3,7,2,'acero1'),rect(i,10,3,7,1,'acero2'),rect(i,7,7,2,1,'acero3')))
arma('escopeta',lambda i:(rect(i,1,5,5,3,'mad2'),rect(i,1,5,4,1,'mad3'),rect(i,6,4,4,3,'acero3'),rect(i,10,3,10,2,'acero1'),rect(i,10,3,10,1,'acero2'),rect(i,11,5,5,2,'mad2')))
arma('metralleta',lambda i:(rect(i,2,4,10,3,'acero3'),rect(i,3,4,8,1,'acero1'),rect(i,4,7,2,3,'mad2'),rect(i,8,7,2,3,'acero1'),rect(i,12,4,6,1,'acero1'),rect(i,1,4,1,3,'acero3')))
arma('rifle',lambda i:(rect(i,1,5,6,2,'mad2'),rect(i,1,6,3,2,'mad2'),rect(i,7,4,5,2,'mad3'),rect(i,7,3,14,1,'acero2'),rect(i,12,4,8,1,'acero3'),rect(i,8,1,5,2,'neg2'),px(i,'hie2',(12,1))))
arma('bengalas',lambda i:(rect(i,3,5,3,4,'mad1'),rect(i,5,3,9,4,'fue2'),rect(i,5,3,9,1,'fue1'),rect(i,14,2,2,6,'fue3'),px(i,'blanco',(8,5),(10,5))))
arma('machete',lambda i:(rect(i,1,5,5,2,'mad2'),rect(i,6,4,11,3,'acero1'),rect(i,6,4,13,1,'acero2'),rect(i,14,5,4,1,'acero1'),px(i,'tej1',(9,6),(13,5))))
def espada(a,b,d,gema):
    def f(i):
        rect(i,1,5,4,1,'neg2'); rect(i,5,3,1,5,d); px(i,gema,(5,5),(0,5)); rect(i,6,4,13,3,b); rect(i,6,5,14,1,a); px(i,d,(8,4),(12,6),(16,4))
    return f
arma('brasas',espada('fue1','fue2','fue3','fue1')); arma('escarcha',espada('hie1','hie2','hie3','hie1')); arma('trueno',espada('tru1','tru2','tru3','tru1'))
arma('carmesi',lambda i:(rect(i,1,6,5,1,'neg2'),rect(i,6,4,1,4,'san3'),rect(i,7,5,9,2,'san2'),rect(i,7,5,8,1,'san1'),rect(i,14,3,5,2,'san2'),rect(i,15,3,5,1,'san1')))
arma('cometa',lambda i:(rect(i,3,5,3,4,'cer3'),rect(i,4,2,8,4,'cer1'),rect(i,4,5,8,1,'cer2'),rect(i,6,3,4,2,'vio2'),px(i,'vio1',(6,3),(7,3)),rect(i,12,3,3,2,'cer2'),rect(i,15,1,1,6,'cer1'),rect(i,17,2,1,4,'cer1'),px(i,'vio1',(16,4),(18,4),(19,4)),rect(i,3,1,2,2,'cia2')))
arma('aurora',lambda i:(rect(i,4,6,2,4,'cer3'),rect(i,1,3,17,3,'cer1'),rect(i,1,5,17,1,'cer2'),rect(i,5,3,2,1,'cia1'),rect(i,8,3,2,1,'vio1'),rect(i,11,3,2,1,'ros1'),rect(i,10,6,2,2,'cer3'),rect(i,18,3,2,3,'cia2'),px(i,'cia1',(19,4))))
arma('singularidad',lambda i:(rect(i,2,3,6,6,'neg2'),rect(i,3,4,4,1,'cer3'),rect(i,8,2,8,8,'cer3'),rect(i,9,3,6,6,'negro'),px(i,'vio2',(10,4),(13,4),(10,7),(13,7)),rect(i,11,5,2,2,'vio1'),rect(i,16,3,3,1,'cer1'),rect(i,16,8,3,1,'cer1')))

# ---------- escondites: cerrado y abierto
def caja(v):
    def f(i):
        rect(i,2,5,12,9,'mad3'); rect(i,2,9,12,1,'mad1'); rect(i,2,5,1,9,'mad2'); rect(i,13,5,1,9,'mad2')
        if v: rect(i,3,5,10,3,'negro'); rect(i,1,3,9,2,'mad2')
        else: rect(i,2,5,12,1,'mad2'); [px(i,'mad1',(4+k,6+k//2)) for k in range(8)]
    return f
par('escondite_caja.png',16,16,caja(0),caja(1))
def maleta(v):
    def f(i):
        rect(i,2,7,12,7,'azt1'); rect(i,2,7,12,1,'azt2'); rect(i,6,5,4,1,'gris1'); rect(i,6,5,1,2,'gris1'); rect(i,9,5,1,2,'gris1'); rect(i,4,7,1,7,'mad2'); rect(i,11,7,1,7,'mad2')
        if v: rect(i,3,8,10,3,'negro'); rect(i,2,3,12,3,'azt3')
    return f
par('escondite_maleta.png',16,16,maleta(0),maleta(1))
def baul(v):
    def f(i):
        rect(i,1,8,14,6,'mad2'); rect(i,1,8,14,1,'fue1'); rect(i,1,13,14,1,'mad1')
        if v: rect(i,2,8,12,2,'negro'); rect(i,1,2,14,4,'mad1'); rect(i,1,5,14,1,'fue1')
        else: rect(i,1,4,14,4,'mad3'); rect(i,2,3,12,1,'mad3'); rect(i,7,7,2,3,'fue1')
    return f
par('escondite_baul.png',16,16,baul(0),baul(1))
def monticulo(v):
    def f(i):
        if v: rect(i,2,9,12,5,'tierra1'); rect(i,4,10,8,3,'negro'); rect(i,11,8,4,3,'tierra2')
        else: rect(i,2,11,12,3,'tierra1'); rect(i,4,9,8,2,'tierra1'); rect(i,5,9,4,1,'tierra2'); px(i,'mad1',(6,11),(10,12)); px(i,'pasto2',(3,10),(12,10))
    return f
par('escondite_monticulo.png',16,16,monticulo(0),monticulo(1))
def crater(v):
    def f(i):
        d=ImageDraw.Draw(i); d.ellipse((1,6,30,22),fill=c('tierra1')); d.ellipse((3,8,28,21),fill=c('mad0')); d.ellipse((6,10,25,20),fill=c('negro'))
        if not v: d.ellipse((10,6,21,17),fill=c('cer3')); d.ellipse((11,7,18,13),fill=c('gris2')); px(i,'vio1',(13,9),(17,12),(14,14),(19,9)); px(i,'cia1',(16,8),(12,13))
        px(i,'fue2',(4,12),(27,15),(8,20),(22,21))
    return f
par('escondite_crater.png',32,24,crater(0),crater(1))
def carrito(v):
    def f(i):
        rect(i,3,14,18,7,'ver1'); rect(i,3,14,18,1,'ver2'); rect(i,1,3,22,3,'blanco'); [rect(i,1+k*6,3,3,3,'rojo') for k in range(4)]; rect(i,3,6,1,8,'gris2'); rect(i,20,6,1,8,'gris2')
        for k,cl in enumerate(('san2','blanco','fue2')): rect(i,5+k*5,9,4,5,cl); rect(i,5+k*5,9,4,1,'hie1')
        rect(i,5,20,4,3,'negro'); rect(i,15,20,4,3,'negro'); px(i,'gris3',(6,21),(16,21))
    return f
par('escondite_carrito.png',24,24,carrito(0),carrito(1))

# ---------- mascotas: 4 cuadros de 16x16 (caminar A, caminar B, poder, despedida), miran a la derecha
P.update(gat1='#e88a3a',gat2='#c4682a',gat3='#f8e6cc',per1='#9a6a44',per2='#6e482e',per3='#e6c8a0',gal1='#f4f0e6',gal2='#cfc8b8',pico='#f2a030',ajo1='#f6a6c0',ajo2='#e07aa0',ajo3='#c83a78',
 bur1='#8d8a92',bur2='#6a6772',bur3='#d8d2cc',pal1='#9aa2b0',pal2='#6c7484',pal3='#4a9a7a',tor1='#5a9a4a',tor2='#3f7436',tor3='#b8d07a',tor4='#8ab868')
def mascota(n,f):
    H=lienzo(64,16)
    for k in range(4): i=lienzo(16,16); f(i,k); contorno(i); H.paste(i,(16*k,0))
    guardar(H,'mascota_'+n+'.png')
def patas(i,k,y,xs,col,h=3):
    for q,x in enumerate(xs): rect(i,x+((1 if q%2 else -1) if k==1 else 0),y,2,h,col)
def gato(i,k):
    patas(i,k,11,(3,6,9),'gat2'); rect(i,2,7,9,5,'gat1'); rect(i,4,7,1,3,'gat2'); rect(i,7,7,1,3,'gat2'); rect(i,1,3 if k!=1 else 4,1,5,'gat1'); px(i,'gat3',(1,3 if k!=1 else 4))
    rect(i,8,4,7,6,'gat1'); px(i,'gat1',(8,3),(9,3),(13,3),(14,3),(8,2),(14,2)); rect(i,10,8,4,2,'gat3'); px(i,'ajo2',(12,8)); px(i,'gat2',(11,4),(11,5))
    e='sangre' if k==2 else 'tor3'
    if k==3: rect(i,9,6,2,1,'negro'); rect(i,13,6,2,1,'negro'); px(i,'sangre',(9,8),(14,8))
    else: px(i,e,(10,6),(13,6)); px(i,'blanco' if k==2 else 'negro',(10,7) if k!=2 else (10,5),(13,7) if k!=2 else (13,5))
mascota('gato',gato)
def perro(i,k):
    patas(i,k,11,(3,5,9),'per2'); rect(i,2,7,10,5,'per1'); rect(i,1,4 if k!=1 else 5,1,4,'per1'); px(i,'per1',(0,3 if k!=1 else 4)); rect(i,5,9,4,3,'per3')
    rect(i,8,3,6,6,'per1'); rect(i,12,6,4,3,'per3'); px(i,'negro',(15,6),(12,5)); rect(i,8,3,2,5,'per2')
    if k==2: rect(i,12,8,4,2,'sangre'); rect(i,12,10,3,1,'per3')
    else: px(i,'sangre',(13,9),(13,10))
mascota('perro',perro)
def gallina(i,k):
    b=1 if k==2 else 0
    rect(i,6,13,1,2,'pico'); rect(i,9,13,1,2,'pico'); px(i,'pico',(7 if k==1 else 5,15),(10 if k!=1 else 8,15))
    rect(i,3,7+b,9,6-b,'gal1'); rect(i,2,5+b,3,5,'gal1'); px(i,'gal2',(2,5+b),(3,11),(5,12)); rect(i,9,3+b,5,6,'gal1'); rect(i,10,1+b,3,2,'sangre'); px(i,'pico',(14,5+b),(15,5+b),(14,6+b)); px(i,'sangre',(13,7+b),(13,8+b)); px(i,'negro',(12,4+b))
    if k==3: rect(i,0,6,5,2,'gal1'); rect(i,5,4,3,3,'gal1'); px(i,'negro',(11,4))
    else: rect(i,5,8+b,4,3,'gal2')
mascota('gallina',gallina)
def ajolote(i,k):
    rect(i,1,10,9,3,'ajo1'); rect(i,0,9 if k!=1 else 11,2,2,'ajo2'); rect(i,7,6,8,7,'ajo1'); patas(i,k,13,(4,8),'ajo2',2)
    for x,y in((6,4),(5,6),(5,8)): rect(i,x,y,2,1,'ajo3'); px(i,'ajo2',(x-1,y-1))
    px(i,'ajo3',(9,4),(12,4),(10,5),(13,5)); px(i,'negro',(9,8),(13,8)); rect(i,10,10,3,1,'negro'); px(i,'ajo2',(8,10),(14,10))
    if k==2: px(i,'agua3',(14,2),(12,1),(3,5)); rect(i,10,10,3,2,'negro')
    if k==3: rect(i,8,8,2,1,'negro'); rect(i,13,8,2,1,'negro')
mascota('ajolote',ajolote)
def burro(i,k):
    patas(i,k,11,(3,5,10),'bur2',4); rect(i,2,7,10,5,'bur1'); rect(i,1,7,1,5,'bur2'); rect(i,9,3,5,6,'bur1'); rect(i,12,6,4,3,'bur3'); px(i,'negro',(15,7)); rect(i,9,0,2,4,'bur1'); rect(i,12,0,2,4,'bur1'); px(i,'ajo1',(10,1),(13,1)); rect(i,8,3,1,5,'negro'); rect(i,4,10,5,2,'bur3')
    if k==3: rect(i,11,4,5,2,'negro'); px(i,'hie2',(12,4),(14,4))
    else: px(i,'negro',(12,5))
    if k==2: rect(i,0,12,4,2,'bur2'); rect(i,12,8,3,1,'sangre')
mascota('burro',burro)
def paloma(i,k):
    rect(i,7,13,1,2,'ajo2'); rect(i,9,13,1,2,'ajo2'); rect(i,3,8,9,5,'pal1'); rect(i,1,10,3,2,'pal2'); rect(i,9,4,4,5,'pal1'); rect(i,9,7,4,2,'pal3'); px(i,'ajo3',(10,8),(12,8)); px(i,'pico',(13,5),(14,6)); px(i,'sangre',(11,5))
    if k>=2: rect(i,3,3 if k==2 else 11,5,5 if k==2 else 4,'pal2'); rect(i,4,4 if k==2 else 11,3,3,'pal1')
    else: rect(i,4,9,5,2,'pal2')
mascota('paloma',paloma)
def tortuga(i,k):
    patas(i,k,12,(3,8),'tor4',2); rect(i,3,6,8,6,'tor1'); rect(i,2,8,10,4,'tor1'); rect(i,4,5,6,1,'tor1'); rect(i,2,11,10,1,'tor3'); px(i,'tor2',(4,7),(7,7),(5,8),(8,8),(4,9),(9,9),(6,10),(6,6)); rect(i,11,7,4,4,'tor4'); px(i,'tor4',(1,11))
    if k==3: rect(i,11,5,5,3,'sangre'); rect(i,12,8,4,1,'hie2'); px(i,'blanco',(12,5))
    elif k==2: rect(i,12,8,2,1,'negro'); px(i,'blanco',(13,3),(15,2))
    else: px(i,'negro',(13,8))
mascota('tortuga',tortuga)
def cajam(v):
    def f(i):
        rect(i,1,5,14,10,'mad3'); rect(i,1,5,14,2,'mad2'); rect(i,6,3,4,2,'mad1'); rect(i,1,14,14,1,'mad2')
        for x in (3,7,11): rect(i,x,9,2,2,'negro')
        if v: px(i,'fue1',(4,9),(8,9))
    return f
par('escondite_mascota.png',16,16,cajam(0),cajam(1))
i=lienzo(8,8); rect(i,2,1,4,6,'gal1'); rect(i,1,3,6,3,'gal1'); px(i,'blanco',(3,2)); guardar(contorno(i),'huevo.png')
i=lienzo(32,16); d=ImageDraw.Draw(i); d.ellipse((1,6,30,14),fill=c('metal1')); d.ellipse((9,0,22,11),fill=c('cia2')); d.ellipse((11,1,17,6),fill=c('cia1')); rect(i,1,9,30,2,'metal2'); [px(i,'fue1',(x,12),(x+1,12)) for x in (6,12,18,24)]; guardar(contorno(i),'ovni.png')
i=lienzo(10,10); d=ImageDraw.Draw(i); d.ellipse((1,2,6,8),fill=c('tor3')); d.ellipse((3,1,8,6),fill=c('limon' if 'limon' in P else 'tor3')); d.ellipse((4,4,9,9),fill=c('tor4')); px(i,'blanco',(4,3)); guardar(i,'nube_pedo.png')
i=lienzo(10,8); rect(i,3,2,4,5,'blanco'); rect(i,1,4,8,2,'blanco'); px(i,'blanco',(0,2),(9,1),(2,7),(8,7)); px(i,'tor4',(4,4),(5,4)); guardar(i,'plasta.png')

# ---------- vasos de agua fresca 12x12
for n,(a,b) in dict(jamaica=('#b8203c','#e0506a'),horchata=('#e8dcc0','#fff6e0'),tamarindo=('#8a5228','#b87840'),limon=('#8fc850','#c6ec90'),tepache=('#e0962c','#f6c25a'),cafe=('#4a2c1c','#7a4c30')).items():
    P.update(ag1=a,ag2=b); i=lienzo(12,12)
    rect(i,3,3,6,7,'ag1'); rect(i,3,3,6,1,'ag2'); rect(i,4,4,1,5,'ag2'); rect(i,7,0,1,3,'blanco'); px(i,'blanco',(6,5)); contorno(i); guardar(i,'agua_'+n+'.png')

# icono de la app
i=lienzo(16,16); rect(i,0,0,16,16,'sombra'); z=Image.open(os.path.join(A,'caminante.png')).crop((0,0,16,16)); i.alpha_composite(z); 
g=lienzo(24,24); rect(g,0,0,24,24,'sombra'); rect(g,0,17,24,7,'pasto3'); f=Image.open(os.path.join(A,'fogata.png')).crop((0,0,16,16)); g.alpha_composite(f,(4,7))
g.resize((192,192),0).save(os.path.join(A,'icono.png'))
fg=lienzo(36,36); fg.alpha_composite(f,(10,9)); fg.resize((432,432),0).save(os.path.join(A,'icono_frente.png'))
bg=lienzo(36,36); rect(bg,0,0,36,36,'sombra'); rect(bg,0,23,36,13,'pasto3'); bg.resize((432,432),0).save(os.path.join(A,'icono_fondo.png'))

