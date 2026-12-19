#!/usr/bin/env python3
"""Genera los sprites provisionales (el mapa sale de generar_mapa.py). Uso: python3 herramientas/generar_arte.py
Al reemplazar un PNG por arte propio, conserva su tamaño y acomodo."""
from PIL import Image, ImageDraw
import random, os, colorsys
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
A = os.path.join(R, 'arte')
P = dict(negro='#1a1720', sombra='#2e2a38', gris1='#4a4a5a', gris2='#6f7482', gris3='#9aa0a8', blanco='#dcdcd0',
 pasto1='#4a6a3e', pasto2='#587a48', pasto3='#3b5838', hoja1='#2a4634', hoja2='#3c6339', hoja3='#64904c',
 tierra1='#7a6348', tierra2='#8d7556', asf1='#47465a', asf2='#535268', linea='#b9a760',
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
def _hacia(h,meta,k):
    d=((meta-h+0.5)%1.0)-0.5; return (h+d*min(k,1.0))%1.0
def _oscuro(p):
    # Contorno del color de lo que rodea, muy oscuro y frío: se ve más fino que el negro puro.
    h,s,v=colorsys.rgb_to_hsv(p[0]/255,p[1]/255,p[2]/255)
    r,g,b=colorsys.hsv_to_rgb(_hacia(h,0.74,0.4),min(1.0,s*0.8+0.3),max(0.09,v*0.3))
    return (round(r*255),round(g*255),round(b*255),255)
def _tono(p,dv,meta,k):
    h,s,v=colorsys.rgb_to_hsv(p[0]/255,p[1]/255,p[2]/255)
    r,g,b=colorsys.hsv_to_rgb(_hacia(h,meta,k),s,min(1.0,max(0.0,v+dv))); return (round(r*255),round(g*255),round(b*255),p[3])
def volumen(im):
    # Luz desde arriba: la orilla de arriba se aclara (cálida) y la de abajo se oscurece (fría).
    s=im.copy(); a=s.getchannel('A')
    for y in range(im.height):
        for x in range(im.width):
            if not a.getpixel((x,y)): continue
            arriba=y==0 or not a.getpixel((x,y-1)); abajo=y==im.height-1 or not a.getpixel((x,y+1))
            if arriba and not abajo: im.putpixel((x,y),_tono(s.getpixel((x,y)),0.16,0.12,0.25))
            elif abajo and not arriba: im.putpixel((x,y),_tono(s.getpixel((x,y)),-0.14,0.74,0.25))
    return im
def contorno(im,col=None):
    if not col: volumen(im)
    s=im.copy()
    for y in range(im.height):
        for x in range(im.width):
            if s.getpixel((x,y))[3]==0:
                for dx,dy in((1,0),(-1,0),(0,1),(0,-1)):
                    u,v=x+dx,y+dy
                    if 0<=u<im.width and 0<=v<im.height and s.getpixel((u,v))[3]:
                        im.putpixel((x,y),c(col) if col else _oscuro(s.getpixel((u,v)))); break
    return im
def sombra(im):
    # Sombra en el piso, debajo de lo que toca el suelo. Va horneada en el dibujo: no cuesta nada en el juego.
    a=im.getchannel('A'); bb=a.getbbox()
    if not bb: return im
    pie=bb[3]-1
    xs=[x for x in range(im.width) for y in range(max(0,pie-2),pie+1) if a.getpixel((x,y))]
    rx=max(3.0,(max(xs)-min(xs))/2+1.5); ry=max(1.5,min(rx*0.3,3.0)); cx=(max(xs)+min(xs))/2+0.5; cy=min(pie+0.5,im.height-ry-0.5)
    s=lienzo(im.width,im.height); ImageDraw.Draw(s).ellipse((cx-rx,cy-ry,cx+rx,cy+ry),fill=(20,10,30,90))
    s.alpha_composite(im); return s
_GRADO={}
def _grado(r,g,b):
    # Sombras hacia el morado frío, luces hacia el ámbar de la fogata, algo más de color y contraste.
    h,s,v=colorsys.rgb_to_hsv(r/255,g/255,b/255)
    if s<0.08: h,s=(0.72,max(s,0.07)) if v<0.55 else (0.11,max(s,0.04))
    else:
        if v<0.5: h=_hacia(h,0.72,(0.5-v)*0.5)
        elif v>0.6: h=_hacia(h,0.11,(v-0.6)*0.45)
        s=min(1.0,s*1.2+0.02)
    v=min(1.0,max(0.0,(v-0.5)*1.18+0.52))
    r,g,b=colorsys.hsv_to_rgb(h,s,v); return (round(r*255),round(g*255),round(b*255))
def guardar(im,n):
    if n!='luz.png':  # La luz es una máscara en grises: no se pinta
        p=im.load()
        for y in range(im.height):
            for x in range(im.width):
                r,g,b,a=p[x,y]
                if a:
                    k=(r,g,b)
                    if k not in _GRADO: _GRADO[k]=_grado(r,g,b)
                    p[x,y]=_GRADO[k]+(a,)
    im.save(os.path.join(A,n))

# ---------- personajes: 11 columnas (caminar 4, atacar 3, morir 4) x 3 filas (abajo, arriba, derecha)
def persona(d,pose,i,T,zombie=False,extra=None):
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
    if extra: extra(im,d,pose,i,y)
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
def hoja(nombre,T,z=False,extra=None):
    H=lienzo(16*11,48)
    for d in range(3):
        for i in range(4): H.paste(sombra(persona(d,'cam',i,T,z,extra)),(16*i,16*d))
        for i in range(3): H.paste(sombra(persona(d,'at',i,T,z,extra)),(16*(4+i),16*d))
        base=persona(d,'cam',0,T,z,extra)
        for i in range(4): H.paste(muerto(base,i,T),(16*(7+i),16*d))
    guardar(H,nombre)
hoja('jugador.png',dict(piel='piel',piel2='piel2',pelo='pelo',ropa='camisa',ropa2='camisa2',pant='pant',bota='bota'))
# Compañeros de partida en LAN: misma persona con otra camisa y pelo
for n,(r1,r2,pe) in enumerate((('#b5533c','#8a3b2a','#6b4a2a'),('#4f8a4a','#386636','#1f1a1a'),('#8a5fa8','#67437f','#b08a4a')),2):
    P.update(cam_a=r1,cam_b=r2,pelo_x=pe)
    hoja(f'jugador_{n}.png',dict(piel='piel',piel2='piel2',pelo='pelo_x',ropa='cam_a',ropa2='cam_b',pant='pant',bota='bota'))
hoja('caminante.png',dict(piel='z1',piel2='z2',pelo='sombra',ropa='zropa',ropa2='zropa2',pant='zpant',bota='negro'),True)
hoja('corredor.png',dict(piel='c1',piel2='c2',pelo='mad1',ropa='cropa',ropa2='cropa2',pant='gris1',bota='negro'),True)

# ---------- más zombies
P.update(aci1='#9fc83c',aci2='#c8ee5c',aci3='#5f7a24',pal1='#b8c4b0',pal2='#8d9a88',ves1='#c8c4d4',ves2='#9894ac',cas1='#2c3a52',cas2='#44587a',cas3='#7a94b8',esc='#8fb0c4',gor1='#8f9a6a',gor2='#6f7a4e',gor3='#b0b888',tit1='#7d8a68',tit2='#5c684c',tit3='#9aa884',cha1='#6e7480',cha2='#9098a4',cha3='#464a56',oxi='#8a5030',bra1='#3a2c30',bra2='#54403e',bra3='#271d22')
def e_escupe(im,d,pose,i,y):
    if d==0: rect(im,5,y+6,6,3,'aci1'); px(im,'aci2',(6,y+7),(8,y+6)); rect(im,6,y+5,4,2,'aci3'); px(im,'aci2',(7,y+9) if pose=='cam' else (7,y+10))
    elif d==2: rect(im,8,y+6,4,3,'aci1'); px(im,'aci2',(10,y+7),(12,y+5))
    else: rect(im,5,y+7,6,1,'aci3')
hoja('escupidor.png',dict(piel='aci3',piel2='z2',pelo='mad0',ropa='zropa2',ropa2='sombra',pant='zpant',bota='negro'),True,e_escupe)
def e_grita(im,d,pose,i,y):
    if d==0: rect(im,3,y+1,2,9,'negro'); rect(im,11,y+1,2,9,'negro'); rect(im,4,y+10,8,3,'ves1'); rect(im,6,y+5,4,2 if pose=='cam' else 3,'sangre2')
    elif d==1: rect(im,4,y+1,8,10,'negro'); rect(im,4,y+10,8,3,'ves1')
    else: rect(im,4,y+1,4,9,'negro'); rect(im,5,y+10,6,3,'ves1'); rect(im,10,y+5,2,2,'sangre2')
hoja('gritona.png',dict(piel='pal1',piel2='pal2',pelo='negro',ropa='ves1',ropa2='ves2',pant='ves2',bota='pal2'),True,e_grita)
def e_casco(im,d,pose,i,y):
    rect(im,4,y,8,3,'cas1'); rect(im,5,y-1 if y else 0,6,1,'cas2')
    if d==0: rect(im,4,y+3,8,3,'esc'); rect(im,5,y+3,2,1,'blanco'); rect(im,2,y+6,7,8,'cas2'); rect(im,3,y+7,5,6,'cas3'); rect(im,3,y+9,5,1,'blanco')
    elif d==1: rect(im,4,y+3,8,3,'cas1'); rect(im,5,y+8,6,2,'cas3')
    else: rect(im,9,y+3,3,3,'esc'); rect(im,12,y+5,2,9,'cas3'); rect(im,12,y+5,1,9,'cas2')
hoja('antimotines.png',dict(piel='z1',piel2='z2',pelo='cas1',ropa='cas1',ropa2='cas2',pant='cas1',bota='negro'),True,e_casco)
def hoja_de(nombre,n,f,caidas=True):
    H=lienzo(n*11,n*3)
    for d in range(3):
        for i in range(4): H.paste(sombra(f(d,'cam',i)),(n*i,n*d))
        for i in range(3): H.paste(sombra(f(d,'at',i)),(n*(4+i),n*d))
        base=f(d,'cam',0)
        for i in range(4):
            o=lienzo(n,n)
            if i==0: o.paste(base,(0,1))
            elif i==1: k=base.resize((n,int(n*.7)),0); o.paste(k,(0,n-k.height))
            else:
                k=base.rotate(90).resize((n,int(n*(.62 if i==2 else .5))),0); rect(o,n//8,n-4,n*3//4,3,'sangre2'); o.alpha_composite(k,(0,n-k.height))
            H.paste(o,(n*(7+i),n*d))
    guardar(H,nombre)
def reptador(d,pose,i):
    im=lienzo(16,16); a=[0,2,0,-2][i] if pose=='cam' else [1,3,2][i]
    if d==2:
        rect(im,2,11,8,3,'zropa2'); rect(im,1,12,2,2,'sangre2'); rect(im,9,8,5,5,'z1'); rect(im,9,8,5,2,'sombra'); px(im,'sangre',(12,10)); rect(im,10,13,4+max(a,0),1,'z1'); rect(im,7,13,3-min(a,0),1,'z2')
    elif d==0:
        rect(im,5,6,6,4,'zropa2'); rect(im,6,5,4,2,'sangre2'); rect(im,4,8,8,6,'z1'); rect(im,4,8,8,2,'sombra'); px(im,'sangre',(6,11),(9,11)); rect(im,7,12,3,2,'negro'); rect(im,2,11+max(a,0)//2,2,3,'z1'); rect(im,12,11+max(-a,0)//2,2,3,'z1')
    else:
        rect(im,5,10,6,4,'zropa2'); rect(im,6,13,4,2,'sangre2'); rect(im,4,5,8,5,'sombra'); rect(im,2,6-max(a,0)//2,2,3,'z1'); rect(im,12,6-max(-a,0)//2,2,3,'z1')
    return contorno(im)
hoja_de('reptador.png',16,reptador)
def gordo(d,pose,i):
    im=lienzo(24,24); b=i%2 if pose=='cam' else 0; l=[1,0,-1,0][i] if pose=='cam' else 0; y=b; D=ImageDraw.Draw(im)
    rect(im,6,19-max(0,l),4,4,'zpant'); rect(im,14,19-max(0,-l),4,4,'zpant')
    D.ellipse((2,6+y,21,20+y),fill=c('gor1')); D.ellipse((4,8+y,16,18+y),fill=c('gor3') if d==0 else c('gor1')); rect(im,3,16+y,18,3,'zropa')
    rect(im,7,1+y,10,7,'gor1'); rect(im,7,y+1,10,2,'mad0')
    at=[0,3,2][i] if pose=='at' else b
    if d==0: px(im,'sangre',(9,4+y),(14,4+y)); rect(im,9,6+y,6,2,'negro'); px(im,'blanco',(10,6+y),(13,6+y)); rect(im,0,10+y,3,5+at,'gor2'); rect(im,21,10+y,3,5+at,'gor2'); px(im,'sangre2',(8,12+y),(9,13+y),(9,12+y),(14,15+y)); px(im,'aci1',(12,11+y),(6,14+y),(16,12+y))
    elif d==1: rect(im,7,1+y,10,5,'mad0'); rect(im,0,10+y-at,3,5,'gor2'); rect(im,21,10+y-at,3,5,'gor2')
    else: px(im,'sangre',(15,4+y)); rect(im,14,6+y,3,1,'negro'); rect(im,14,10+y,5+at,3,'gor2'); px(im,'aci1',(8,12+y),(12,15+y))
    return contorno(im)
hoja_de('gordo.png',24,gordo)
def titan(estilo):
    k1,k2,k3=dict(carne=('tit1','tit2','tit3'),chatarra=('cha1','cha3','cha2'),brasa=('bra1','bra3','bra2'))[estilo]; ojo=dict(carne='sangre',chatarra='fuego1',brasa='fuego2')[estilo]
    def f(d,pose,i):
        im=lienzo(44,44); D=ImageDraw.Draw(im); b=i%2 if pose=='cam' else 0; l=[3,0,-3,0][i] if pose=='cam' else 0; y=b; at=i if pose=='at' else -1
        if d<2:
            rect(im,11,31-max(0,l),9,12,k2); rect(im,24,31-max(0,-l),9,12,k2); rect(im,10,41-max(0,l),11,2,k1); rect(im,23,41-max(0,-l),11,2,k1)
            D.ellipse((8,12+y,35,36+y),fill=c(k1)); D.ellipse((4,10+y,39,22+y),fill=c(k1)); rect(im,12,14+y,20,4,k3)
            # brazos: cuelgan, se alzan y golpean el suelo
            for x in (1,35):
                if at==0: rect(im,x+1,2,7,14,k1); rect(im,x-0,0,9,8,k3)
                elif at>=1: rect(im,x+(3 if x<9 else -3),18,7,18,k1); rect(im,x+(2 if x<9 else -2),34,9,8,k3)
                else: s_=(l if x<9 else -l)//2; rect(im,x,14+y,7,17+s_,k1); rect(im,x-0,29+y+s_,8,7,k3)
            rect(im,17,4+y,10,10,k1); rect(im,17,4+y,10,3,k2)
            if d==0:
                px(im,ojo,(19,8+y),(20,8+y),(24,8+y),(25,8+y)); rect(im,19,11+y,7,2,'negro'); px(im,'blanco',(20,11+y),(22,11+y),(24,11+y))
                if estilo=='carne': [rect(im,15,20+y+j*3,5,1,'blanco') or rect(im,24,20+y+j*3,5,1,'blanco') for j in range(3)]; rect(im,20,19+y,4,9,'sangre2'); px(im,'sangre',(21,21+y),(22,24+y)); rect(im,12,29+y,20,4,'mad1')
                if estilo=='chatarra': rect(im,12,18+y,20,11,'cha2'); rect(im,12,18+y,20,1,'blanco'); rect(im,14,21+y,16,1,'cha3'); rect(im,14,25+y,16,1,'cha3'); px(im,'oxi',(13,20+y),(30,20+y),(13,27+y),(30,27+y),(20,23+y),(21,23+y)); rect(im,18,22+y,8,3,'oxi')
            else:
                rect(im,17,4+y,10,9,k2); rect(im,20,15+y,4,16,k2)
                if estilo=='carne': [rect(im,20,16+y+j*4,4,2,'blanco') for j in range(4)]
                if estilo=='chatarra': rect(im,14,17+y,16,12,'cha2'); rect(im,17,20+y,10,6,'cha3'); rect(im,12,8+y,3,9,'oxi'); rect(im,29,8+y,3,9,'oxi')
        else:
            rect(im,14+l,31,10,12,k2); rect(im,21-l,31,9,12,k1); rect(im,14+l,41,12,2,k2); rect(im,21-l,41,11,2,k1)
            D.ellipse((9,11+y,33,36+y),fill=c(k1)); D.ellipse((11,9+y,31,23+y),fill=c(k3)); rect(im,25,5+y,10,10,k1); rect(im,25,5+y,10,3,k2); px(im,ojo,(32,9+y),(33,9+y)); rect(im,30,12+y,5,2,'negro'); px(im,'blanco',(31,12+y),(33,12+y))
            if at==0: rect(im,20,1,7,16,k1); rect(im,19,0,10,8,k3)
            elif at>=1: rect(im,24,19,13,7,k1); rect(im,34,22,9,14,k1); rect(im,33,34,10,8,k3)
            else: rect(im,17+l//2,16+y,8,16,k2); rect(im,17+l,29+y,9,8,k3)
            if estilo=='carne': [rect(im,10,13+y+j*4,3,2,'blanco') for j in range(4)]; rect(im,14,30+y,16,3,'mad1')
            if estilo=='chatarra': rect(im,12,15+y,12,10,'cha2'); rect(im,12,15+y,12,1,'blanco'); px(im,'oxi',(13,17+y),(22,17+y),(13,23+y),(22,23+y)); rect(im,12,6+y,3,9,'oxi')
        if estilo=='brasa':
            for x0,y0,pts in ((13,17,((0,0),(1,1),(2,1),(3,2),(4,3),(4,4),(5,5),(6,5))),(27,16,((0,0),(0,1),(-1,2),(-2,3),(-2,4),(-3,5))),(15,27,((0,0),(1,0),(2,1),(3,1),(4,2),(6,2),(7,3))),(26,27,((0,0),(-1,1),(-1,2),(-2,3)))):
                for a,b_ in pts:
                    if im.getpixel((x0+a,y0+b_+y))[3]: px(im,'fuego2' if (a+b_+i)%3 else 'fuego1',(x0+a,y0+b_+y))
        return contorno(im)
    return f
hoja_de('titan.png',44,titan('carne')); hoja_de('titan_chatarra.png',44,titan('chatarra')); hoja_de('titan_brasa.png',44,titan('brasa'))
# ---------- caza: visto desde arriba, vuela a la derecha
i=lienzo(56,40); D=ImageDraw.Draw(i); P.update(vid1='#4d7488',vid2='#86acba',caz1='#8a94a0',caz2='#a8b2be',caz3='#626a76')
D.polygon([(10,17),(34,17),(54,19),(54,20),(34,22),(10,22)],fill=c('caz2')); D.polygon([(34,17),(20,3),(13,3),(17,17)],fill=c('caz1')); D.polygon([(34,22),(20,36),(13,36),(17,22)],fill=c('caz1')); D.polygon([(12,17),(6,9),(2,9),(5,17)],fill=c('caz3')); D.polygon([(12,22),(6,30),(2,30),(5,22)],fill=c('caz3'))
rect(i,4,18,30,4,'caz1'); rect(i,36,18,8,4,'vid1'); rect(i,38,18,4,1,'vid2'); rect(i,10,14,16,1,'caz3'); rect(i,10,25,16,1,'caz3'); rect(i,0,18,4,1,'fuego1'); rect(i,0,21,4,1,'fuego1'); rect(i,2,18,2,4,'fuego2'); rect(i,18,7,5,1,'rojo'); rect(i,18,32,5,1,'rojo'); rect(i,14,1,10,2,'caz3'); rect(i,14,37,10,2,'caz3')
contorno(i); guardar(i,'caza.png')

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
# fila 3: arena (2), roca y maíz alto (frente y tope), cancha, cajón de estacionamiento, pista de aterrizaje
P.update(are1='#b89c6a',are2='#c8ae7c',are3='#a58a5a',roc1='#6a6560',roc2='#847e76',roc3='#4c4844',mai1='#5d7a34',mai2='#7d9a44',mai3='#41562a',can1='#8a4f3c',can2='#9a5c46')
for k in (0,1): ruido(k,3,'are1',['are2','are3'],16)
px(S,'are3',(20,52),(21,53),(22,53),(27,58),(28,59))
ruido(2,3,'roc1',['roc2','roc3'],14); rect(S,32,48,16,2,'roc2'); rect(S,32,61,16,3,'roc3'); px(S,'roc3',(35,52),(36,53),(36,54),(37,55),(43,51),(43,52),(44,53),(41,57),(40,58)); rect(S,38,51,3,1,'roc2'); rect(S,44,56,3,1,'roc2')
ruido(3,3,'roc3',['roc1','sombra'],18); rect(S,50,50,5,3,'roc1'); rect(S,57,55,6,4,'roc1'); rect(S,50,50,4,1,'roc2'); rect(S,57,55,5,1,'roc2')
rect(S,64,48,16,16,'mai3')
for i,h in ((0,14),(3,16),(6,13),(9,15),(12,14),(15,16)): rect(S,64+i,64-h,1,h,'mai1'); px(S,'mai2',(64+i,64-h),(64+max(i-1,0),64-h+3),(64+min(i+1,15),64-h+5),(64+max(i-1,0),64-h+8))
px(S,'trigo1',(67,55),(67,56),(73,54),(73,55),(79,57),(79,58)); rect(S,64,62,16,2,'ara1')
ruido(5,3,'mai3',['mai1'],40)
for _ in range(16): u,v=80+rnd.randrange(1,15),48+rnd.randrange(1,15); px(S,'mai2',(u,v)); px(S,'mai1',(u-1,v),(u+1,v),(u,v-1))
px(S,'trigo1',(84,52),(90,57),(86,61),(93,50))
ruido(6,3,'can1',['can2'],10)
ruido(7,3,'asf1',['asf2'],12); rect(S,112,48,1,14,'blanco')
ruido(8,3,'asf1',['asf2'],12); rect(S,128+2,55,12,2,'blanco')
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
def adorno(n,w,h,f): i=lienzo(w,h); f(i); contorno(i); guardar(sombra(i),'adorno_'+n+'.png')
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
        i=lienzo(w,h); f(i); contorno(i); H.paste(sombra(i),(w*k,0))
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
def muro_lamina(i):
    # Lámina acanalada con dos travesaños remachados y algo de óxido.
    rect(i,0,1,16,15,'lam2')
    for x in range(0,16,4): rect(i,x,1,1,15,'lam3'); rect(i,x+2,1,1,15,'lam1')
    rect(i,0,1,16,1,'metal2'); rect(i,0,15,16,1,'lam3')
    for y in (4,11): rect(i,0,y,16,2,'metal1'); rect(i,0,y,16,1,'metal2'); px(i,'negro',(2,y+1),(8,y+1),(14,y+1))
    px(i,'oxido',(5,7),(5,8),(6,9),(11,13),(12,13),(12,14),(1,13),(14,7))
P['oxido']='#9a5a34'
im=lienzo(16,16); muro_lamina(im); guardar(im,'muro_lamina.png')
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
H=lienzo(32,16)   # púas de lámina: base de metal y púas largas
for k in range(2):
    i=lienzo(16,16); rect(i,1,1,14,14,'lam3'); rect(i,2,2,12,12,'lam1')
    for x in (2,6,10): rect(i,x,2,1,12,'lam3')
    for x in (3,7,11):
        for y in (4,8,12):
            if k==0: rect(i,x,y-1,2,2,'metal1'); px(i,'metal2',(x,y-2))
            else: rect(i,x,y-3,2,4,'metal2'); px(i,'blanco',(x,y-4)); px(i,'sangre',(x+1,y-3),(x,y))
    H.paste(i,(16*k,0))
guardar(H,'puas_lamina.png')
im=lienzo(16,16); rect(im,0,0,16,16,'lam3'); rect(im,2,1,12,15,'lam2')   # puerta de lámina
for x in (4,7,10,13): rect(im,x,1,1,15,'lam1')
rect(im,2,4,12,2,'metal1'); rect(im,2,11,12,2,'metal1'); rect(im,2,4,12,1,'metal2'); rect(im,2,11,12,1,'metal2'); rect(im,11,8,2,2,'fuego1'); px(im,'oxido',(3,13),(4,14),(9,7)); guardar(im,'puerta_lamina.png')
im=lienzo(16,16)   # cofre: madera con flejes de metal y cerradura dorada
rect(im,2,7,12,8,'mad2'); rect(im,2,4,12,3,'mad3'); rect(im,3,3,10,1,'mad3'); rect(im,2,7,12,1,'mad0')
rect(im,2,10,12,1,'mad1'); rect(im,4,3,2,12,'metal1'); rect(im,10,3,2,12,'metal1'); px(im,'metal2',(4,4),(10,4),(4,9),(10,9))
rect(im,7,6,2,3,'fuego1'); px(im,'fuego2',(7,8)); contorno(im); guardar(sombra(im),'cofre.png')
im=lienzo(16,16); rect(im,1,4,14,5,'mad3'); rect(im,1,9,14,2,'mad1'); rect(im,2,11,2,4,'mad1'); rect(im,12,11,2,4,'mad1'); rect(im,3,5,5,1,'metal2'); rect(im,3,6,2,1,'mad1'); rect(im,10,3,3,3,'metal1'); px(im,'fuego2',(11,7)); contorno(im); guardar(im,'banco.png')
H=lienzo(32,16)   # grietas: daño medio, daño grave
for k,pts in enumerate(([(4,3),(5,4),(5,5),(6,6),(11,9),(10,10),(10,11)],[(4,3),(5,4),(5,5),(6,6),(7,7),(6,8),(7,9),(11,9),(10,10),(10,11),(9,12),(12,3),(11,4),(12,5),(2,12),(3,13),(3,11),(13,13),(12,12)])):
    for x,y in pts: px(H,'negro',(16*k+x,y),(16*k+x+1,y))
guardar(H,'grietas.png')

# ---------- iconos 12x12: madera chatarra comida vida hambre golpe mano martillo reparar sol luna candado pausa demoler cerrar calavera
N=['madera','chatarra','comida','vida','hambre','golpe','mano','martillo','reparar','sol','luna','candado','pausa','demoler','cerrar','calavera','mapa','fogata','estrella','meteoro','casa','volante','bajar','gasolina','claxon','patineta','bicicleta','moto','camion','caza']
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
ic('casa',lambda i:(rect(i,5,1,2,1,'rojo'),rect(i,4,2,4,1,'rojo'),rect(i,3,3,6,1,'rojo'),rect(i,2,4,8,1,'rojo'),rect(i,1,5,10,1,'rojo'),rect(i,3,6,6,5,'blanco'),rect(i,5,8,2,3,'mad1')))
def aro(i): d=ImageDraw.Draw(i); d.ellipse((1,1,10,10),outline=c('metal2'))
ic('volante',lambda i:(aro(i),rect(i,2,5,8,2,'metal2'),rect(i,5,6,2,4,'metal2'),px(i,'fuego1',(5,5),(6,5))))
ic('bajar',lambda i:(aro(i),rect(i,5,2,2,5,'fuego1'),rect(i,3,6,6,1,'fuego1'),rect(i,4,7,4,1,'fuego1'),rect(i,5,8,2,1,'fuego1')))
ic('gasolina',lambda i:(rect(i,2,2,6,9,'rojo'),rect(i,3,3,4,3,'vid2'),rect(i,9,4,1,5,'metal1'),rect(i,8,8,2,1,'metal1'),px(i,'metal2',(8,3),(9,3))))
ic('claxon',lambda i:(rect(i,1,5,3,3,'fuego1'),rect(i,4,4,2,5,'fuego1'),rect(i,6,3,2,7,'fuego1'),rect(i,8,2,1,9,'fuego2'),px(i,'blanco',(10,3),(10,6),(10,9))))
ic('patineta',lambda i:(rect(i,1,5,10,2,'fuego2'),px(i,'fuego2',(1,4),(10,4)),rect(i,2,7,2,2,'blanco'),rect(i,8,7,2,2,'blanco')))
def ruedas(i,y,r): d=ImageDraw.Draw(i); d.ellipse((1,y,1+r,y+r),outline=c('blanco')); d.ellipse((10-r,y,10,y+r),outline=c('blanco'))
ic('bicicleta',lambda i:(ruedas(i,6,3),rect(i,3,5,5,1,'agua3'),px(i,'agua3',(3,6),(5,6),(6,7),(8,6),(8,4),(8,3),(9,3),(3,4),(2,4))))
ic('moto',lambda i:(ruedas(i,6,3),rect(i,3,4,6,3,'rojo'),rect(i,2,4,3,1,'sombra'),px(i,'metal2',(8,3),(8,2),(9,2),(5,7),(6,7))))
ic('camion',lambda i:(rect(i,1,3,10,6,'fuego1'),rect(i,2,4,2,2,'sombra'),rect(i,5,4,2,2,'sombra'),rect(i,8,4,2,2,'sombra'),rect(i,1,7,10,1,'metal1'),rect(i,2,9,2,1,'gris1'),rect(i,8,9,2,1,'gris1')))
ic('caza',lambda i:(rect(i,1,5,10,2,'metal2'),rect(i,4,1,2,10,'metal1'),rect(i,3,2,1,8,'metal1'),rect(i,1,3,1,6,'metal1'),rect(i,8,5,2,2,'vid1'),px(i,'fuego2',(0,5),(0,6))))
guardar(I,'iconos.png')

# ---------- botones redondos (normal, presionado) y luz por escalones
H=lienzo(80,40)
for k in range(2):
    # Piedra oscura con aro de brasa; presionado se enciende como carbón.
    d=ImageDraw.Draw(H); x=40*k
    d.ellipse((x,1,x+39,39),fill=(14,9,18,150))  # sombra abajo
    d.ellipse((x,0,x+39,38),fill=(22,15,26,215))
    d.ellipse((x+2,2,x+37,36),fill=(150,98,62,230) if k==0 else (255,196,104,240))
    for j,col in enumerate(((52,40,58,215),(62,48,68,215),(72,56,78,210)) if k==0 else ((196,104,46,235),(220,128,56,235),(236,150,70,235))):
        d.ellipse((x+3+j,3+j,x+36-j,35-j),fill=col)
    d.arc((x+6,5,x+33,32),200,290,fill=(255,226,180,120) if k==0 else (255,240,200,170),width=2)
guardar(H,'boton.png')
im=lienzo(64,64); d=ImageDraw.Draw(im); d.ellipse((0,0,63,63),fill=(20,14,24,105)); d.ellipse((1,1,62,62),outline=(150,98,62,120),width=2); d.ellipse((10,10,53,53),outline=(150,98,62,60),width=1)
for a in range(0,360,45):
    import math; px_=32+math.cos(math.radians(a))*27; py_=32+math.sin(math.radians(a))*27; d.rectangle((px_-1,py_-1,px_,py_),fill=(255,206,120,110))
guardar(im,'joystick_base.png')
im=lienzo(26,26); d=ImageDraw.Draw(im); d.ellipse((0,1,25,25),fill=(14,9,18,170)); d.ellipse((0,0,25,24),fill=(22,15,26,220)); d.ellipse((2,2,23,22),fill=(214,196,170,230)); d.ellipse((4,4,21,20),fill=(236,224,200,235)); d.arc((5,4,19,17),200,290,fill=(255,255,255,200),width=2); guardar(im,'joystick_perilla.png')
L=Image.new('RGBA',(128,128),(0,0,0,0)); d=ImageDraw.Draw(L)
for k in range(8):
    r=63-k*7; v=int(255*((k+1)/8)**1.3); d.ellipse((64-r,64-r,63+r,63+r),fill=(v,v,v,255))
guardar(L,'luz.png')
# Viñeta: orillas en penumbra morada, centro libre. Godot la estira a toda la pantalla.
V=lienzo(160,90)
for y in range(90):
    for x in range(160):
        dx=(x-79.5)/80; dy=(y-44.5)/45; k=max(0.0,(dx*dx*0.8+dy*dy)**0.5-0.62)/0.55
        V.putpixel((x,y),(16,8,26,int(min(1.0,k)**1.6*150)))
guardar(V,'vineta.png')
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
# Lanzagatos: un cañoncito con un gato atigrado asomado. Varita: madera oscura, punta con chispa.
P.update(gat1='#f2b25a',gat2='#c9772f',gat3='#7a4318',gas1='#c6e86a',gas2='#88b83a')
arma('gatos',lambda i:(rect(i,2,5,5,4,'mad2'),rect(i,6,3,9,5,'acero3'),rect(i,6,3,9,1,'acero1'),rect(i,14,2,6,6,'gat1'),px(i,'gat3',(14,1),(19,1),(15,4),(18,4)),px(i,'negro',(16,4),(18,5)),px(i,'gat2',(14,6),(16,7),(19,6)),px(i,'ros1',(17,6)),px(i,'gas2',(3,2),(4,1)),px(i,'gas1',(2,1))))
arma('varita',lambda i:(rect(i,2,5,6,2,'mad3'),rect(i,2,5,6,1,'mad2'),rect(i,8,5,9,1,'mad2'),rect(i,8,6,9,1,'mad3'),px(i,'acero2',(7,5),(7,6)),px(i,'tru1',(18,5),(19,4),(19,6),(20,5)),px(i,'blanco',(19,5)),px(i,'vio1',(17,3),(21,7))))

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

# ---------- adornos de las afueras
P.update(lon1='#c0483c',lon2='#e8e0d0',mil1='#5a6240',mil2='#6f7850',mil3='#42482e',sac1='#a08c62',sac2='#86744e',bus1='#e0a828',bus2='#f2c34a',bus3='#a87818',pla1='#6a727c',pla2='#8a94a0',pla3='#454b54',goma='#26232c')
def linea(i,a,b,col,w=1): ImageDraw.Draw(i).line([a,b],fill=c(col),width=w)
adorno('rampa',32,24,lambda i:([rect(i,k,22-max(2,int(18*(1-((31-k)/29)**.5))) if k>2 else 20,1,max(2,int(18*(1-((31-k)/29)**.5))) if k>2 else 2,'mad3' if k%4 else 'mad2') for k in range(1,31)],rect(i,28,4,3,18,'mad1'),rect(i,27,4,4,1,'metal2')))
def canasta(i): rect(i,7,10,2,21,'gris2'); rect(i,2,2,12,9,'blanco'); rect(i,5,5,6,4,'rojo'); rect(i,6,6,4,2,'blanco'); rect(i,5,10,6,1,'fuego2'); px(i,'blanco',(5,11),(7,11),(9,11),(6,12),(8,12)); rect(i,5,30,6,1,'gris1')
adorno('canasta',16,32,canasta)
def rueda(i):
    import math
    d=ImageDraw.Draw(i); linea(i,(32,34),(18,78),'metal1',2); linea(i,(32,34),(46,78),'metal1',2); rect(i,14,76,36,3,'gris1')
    d.ellipse((4,6,60,62),outline=c('metal2')); d.ellipse((9,11,55,57),outline=c('metal1'))
    for k in range(8):
        a=k*math.pi/4+.2; x,y=32+28*math.cos(a),34+28*math.sin(a); linea(i,(32,34),(x,y),'metal1')
    for k in range(8):
        a=k*math.pi/4+.2; x,y=int(32+28*math.cos(a)),int(34+28*math.sin(a)); cl=['rojo','azt2','trigo1','hoja3'][k%4]; rect(i,x-3,y,7,5,cl); rect(i,x-2,y-2,5,2,'blanco'); rect(i,x-3,y+2,7,1,'sombra')
    rect(i,30,32,5,5,'fuego1')
adorno('rueda',64,80,rueda)
def carpa(i):
    for k in range(46):
        h=10+int(16*(1-abs(k-23)/23)); cl='lon1' if k//6%2==0 else 'lon2'; rect(i,1+k,32-h-6,1,h,cl)
        rect(i,1+k,26,1,12 if k//6%2==0 else 11,'lon2' if k//6%2==0 else 'lon1')
    rect(i,18,28,12,11,'sombra'); rect(i,23,1,2,6,'mad1'); rect(i,25,1,6,3,'fuego1')
adorno('carpa',48,40,carpa)
def tienda(i):
    for k in range(46):
        h=int(22*(1-abs(k-23)/30)); rect(i,1+k,34-h,1,h,'mil1' if k<23 else 'mil3'); px(i,'mil2',(1+k,34-h))
    for k in range(9): rect(i,23-k//2,16+k*2,1+k//2*2,2,'sombra')
    px(i,'mil2',(8,28),(9,28),(13,24),(38,27),(39,28),(34,23))
adorno('tienda',48,36,tienda)
adorno('costales',16,16,lambda i:(rect(i,1,9,7,5,'sac1'),rect(i,8,9,7,5,'sac1'),rect(i,4,4,8,5,'sac1'),rect(i,1,13,14,1,'sac2'),rect(i,7,10,1,4,'sac2'),rect(i,4,8,8,1,'sac2'),px(i,'are2',(3,10),(10,10),(6,5),(7,5))))
def avioneta(i):
    rect(i,6,18,46,9,'blanco'); rect(i,4,20,3,5,'blanco'); rect(i,50,19,6,6,'gris3'); rect(i,6,24,46,3,'bla3'); rect(i,2,8,7,11,'lon1'); rect(i,1,19,9,2,'gris3')
    rect(i,34,13,12,6,'vid1'); rect(i,35,14,4,3,'vid2'); rect(i,18,25,28,5,'gris3'); rect(i,18,29,28,2,'gris2'); rect(i,10,21,34,1,'lon1'); rect(i,56,12,2,9,'mad2'); rect(i,57,24,2,5,'mad2'); rect(i,30,31,3,5,'goma'); rect(i,46,30,3,6,'goma'); px(i,'sombra',(14,22),(15,23),(40,20),(41,20),(25,26))
adorno('avioneta',64,40,avioneta)
adorno('palmera',32,40,lambda i:([rect(i,14+k//9,38-k,3,1,'mad2' if k%4 else 'mad1') for k in range(26)],[linea(i,(17,12),q,'hoja2',4) or linea(i,(17,11),q,'hoja3',2) for q in ((3,10),(5,19),(30,9),(29,18),(12,2),(23,3))],[linea(i,(17,13),q,'hoja2') for q in ((4,13),(8,20),(29,13),(26,20))],px(i,'mad3',(15,14),(19,14),(16,15))))
adorno('sombrilla',24,28,lambda i:([rect(i,12-k,2+k//2+k//5,2*k+1,2,'lon1' if k%4<2 else 'lon2') for k in range(1,11)],rect(i,12,10,1,16,'blanco'),rect(i,9,25,7,1,'are3')))
def lancha(i): [rect(i,1+k//2,6+k,46-k,1,'azt2' if k<3 else 'blanco' if k<7 else 'bla3') for k in range(11)]; rect(i,5,6,36,3,'mad2'); rect(i,12,6,3,3,'mad1'); rect(i,26,6,3,3,'mad1'); rect(i,1,3,4,7,'gris1')
adorno('lancha',48,20,lancha)
adorno('cono',16,16,lambda i:(rect(i,4,13,8,2,'fuego2'),rect(i,6,6,4,7,'fuego2'),rect(i,7,3,2,3,'fuego2'),rect(i,6,8,4,2,'blanco')))
adorno('vagoneta',16,16,lambda i:(rect(i,1,4,14,7,'gris2'),rect(i,2,10,12,2,'gris1'),rect(i,1,4,14,1,'gris3'),rect(i,2,2,12,2,'roc1'),px(i,'trigo1',(4,2),(9,3),(12,2)),rect(i,3,12,3,3,'goma'),rect(i,10,12,3,3,'goma')))

# ---------- vehículos: 2 columnas (ruedas) x 3 filas (abajo, arriba, derecha)
def vehiculo(n,w,h,f):
    hoja=lienzo(w*2,h*3)
    for k in range(2):
        for v in range(3): i=lienzo(w,h); f(i,v,k); contorno(i); hoja.paste(sombra(i),(k*w,v*h))
    guardar(hoja,'vehiculo_'+n+'.png')
def v_patineta(i,v,k):
    if v==2: rect(i,2,6,16,2,'fuego2'); px(i,'fuego2',(1,5),(18,5)); rect(i,4,6,3,1,'fuego1'); [rect(i,x,8,3,2,'blanco') or px(i,'gris2',(x+k,8)) for x in (3,14)]
    else: rect(i,7,1,6,10,'fuego2'); rect(i,8,0,4,1,'fuego2'); rect(i,9,3,2,5,'fuego1'); px(i,'blanco',(6,3),(13,3),(6,9),(13,9))
vehiculo('patineta',20,12,v_patineta)
def llanta(i,x,y,r,k,col='gris3'):
    d=ImageDraw.Draw(i); d.ellipse((x-r,y-r,x+r,y+r),outline=c('goma'),width=1 if r<5 else 2)
    if k: linea(i,(x-r+2,y),(x+r-2,y),col); linea(i,(x,y-r+2),(x,y+r-2),col)
    else: linea(i,(x-r+3,y-r+3),(x+r-3,y+r-3),col); linea(i,(x-r+3,y+r-3),(x+r-3,y-r+3),col)
    px(i,'metal2',(x,y))
def v_bici(i,v,k):
    if v==2:
        llanta(i,6,15,5,k); llanta(i,21,15,5,k); linea(i,(6,15),(11,9),'agua3'); linea(i,(11,9),(19,8),'agua3'); linea(i,(13,15),(19,8),'agua3'); linea(i,(13,15),(10,7),'agua3'); linea(i,(6,15),(13,15),'agua3'); linea(i,(21,15),(19,5),'metal2'); rect(i,17,4,4,1,'sombra'); rect(i,8,6,5,2,'mad1'); rect(i,12,14,3,3,'metal1'); rect(i,3,7,5,3,'mad3')
    else:
        rect(i,12,8 if v==0 else 9,3,11,'goma'); px(i,'gris2',*[(13,10+j*3+k) for j in range(3)]); rect(i,7,6,13,1,'metal2'); rect(i,6,6,2,2,'sombra'); rect(i,19,6,2,2,'sombra'); rect(i,12,3,3,6,'agua3')
        if v==0: rect(i,9,7,9,5,'mad3'); rect(i,9,9,9,1,'mad2')
        else: rect(i,11,8,5,3,'mad1'); px(i,'rojo',(13,12))
vehiculo('bicicleta',27,21,v_bici)
def v_moto(i,v,k):
    if v==2:
        llanta(i,6,17,5,k,'gris2'); llanta(i,26,17,5,k,'gris2'); rect(i,9,9,13,6,'rojo'); rect(i,15,7,7,4,'rojo'); rect(i,16,7,5,1,'tej2'); rect(i,3,8,11,3,'sombra'); rect(i,2,7,3,2,'sombra'); rect(i,11,14,9,4,'metal1'); rect(i,12,15,3,2,'metal2'); rect(i,4,18,9,2,'metal2'); linea(i,(26,17),(22,7),'metal2',2); rect(i,20,4,3,2,'sombra'); rect(i,24,8,3,4,'fuego1'); rect(i,3,11,4,2,'rojo'); rect(i,23,12,6,1,'rojo')
    else:
        rect(i,14,10,5,12,'goma'); px(i,'gris2',*[(15+j%2*2,12+j*3+k) for j in range(3)]); rect(i,7,7,19,1,'metal2'); rect(i,6,7,3,2,'sombra'); rect(i,24,7,3,2,'sombra'); rect(i,12,6,9,10,'rojo'); rect(i,13,6,7,1,'tej2')
        if v==0: rect(i,14,9,5,4,'fuego1'); rect(i,15,10,2,2,'blanco')
        else: rect(i,13,7,7,6,'sombra'); rect(i,14,14,5,2,'sangre'); rect(i,9,15,2,5,'metal2'); rect(i,22,15,2,5,'metal2')
vehiculo('moto',33,24,v_moto)
def v_camion(i,v,k):
    if v==2:
        rect(i,3,9,48,23,'bus1'); rect(i,3,9,48,2,'bus2'); rect(i,47,18,8,14,'bus1'); rect(i,47,18,8,1,'bus2'); rect(i,3,28,52,4,'pla1'); rect(i,3,28,52,1,'pla2')
        for j in range(5): rect(i,6+j*8,13,6,7,'vid1'); px(i,'vid2',(7+j*8,14),(8+j*8,14),(7+j*8,15)); rect(i,6+j*8,16,6,1,'pla2'); rect(i,8+j*8,13,1,7,'pla3')
        rect(i,46,12,4,8,'vid1'); px(i,'vid2',(47,13),(47,14)); rect(i,10,21,12,7,'pla1'); rect(i,10,21,12,1,'pla2'); rect(i,30,21,14,7,'pla1'); rect(i,30,21,14,1,'pla2'); px(i,'pla3',(11,23),(20,23),(11,26),(20,26),(31,23),(42,23),(31,26),(42,26))
        rect(i,24,22,1,5,'negro'); rect(i,26,22,3,1,'negro'); rect(i,28,22,1,5,'negro'); rect(i,26,24,3,1,'negro'); rect(i,26,26,3,1,'negro')
        rect(i,55,24,3,11,'pla2'); rect(i,58,29,2,6,'pla1'); rect(i,52,21,3,3,'fuego1'); rect(i,6,6,40,3,'pla3'); [px(i,'metal2',(8+j*5,5),(8+j*5,4)) for j in range(8)]
        for x in (13,43): ImageDraw.Draw(i).ellipse((x-5,27,x+5,37),fill=c('goma')); rect(i,x-1,31,3,3,'metal2'); px(i,'metal1',*([(x-3,32),(x+3,32)] if k else [(x,29),(x,35)]))
    else:
        x=16; rect(i,x,4,28,30,'bus1'); rect(i,x,4,28,2,'bus2'); rect(i,x+1,1,26,3,'pla3'); [px(i,'metal2',(x+2+j*5,0)) for j in range(6)]
        rect(i,x+2,35,6,4+k,'goma'); rect(i,x+20,35,6,5-k,'goma')
        if v==0:
            rect(i,x+3,8,22,9,'vid1'); rect(i,x+4,9,6,3,'vid2'); [rect(i,x+3+j*5,8,1,9,'pla2') for j in range(1,5)]; rect(i,x+3,12,22,1,'pla2'); rect(i,x+2,19,24,8,'pla1'); [rect(i,x+8+j*3,20,1,6,'pla3') for j in range(5)]; rect(i,x+3,20,4,4,'fuego1'); rect(i,x+21,20,4,4,'fuego1')
            rect(i,x-3,27,34,8,'pla2'); rect(i,x-3,33,34,2,'pla1'); [rect(i,x-2+j*6,28,1,6,'pla3') for j in range(6)]; rect(i,x+11,5,6,2,'negro')
        else:
            rect(i,x+3,8,9,8,'vid1'); rect(i,x+16,8,9,8,'vid1'); rect(i,x+3,11,9,1,'pla2'); rect(i,x+16,11,9,1,'pla2'); rect(i,x+9,17,10,16,'bus3'); rect(i,x+10,18,8,14,'bus1'); rect(i,x+16,24,1,3,'metal2'); rect(i,x+1,28,7,5,'pla1'); rect(i,x+20,28,7,5,'pla1'); rect(i,x+2,19,4,3,'sangre'); rect(i,x+22,19,4,3,'sangre'); rect(i,x,33,28,2,'pla1')
vehiculo('camion',60,42,v_camion)

# icono de la app
i=lienzo(16,16); rect(i,0,0,16,16,'sombra'); z=Image.open(os.path.join(A,'caminante.png')).crop((0,0,16,16)); i.alpha_composite(z); 
g=lienzo(24,24); rect(g,0,0,24,24,'sombra'); rect(g,0,17,24,7,'pasto3'); f=Image.open(os.path.join(A,'fogata.png')).crop((0,0,16,16)); g.alpha_composite(f,(4,7))
g.resize((192,192),0).save(os.path.join(A,'icono.png'))
fg=lienzo(36,36); fg.alpha_composite(f,(10,9)); fg.resize((432,432),0).save(os.path.join(A,'icono_frente.png'))
bg=lienzo(36,36); rect(bg,0,0,36,36,'sombra'); rect(bg,0,23,36,13,'pasto3'); bg.resize((432,432),0).save(os.path.join(A,'icono_fondo.png'))

