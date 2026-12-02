"""Generate the twin cannon effect as a stereo PCM asset."""
import math
import random
import struct
import wave
from pathlib import Path

RATE = 44_100
DURATION = .55
LENGTH = round(DURATION * RATE)
rng = random.Random(72)


def report():
    """Short pressure transient with a noisy midrange instead of a sustained bass note."""
    samples = []
    floor = body = edge = 0.0
    for i in range(LENGTH):
        t = i / RATE
        white = rng.uniform(-1, 1)
        floor += .030 * (white - floor)
        body += .21 * (white - body)
        edge += .58 * (white - edge)
        snap = (1.05 * (edge - body) + .49 * (white - edge)) * math.exp(-t / .0062)
        impact = (1.11 * (body - floor) + .50 * floor) * math.exp(-t / .025)
        phase = math.tau * (45*t + 1.15*(1-math.exp(-t/.015)))
        pressure = .15 * math.sin(phase) * math.exp(-t / .019)
        samples.append((snap + impact + pressure) * min(1, (i+1)/7))
    return samples


def metal(duration, modes, click):
    """Excite metal with a hard strike and inharmonic, independently damped resonances."""
    samples = []
    phases = [rng.uniform(-math.pi, math.pi) for _ in modes]
    filtered = 0.0
    for i in range(round(duration * RATE)):
        t = i / RATE
        white = rng.uniform(-1, 1)
        filtered += .31 * (white-filtered)
        strike = click * (white-.68*filtered) * math.exp(-t/.0018)
        ring = sum(gain*math.sin(math.tau*hz*t+phase)*math.exp(-t/decay)
                   for (hz, gain, decay), phase in zip(modes, phases))
        fade = min(1, (i+1)/10, (duration-t)/.016)
        samples.append((strike+ring)*fade)
    return samples


left_barrel, right_barrel = report(), report()
action = metal(.14, ((382,.15,.014),(728,.18,.019),(1171,.13,.021),
                     (1894,.10,.018),(2963,.072,.013),(4761,.041,.009)), .39)
return_stop = metal(.093, ((584,.11,.015),(1409,.13,.016),
                          (2521,.080,.012),(4129,.05,.009)), .27)
brass = metal(.11, ((1942,.062,.015),(3117,.09,.024),
                     (5249,.064,.019),(7127,.033,.011)), .14)


def mix(channel, clip, delay, gain):
    offset = round(delay * RATE)
    for i, sample in enumerate(clip[:LENGTH-offset]):
        channel[offset+i] += sample*gain


channels = []
for side in (-1, 1):
    track = [0.0] * LENGTH
    mix(track,left_barrel,0,.92-side*.075)
    mix(track,right_barrel,.0036,.85+side*.075)
    for delay, gain in ((.039,.075),(.067,.043),(.102,.025),(.157,.012)):
        mix(track,left_barrel,delay+side*.0018,gain)
        mix(track,right_barrel,delay-side*.0021,gain*.65)

    # Recoil opens the action, the mechanism hits its stop, then the two cases land.
    mix(track,action,.014,1.08-side*.12)
    mix(track,action,.022,.86+side*.12)
    mix(track,return_stop,.056,1.05-side*.13)
    mix(track,return_stop,.064,.75+side*.13)
    mix(track,brass,.313,.78-side*.25)
    mix(track,brass,.328,.69+side*.25)
    mix(track,brass,.439,.33-side*.09)
    # Remove low-frequency buildup and bring forward the upper midrange on small speakers.
    bass = low_mid = high_mid = 0.0
    for i, sample in enumerate(track):
        bass += .020 * (sample - bass)
        low_mid += .205 * (sample - low_mid)
        high_mid += .49 * (sample - high_mid)
        track[i] = sample - .78*bass + .55*(high_mid-low_mid)
    channels.append(track)

stereo = [math.tanh(value*1.10) for pair in zip(*channels) for value in pair]
peak = max(map(abs, stereo))
pcm = struct.pack("<" + "h"*len(stereo), *(round(sample/peak*30300) for sample in stereo))
path = Path(__file__).resolve().parents[1] / "assets/audio/double.wav"
with wave.open(str(path),"wb") as file:
    file.setparams((2,2,RATE,0,"NONE","not compressed"))
    file.writeframes(pcm)
