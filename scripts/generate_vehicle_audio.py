#!/usr/bin/env python3
"""Original synthesized combustion engine ambience, no recorded or licensed audio.
Each 2-second loop is exactly periodic, including the filtered mechanical noise.
"""
import hashlib
from pathlib import Path
import wave
import numpy as np

OUT = Path(__file__).resolve().parent.parent / "assets" / "vehicle_audio"
RATE = 24000
LENGTH = 2
# Approximate fictional model engine voices, not manufacturer recordings:
# base cycle Hz, firing pulses/rev shape, exhaust resonance, air/noise, clatter.
PROFILES = {
    "green_sedan": (34, 4, 115, .10, .16),
    "black_sedan": (39, 6, 88, .09, .11),
    "silver_sedan_car": (36, 4, 136, .09, .12),
    "black_suv": (32, 8, 74, .12, .18),
    "black_crossover_suv": (38, 4, 102, .10, .13),
    "blue_pickup_truck": (29, 6, 72, .15, .31),
    "yellow_taxi_cab": (35, 4, 145, .15, .23),
    "blue_sport_bike_motorcycle": (58, 4, 235, .15, .10),
    "black_cruiser_motorcycle": (25, 2, 78, .10, .28),
    "cafe_racer_motorcycle": (31, 2, 128, .13, .23),
    "blue_motocross_bike": (29, 1, 190, .20, .32),
    "city_transit_bus": (27, 6, 90, .12, .34),
    "indian_state_transport_bus": (24, 6, 66, .16, .43),
    "coach_tour_bus": (30, 6, 82, .10, .26),
    "luxury_sleeper_bus": (26, 6, 75, .095, .29),
}

def loop(key, profile, load):
    base, cylinders, resonance, air, clatter = profile
    n = RATE * LENGTH
    t = np.arange(n) / RATE
    seed = int.from_bytes(hashlib.sha256(f"{key}-{load}".encode()).digest()[:4], 'little')
    rng = np.random.default_rng(seed)
    # A tiny low-frequency phase deviation and firing-pulse imbalance
    # emulate combustion variation. All modulation repeats across the seam.
    phase = 2 * np.pi * (base * t + (.010 + .012*load)*np.sin(2*np.pi*1.5*t))
    pulse = np.zeros(n)
    for k in range(1, min(65, int(6500/base))):
        # Narrow exhaust pressure pulses plus lower crank/firing beat.
        harmonic = (1 + .45*np.cos(2*np.pi*k/max(cylinders, 2))) * np.exp(-k/(7+8*load))
        formant = .5 + 1.6*np.exp(-((base*k-resonance)/(resonance*.70))**2)
        pulse += harmonic*formant*np.sin(k*phase + .085*k + .0015*k*k) / (1+k*.23)
    pulse /= max(np.max(np.abs(pulse)), 1e-8)
    crank = .18*np.sin(phase*.5 + .9) + .05*np.sin(phase*1.5 + 1.8)
    # base integer cycles and duration 2s make these half-frequency terms loop.
    freqs = np.fft.rfftfreq(n, 1/RATE)
    white = rng.normal(size=n)
    def band(low, high):
        filt = np.exp(-((freqs-(low+high)*.5)/((high-low)*.52))**2)
        snd = np.fft.irfft(np.fft.rfft(white)*filt, n)
        return snd / (np.std(snd)+1e-8)
    exhaust = band(24, 370) * (.8+.2*np.sin(phase+.4))
    mechanical = band(600, 3600) * (.38+.62*np.maximum(np.sin(phase), 0)**3)
    flow = band(300, 1800)
    motor = pulse*(.8+.20*load) + crank + (.11+.09*load)*exhaust + clatter*.21*mechanical + air*(.12+.55*load)*flow
    motor *= 1+.055*np.sin(2*np.pi*2*t+.33)+.02*np.sin(2*np.pi*5*t)
    motor = np.tanh(motor*1.45)
    motor -= np.mean(motor)
    motor *= .58/max(np.max(np.abs(motor)),1e-8)
    return np.int16(np.clip(motor,-1,1)*32767)

def main():
    OUT.mkdir(parents=True, exist_ok=True)
    signatures=set()
    for key, profile in PROFILES.items():
        for name, load in [('idle',0),('load',1)]:
            pcm=loop(key,profile,load)
            peak=np.max(np.abs(pcm.astype(float)))/32767
            rms=np.sqrt(np.mean((pcm.astype(float)/32767)**2))
            seam=abs(int(pcm[0])-int(pcm[-1]))/32767
            assert len(pcm)==RATE*LENGTH and .15<rms<.6 and peak<.65 and seam<.2
            digest=hashlib.sha256(pcm.tobytes()).hexdigest()
            assert digest not in signatures
            signatures.add(digest)
            with wave.open(str(OUT / f"{key}_{name}.wav"), 'wb') as w:
                w.setparams((1,2,RATE,0,'NONE','not compressed'))
                w.writeframes(pcm.astype('<i2').tobytes())
            print(f"{key}/{name}: peak {peak:.3f} RMS {rms:.3f} loop seam {seam:.4f}")
    assert len(signatures)==30
    print("VEHICLE AUDIO QA: 15 unique original model voices, 30 clean periodic WAV loops.")
if __name__ == '__main__':
    main()
