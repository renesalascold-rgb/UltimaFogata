#!/usr/bin/env python3
"""Sonidos retro provisionales (WAV mono 22050 Hz)."""
import numpy as np, wave, os
D=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','sonido'); F=22050; g=np.random.default_rng(4)
def t(d): return np.arange(int(F*d))/F
def env(x,a=.005,p=3): n=len(x); e=np.linspace(1,0,n)**p; k=max(1,int(F*a)); e[:k]*=np.linspace(0,1,k); return x*e
def cuad(f): return np.sign(np.sin(2*np.pi*np.cumsum(f)/F))
def ruido(d,paso=1): n=int(F*d); return np.repeat(g.uniform(-1,1,n//paso+1),paso)[:n]
def s(n,x,v=.5):
    x=x/np.max(np.abs(x))*v
    with wave.open(os.path.join(D,n+'.wav'),'wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(F); w.writeframes((x*32767).astype('<i2').tobytes())
s('aire',env(ruido(.12,2)*np.sin(np.pi*t(.12)/.12)),.22)
s('golpe',env(cuad(np.linspace(220,60,int(F*.12)))+ruido(.12,4)),.5)
s('recolectar',env(cuad(np.where(t(.1)<.04,520,780.)) ,p=1.5),.25)
s('madera',env(ruido(.09,6)+cuad(np.linspace(180,110,int(F*.09))),p=4),.4)
s('construir',np.concatenate([env(ruido(.06,5)),np.zeros(900),env(ruido(.08,7))]),.45)
s('romper',env(ruido(.4,9)+.5*ruido(.4,3),p=2),.6)
s('dano',env(cuad(np.linspace(300,90,int(F*.2))),p=1.5),.4)
x=t(.7); s('grunido',env(np.sign(np.sin(2*np.pi*(70+12*np.sin(2*np.pi*5*x))*x))*(.6+.4*ruido(.7,40)),a=.08,p=1.2),.3)
x=t(2.0); s('alarma',env(cuad(440+180*np.abs(np.sin(2*np.pi*1.0*x)))*.6,a=.05,p=.4),.3)
s('amanecer',np.concatenate([env(cuad(np.full(int(F*.16),f)),p=1.2) for f in (392,494,587,784)]),.28)
s('comer',np.concatenate([env(ruido(.05,8)),np.zeros(1300),env(ruido(.05,10)),np.zeros(1300),env(ruido(.05,8))]),.35)
s('error',env(cuad(np.full(int(F*.14),130.)),p=1),.25)
s('boton',env(cuad(np.full(int(F*.04),600.))),.2)
s('paso',env(ruido(.04,10)),.12)
s('muerte',env(cuad(np.linspace(400,50,int(F*.9))),p=1),.4)
# Armas
def desliza(a,b,d): return cuad(np.geomspace(a,b,int(F*d)))
s('disparo',env(ruido(.16,2)+.6*desliza(400,60,.16),p=4),.5)
s('escopetazo',env(ruido(.32,3)+.8*desliza(260,40,.32),p=3),.65)
s('rafaga',env(ruido(.08,2)+.5*desliza(500,120,.08),p=3),.35)
s('rifle',np.concatenate([env(ruido(.06,1),p=2),env(ruido(.35,4)*.6,p=3)]),.6)
s('bengala',env(ruido(.4,2)*np.linspace(.3,1,int(F*.4))+.4*desliza(300,900,.4),a=.02,p=1.5),.35)
x=t(.3); s('plasma',env(np.sin(2*np.pi*np.cumsum(np.geomspace(1400,180,len(x)))/F)+.4*cuad(700+300*np.sin(2*np.pi*40*x)),p=1.6),.4)
x=t(.1); s('laser',env(cuad(900+500*np.sin(2*np.pi*60*x)),p=1),.18)
x=t(.9); s('vacio',env(np.sin(2*np.pi*np.cumsum(np.geomspace(60,320,len(x)))/F)*(.7+.3*np.sin(2*np.pi*18*x)),a=.1,p=.6),.5)
s('explosion',env(ruido(.55,7)+.7*desliza(160,30,.55),p=2.2),.65)
x=t(.35); s('hielo',env(np.sin(2*np.pi*2100*x)+np.sin(2*np.pi*2750*x)+.5*ruido(.35,1),p=3),.35)
s('trueno',env(ruido(.3,1)*np.sign(np.sin(2*np.pi*37*t(.3)))+.5*ruido(.3,8),p=2.5),.5)
s('fuego',env(ruido(.4,5)*np.linspace(1,.4,int(F*.4)),a=.05,p=1.5),.4)
s('filo',env(np.sin(2*np.pi*np.cumsum(np.geomspace(900,2600,int(F*.16)))/F)+.4*ruido(.16,1),p=2),.3)
s('hallazgo',np.concatenate([env(cuad(np.full(int(F*.09),f)),p=1) for f in (523,659,784,1047)]),.28)
s('agua',np.concatenate([env(np.sin(2*np.pi*np.cumsum(np.geomspace(300,700,int(F*.09)))/F),p=1) for _ in range(3)]),.35)
s('quiebre',np.concatenate([env(ruido(.08,3),p=2),env(desliza(700,90,.3),p=1.5)]),.45)
s('meteoro',np.concatenate([env(desliza(1800,120,.7)*.3+ruido(.7,3)*np.linspace(.1,1,int(F*.7)),a=.1,p=.2),env(ruido(.8,9)+.6*desliza(120,25,.8),p=2)]),.6)
# Mascotas
def voz(fs,d,r=.15,w=.5):
    f=np.interp(np.linspace(0,1,int(F*d)),np.linspace(0,1,len(fs)),fs); ph=np.cumsum(f)/F
    return np.where(ph%1<w,1.,-1.)*(1-r)+r*g.uniform(-1,1,len(f))
s('maullido',env(voz([420,760,700,380],.5,.05,.3),a=.05,p=.8),.3)
s('ladrido',np.concatenate([env(voz([300,520,180],.16,.4),p=1.5),np.zeros(1200)]*1),.5)
s('cacareo',np.concatenate([env(voz([620,700,560],.08,.1,.25),p=1) for _ in range(3)]+[env(voz([700,1050,620],.28,.1,.25),p=1)]),.3)
x=t(.7); s('burbuja',env(np.sin(2*np.pi*np.cumsum(300+260*np.abs(np.sin(2*np.pi*5*x))+200*x)/F),a=.03,p=.8),.35)
s('rebuzno',np.concatenate([env(voz([900,1150],.22,.15,.3),a=.03,p=.5),env(voz([330,260,220],.34,.3,.4),a=.02,p=.7)]*2),.35)
x=t(.8); s('arrullo',env(np.sin(2*np.pi*np.cumsum(330+60*np.sin(2*np.pi*3.2*x))/F)*(.6+.4*np.sin(2*np.pi*24*x)),a=.06,p=.7),.35)
x=t(1.8); s('gong',env(np.sin(2*np.pi*110*x)+.6*np.sin(2*np.pi*164*x)+.4*np.sin(2*np.pi*271*x),a=.004,p=2.2),.45)
x=t(.75); f=95+45*np.sin(2*np.pi*9*x)-40*x; s('pedo',env((((np.cumsum(f)/F)%1)*2-1)*(.6+.4*np.sign(np.sin(2*np.pi*31*x)))+.25*ruido(.75,9),a=.01,p=.6),.5)
x=t(.9); s('motor',env(((np.cumsum(55+60*np.abs(np.sin(2*np.pi*2.2*x))+90*x)/F)%1*2-1)+.3*ruido(.9,6),a=.05,p=.3),.4)
x=t(1.2); s('ovni',env(np.sin(2*np.pi*np.cumsum(520+220*np.sin(2*np.pi*7*x))/F),a=.15,p=.5),.3)
s('plaf',env(ruido(.16,12)+.5*desliza(240,70,.16),p=2.5),.45)
# Vehículos
x=t(.14); s('moto',env((((np.cumsum(92+30*x/.14)/F)%1)*2-1)+.4*ruido(.14,5),a=.01,p=.5),.22)
x=t(.16); s('camion',env((((np.cumsum(46+8*x/.16)/F)%1)*2-1)+.5*ruido(.16,9),a=.01,p=.5),.28)
x=t(.28); s('timbre',np.concatenate([env(np.sin(2*np.pi*1900*x)+.5*np.sin(2*np.pi*2850*x),p=2.5)]*2),.25)
s('patineta',env(ruido(.3,4)*(.6+.4*np.sign(np.sin(2*np.pi*22*t(.3)))),a=.02,p=1),.25)
x=t(.75); s('claxon',env(cuad(np.full(len(x),311.))+cuad(np.full(len(x),392.)),a=.02,p=.25),.35)
# Zombies grandes y ataque aéreo
x=t(1.3); s('caza',env(ruido(1.3,2)*np.interp(x,[0,.55,1.3],[.1,1,.15])+.35*desliza(900,120,1.3)*np.interp(x,[0,.55,1.3],[.1,1,.1]),a=.1,p=.5),.6)
x=t(1.1); s('titan',env(np.sign(np.sin(2*np.pi*np.cumsum(62+22*np.sin(2*np.pi*3*x)-20*x)/F))*(.55+.45*ruido(1.1,30)),a=.08,p=.8),.55)
x=t(.9); s('grito',env(voz([700,1500,1350,900],.9,.35,.35),a=.04,p=.6),.35)
s('pisoton',env(ruido(.5,14)+1.2*desliza(90,28,.5),p=2.2),.65)
s('escupe',env(ruido(.16,6)+.6*desliza(500,160,.16),p=2),.35)
x=t(.5); s('revienta',env(ruido(.5,10)*(.6+.4*np.sin(2*np.pi*23*x))+.5*desliza(200,50,.5),p=2),.5)
