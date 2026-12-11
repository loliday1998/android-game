import numpy as np
from scipy.io.wavfile import write
from numpy import pi,sin,exp
rng=np.random.default_rng(99)
sr=48000
def time(s):return np.arange(round(sr*s))/sr
def noise(t,f,b):
 hz=np.fft.rfftfreq(len(t),1/sr)
 n=np.fft.irfft(np.fft.rfft(rng.normal(size=len(t)))*exp(-((hz-f)/b)**2))
 return n/n.std()
def save(name,x,loop=False):
 if not loop:x*=np.minimum(1,np.arange(len(x))/60)*np.minimum(1,np.arange(len(x))[::-1]/450)
 x=(x-x.mean())/abs(x).max()
 if loop:
  print(name,'wrap',round(abs(x[0]-x[-1]),5),'max step',round(abs(np.diff(x)).max(),5))
 write('assets/audio/'+name+'.wav',sr,(x*29500).astype('<i2'))
for rpm,name in [(1200,'low'),(3000,'mid'),(6000,'high')]:
 f=rpm/30
 t=time(40/f)
 phase=2*pi*f*t+.045*sin(2*pi*f*t/10)+.02*sin(2*pi*f*t/4)
 a=sum((1+.65*exp(-((k*f-240)/110)**2)+.55*exp(-((k*f-750)/250)**2))*sin(k*phase+.3*k)/k**.86 for k in range(1,27))
 a*=1+.17*sin(phase/4)+.09*sin(phase/2)
 a+=.29*sin(phase/2)+.08*noise(t,220,130)+(.06+rpm/45000)*noise(t,1150,600)*(.7+.4*sin(phase))
 save('engines/samara/'+name,np.tanh(a*.77),True)
t=time(2)
save('race/tires',noise(t,390,300)+.57*noise(t,1700,920)+.2*noise(t,4200,1600),True)
for name,f,d in [('count',660,.115),('green',1100,.29),('finish',880,.43)]:
 t=time(d)
 y=sin(2*pi*f*t)+.18*sin(4*pi*f*t)
 if name=='finish':y+=np.where(t>.095,1.3*sin(2*pi*1320*t),0)+np.where(t>.19,1.6*sin(2*pi*1760*t),0)
 save('race/'+name,y*exp(-t/d*1.6))
for name,hits in [('race/shift',[(0,370),(.047,152)]),('ui/click',[(0,1050)]),('ui/part',[(0,650),(.053,890),(.098,550),(.17,190)])]:
 t=time(hits[-1][0]+(.06 if name=='ui/click' else .17))
 y=t*0
 for start,f in hits:
  u=np.maximum(0,t-start)
  y+=(1-exp(-u*2300))*exp(-u*(34+f*.08))*(sin(2*pi*f*u)+.48*sin(2*pi*f*2.7*u)+noise(t,1700,1600)*exp(-100*u))
 save(name,y)
