#!/usr/bin/env python3
"""Original, reproducible fictional city-radio instrumental; no samples or
soundtrack source material. Stereo PCM loop; generated for Coastline City.
"""
from pathlib import Path
import numpy as np
import wave
SR=32000; BPM=108; BEAT=60/BPM; BARS=16
N=round(BEAT*4*BARS*SR)
rng=np.random.default_rng(71409)
music=np.zeros((N,2),dtype=np.float64)
def freq(n): return 440*2**((n-69)/12)
def env(t, attack=.015, release=.10):
    return np.minimum(t/attack,1)*np.minimum((t[-1]-t)/release,1).clip(0,1)
def place(beat, data, pan=0, gain=1):
    start=round(beat*BEAT*SR)
    idx=(start+np.arange(len(data)))%N
    a=(pan+1)*np.pi/4
    music[idx,0]+=data*np.cos(a)*gain
    music[idx,1]+=data*np.sin(a)*gain
def band_noise(length, lo, hi):
    raw=rng.normal(size=length); f=np.fft.rfftfreq(length,1/SR)
    filt=(1-np.exp(-(f/max(lo,1))**4))*np.exp(-(f/hi)**4)
    s=np.fft.irfft(np.fft.rfft(raw)*filt,n=length)
    return s/max(np.std(s),.001)
def tone(note,beats,kind):
    dur=beats*BEAT+.20
    t=np.arange(round(dur*SR))/SR
    hz=freq(note)
    phase=2*np.pi*hz*t
    if kind=="bass":
        x=.8*np.sin(phase)+.22*np.sin(2*phase+.15)+.10*np.sin(3*phase)
        return np.tanh(1.15*x)*env(t,.008,.18)*np.exp(-t*.9)
    if kind=="keys":
        x=.7*np.sin(phase)+.23*np.sin(phase*2.0)*np.exp(-t*5)+.12*np.sin(phase*3.01)*np.exp(-t*7)+.12*np.sin(phase*4)*np.exp(-t*14)
        return x*env(t,.009,.18)*np.exp(-t*1.45)
    if kind=="lead":
        x=.7*np.sin(phase+.35*np.sin(2*np.pi*5.1*t))+.17*np.sin(phase*2)+.10*np.sin(phase*3)
        return x*env(t,.022,.17)*np.exp(-t*2.4)
    # Breath-like stereo pad with mild detuning and gently fading harmonics.
    x=.34*np.sin(phase)+.26*np.sin(phase*.997)+.13*np.sin(phase*2.002)+.07*np.sin(phase*3)
    return x*env(t,.22,.28)*(.90+.10*np.sin(2*np.pi*.90*t))
def kick():
    t=np.arange(round(.30*SR))/SR
    ph=2*np.pi*(49*t+68*.025*(1-np.exp(-t/.025)))
    return np.sin(ph)*np.exp(-t*15)*np.minimum(t/.002,1)+.06*band_noise(len(t),1400,4500)*np.exp(-t*58)
def clap():
    t=np.arange(round(.29*SR))/SR
    n=band_noise(len(t),800,7500)
    hits=sum(np.exp(-np.maximum(t-d,0)*70)*(t>=d) for d in [0,.012,.024])
    x=n*(.14*hits+.27*np.exp(-t*14))+.12*np.sin(2*np.pi*187*t)*np.exp(-t*28)
    return np.tanh(x)*np.minimum(t/.001,1)
def hat(open_=False):
    t=np.arange(round((.16 if open_ else .064)*SR))/SR
    return np.tanh(band_noise(len(t),5000,11500)*.7)*np.exp(-t*(22 if open_ else 69))*np.minimum(t/.001,1)
# Fictional urban instrumental, original chord voicings and rhythmic pattern.
chords=[[54,57,61,64,68],[50,54,57,61,64],[47,50,54,57,61],[52,56,59,62,66]]
roots=[30,26,35,28]
for b in range(BARS):
    start=b*4
    idx=b%4
    chord=chords[idx]; root=roots[idx]
    for k in [0,1.5,2.5] if b%2==0 else [0,1.75,3]:
        place(start+k,kick(),gain=.48 if k==0 else .36)
    for k in [1,3]:
        place(start+k,clap(),pan=.05,gain=.35)
    for k in range(8):
        swing=.045 if k%2 else 0
        place(start+k*.5+swing,hat(k==7 and b%2==0),pan=(-.28 if k%2==0 else .28),gain=.105 if k%2==0 else .075)
    if b in [7,15]:
        for k in [3.25,3.5,3.75]:place(start+k,hat(),pan=.18,gain=.065)
    # syncopated deep bass and chord stabs with evolving inversions
    basspat=[(0,root,0.85),(1.25,root+12,.45),(2,root,.73),(2.9,root+7,.48),(3.65,root,.23)]
    if b%4==3:basspat[-1]=(3.55,root+11,.32)
    for k,n,d in basspat:place(start+k,tone(n,d,"bass"),gain=.27)
    for j,n in enumerate(chord):
        place(start,tone(n,3.6,"pad"),pan=(j-2)*.24,gain=.021 if b<4 else .03)
    for k in [0.75,2.25,3.55] if b%2==0 else [0.5,1.8,3.3]:
        for j,n in enumerate(chord[1:]):
            place(start+k+j*.017,tone(n+12,.65,"keys"),pan=(j-1.5)*.38,gain=.037)
    # Sparse authored-in-code original motif, no reference melody.
    if b>=4:
        motifs=[[(.40,68,.42),(1.70,73,.31),(2.85,71,.57)],
                [(.90,69,.35),(2.05,73,.44),(3.40,66,.31)],
                [(.18,66,.56),(1.48,71,.34),(2.68,69,.48)],
                [(.63,68,.39),(1.90,66,.35),(3.08,64,.50)]]
        for k,n,d in motifs[idx]:
            if b>=12:n+=12 if k>2.5 else 0
            lead=tone(n,d,"lead")
            place(start+k,lead,pan=-.24 if b%2 else .24,gain=.052)
            place(start+k+.75,lead,pan=.56 if b%2 else -.56,gain=.016)
# Short ambient stereo decorrelation. Circular delay makes track seam consistent.
wet=music.copy()
music+=np.roll(wet[:,::-1],round(SR*.19),axis=0)*.055
music+=np.roll(wet,round(SR*.31),axis=0)*.036
music=np.tanh(music*1.15); music-=music.mean(axis=0)
music*=.83/max(np.max(np.abs(music)),1e-8)
pcm=np.int16(music*32767)
peak=np.max(np.abs(music)); rms=np.sqrt(np.mean(music**2)); seam=np.max(np.abs(music[0]-music[-1]))
assert .1<rms<.40 and peak<.90 and seam<.15 and pcm.shape==(N,2)
out=Path(__file__).resolve().parent.parent/"assets"/"driving_radio"/"coastline_afterglow.wav"
out.parent.mkdir(parents=True,exist_ok=True)
with wave.open(str(out),"wb") as w:
    w.setparams((2,2,SR,0,"NONE","not compressed"));w.writeframes(pcm.astype("<i2").tobytes())
print(f"DRIVING RADIO GENERATED: original stereo {N/SR:.1f}s, peak {peak:.3f}, RMS {rms:.3f}, seam {seam:.4f}, {out.stat().st_size} bytes")
