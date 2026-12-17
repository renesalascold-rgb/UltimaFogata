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
