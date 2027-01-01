#!/usr/bin/env python3
# mikrofon.py GERAET [ABSTAND_S]: hoert regelmaessig 8 s mit und schreibt nur Pegel je Tonbereich, nie den Ton selbst.
# Rauscht es zweimal hintereinander laut und gleichmaessig, schaltet es den Verstaerker des Radios ab.
import subprocess,sys,time,os,numpy as np
D=os.path.dirname(os.path.abspath(__file__)); dev=sys.argv[1]; abst=int(sys.argv[2]) if len(sys.argv)>2 else 300
B=[(80,200),(200,500),(500,1500),(1500,4000),(4000,10000)]; laut=still=0
def messen():
    r=subprocess.run(['arecord','-q','-D',dev,'-f','S16_LE','-r','48000','-c','1','-t','raw','-d','8'],capture_output=True,timeout=25).stdout
    x=np.frombuffer(r[:len(r)//2*2],'<i2').astype(float)/32768
    m=len(x)//48000; X=np.abs(np.fft.rfft(x[:m*48000].reshape(m,-1)*np.hanning(48000)))**2; f=np.fft.rfftfreq(48000,1/48000)
    return np.array([10*np.log10(X[:,(f>=a)&(f<b)].sum(1)+1e-9) for a,b in B]).T
while True:
    t=time.time(); z=time.strftime('%d.%m. %H:%M:%S')
    try: b=messen(); assert len(b)>=6
    except Exception as e: print(z,'MIKROFON FEHLER',type(e).__name__,flush=True); time.sleep(60); continue
    med=np.median(b,0); rausch=(med[1:]>55).all() and b[:,2:].std(0).max()<3; ruhe=med[2]<8   # Raum ohne Musik: rund 2
    laut=laut+1 if rausch else 0; still=still+1 if ruhe else 0
    print(z,'PEGEL',*('%.0f'%v for v in med),'RAUSCHEN' if rausch else 'still' if ruhe else 'musik',flush=True)
    if laut==2:
        open(D+'/cmd.neu','w').write('#%s\n: > /tmp/leise; amixer -q cset name="Line Playback Switch" off,off; echo aus\n'%time.strftime('%H%M%S'))
        os.replace(D+'/cmd.neu',D+'/cmd.sh'); print(z,'ALARM Rauschen, Verstaerker wird abgeschaltet',flush=True)
    if still==2: print(z,'ALARM zweimal keine Musik zu hoeren',flush=True)
    time.sleep(20 if laut==1 else max(5,abst-(time.time()-t)))
