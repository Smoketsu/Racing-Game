"""Offline synth and score for Nardy Racing. Requires numpy, scipy and ffmpeg."""
import numpy as np
import subprocess
from pathlib import Path
from scipy import signal
OUT = Path(__file__).resolve().parents[1] / "godot" / "music"
from functools import lru_cache

SR = 32000
TAU = 2*np.pi
sin, exp = np.sin, np.exp
rng = np.random.default_rng(915)

def filt(x, cutoff, kind='lowpass', order=2):
    return signal.sosfilt(signal.butter(order, cutoff, kind, fs=SR, output='sos'), x, axis=0)

def env(t, attack, hold, release):
    return (1-exp(-t/attack))*exp(-np.maximum(0,t-hold)/release)

def voice(p, coeffs):
    return sum(x*sin(p*(i+1)) for i,x in enumerate(coeffs) if x)

@lru_cache(None)
def note(sound, midi, ms):
    dur = ms*.001
    t = np.arange(int((dur+.52)*SR))/SR
    f = 440*2**((midi-69)/12)
    p = TAU*f*t
    v = p+.004*f*sin(TAU*5.6*t)*np.minimum(.024,t)*8
    if sound=='horn':
        v -= f*.0018*(1-exp(-t*90))
        a = env(t,.012,dur,.045)*(.74+.26*exp(-5*t))
        x = .66*voice(v,[1,.75,.46,.2,.22,.1,.07])+.4*voice(v*1.004,[1,.6,.44,.25,.15])
        x = np.tanh(x*1.08)*a
    elif sound=='synth':
        x = sum(voice(v*r,[1,.34,.28,.28,.13,.12,.07,.08]) for r in [.995,1.,1.005])
        x = np.tanh(x*.43)*env(t,.005,dur,.044)*(.67+.33*exp(-7*t))
    elif sound=='bell':
        x = sin(v+.68*exp(-9*t)*sin(p*2.01))+.24*exp(-11*t)*sin(p*3.02)
        x *= env(t,.002,dur,.11)*(.33+.67*exp(-4*t))
    elif sound=='pan':
        x = sin(v+.93*exp(-10*t)*sin(p*1.99))+.35*sin(v*2.002)+.12*sin(v*2.991)
        x *= env(t,.003,dur,.09)*(.42+.58*exp(-10*t))
    elif sound=='keys':
        x = sin(p+1.32*exp(-10*t)*sin(2*p))+.34*sin(p*2.005)+.21*exp(-5*t)*sin(3.01*p)
        x *= env(t,.002,dur,.052)*exp(-1.8*t)
    elif sound=='chop':
        x = voice(p,[.9,.43,.46,.09,.2,.18,.08,.12])+.46*voice(p*1.007,[1,.53,.18,.25])
        x = np.tanh(x)*exp(-3*t)*env(t,.002,dur,.036)
    elif sound=='pluck':
        x = (sin(p)+.7*sin(p*2)*exp(-8*t)+.58*sin(p*4)*exp(-23*t))*exp(-6*t)*env(t,.001,dur,.047)
    elif sound=='string':
        x = sum(voice(p*r,[1,.36,.23,.13,.08,.03]) for r in [.994,1.,1.006])/3
        x *= env(t,.065,dur,.09)
    elif sound in ('funk','rubber','drive','deep'):
        p += 1.1*(1-exp(-64*t))
        b = {'funk':.8,'rubber':1.22,'drive':.65,'deep':.45}[sound]
        x = sin(p)+.52*sin(p*2)+b*exp(-12*t)*voice(p,[0,.47,.3,.19,.18,.12,.1])
        if sound=='drive':
            x += .48*voice(p*1.006,[1,.47,.29,.25,.13,.07,.14,.08,.04])+.15*sin(p*3)
        if sound=='deep': x += .46*sin(p*.995)
        x = np.tanh(x*1.3)*env(t,.002,dur,.022)*(.8+.2*exp(-3*t))
    else:
        raise ValueError(sound)
    x[-512:] *= np.linspace(1,0,512)
    return x

@lru_cache(None)
def hit(instrument, variation):
    t = np.arange(int(SR*1.2))/SR
    n = rng.normal(0,1,len(t))
    hi = filt(n,6900,'highpass')
    if instrument=='kick':
        x = sin(TAU*(49*t+1.94*(1-exp(-t*45))+.39*(1-exp(-t*390))))
        x = np.tanh(1.8*x)*exp(-12*t)+.38*n*exp(-490*t)
    elif instrument=='snare':
        p = TAU*(192*t+.58*(1-exp(-90*t)))
        x = .75*sin(p)*exp(-23*t)+.32*sin(p*1.68)*exp(-26*t)
        x += filt(n,[1100,11400],'bandpass')*(.55*exp(-21*t)+.18*exp(-8*t))
        x = np.tanh(1.55*x)
    elif instrument=='clap':
        a = sum(exp(-140*(t-d))*(t>=d) for d in (0,.009,.014,.024))+.53*exp(-16*t)
        x = np.tanh(filt(n,[900,5000],'bandpass')*1.7*a)
    elif instrument in ('hat','open','crash','shaker'):
        rate = dict(hat=79,open=18,crash=3.9,shaker=51)[instrument]
        x = hi+.25*filt(n,4300,'highpass')
        x *= exp(-rate*t)*(1-exp(-t*(120 if instrument=='shaker' else 1700)))
        if instrument=='crash': x *= .7+.25*sin(61*t)**2
    elif instrument=='rise':
        x = filt(n,[2100,9500],'bandpass')*np.minimum(1,t)**3*np.maximum(0,1-np.maximum(0,t-1)*10)
    elif instrument=='rim':
        x = .7*sin(TAU*460*t)+.5*sin(TAU*1281*t)+.5*n
        x *= exp(-49*t)
    else:
        hz = 142 if instrument=='tom' else 217
        x = (.9*sin(TAU*(hz*t+.64*(1-exp(-51*t))))+.34*n*exp(-91*t))*exp(-17*t)
    x[:12] *= np.linspace(0,1,12)
    x[-160:] *= np.linspace(1,0,160)
    return x

def put(buf, when, wave, amp, pan=0):
    pos = round(when*SR)%len(buf)
    length = min(len(buf)-pos,len(wave))
    for ch, gain in enumerate((1-pan,1+pan)):
        buf[pos:pos+length,ch] += amp*np.sqrt(gain)*wave[:length]
        if length<len(wave):
            buf[:len(wave)-length,ch] += amp*np.sqrt(gain)*wave[length:]

# Chords in close position over a separate electric bass.
VOICES = {
 'M':[0,4,7,11], '6':[0,4,7,9], 'm':[0,3,7,10], '9':[0,4,10,14],
 's':[0,5,7,10], '2':[0,4,7,14], '5':[0,7,12,16], '7':[0,4,7,10]
}
# Bar groups: opening hook, answer, contrasting middle, return.
SONGS = [
 ('countertop',152,38,'horn','funk',
  '06 97 2m 77 06 49 59 79 06 97 2m 77 5M 47 29 77 '
  '2m 59 06 97 2m 59 7s 77 06 97 2m 77 5M 47 29 77'),
 ('riptide',168,40,'bell','deep',
  '0m 0m 8M 102 0m 0m 5m 107 0m 0m 8M 102 5m 5m 8M 77 '
  '8M 8M 102 10s 0m 3M 5m 77 0m 0m 8M 102 5m 5m 8M 77'),
 ('sunbeam',144,36,'pan','rubber',
  '06 5M 2m 77 06 5M 2m 77 06 5M 2m 77 9m 5M 29 77 '
  '5M 5M 0M 0M 5M 47 9m 77 06 5M 2m 77 9m 5M 29 77'),
 ('zoomies',160,42,'synth','drive',
  '0m 85 35 105 0m 85 35 105 0m 85 35 105 5m 85 10s 77 '
  '85 105 0m 0m 85 105 7s 77 0m 85 35 105 5m 85 10s 77')
]
# Melody tokens are sixteenth-note starts, semitones above tonic and length.
# The high register answers the lower phrases in the second eight.
HOOKS = [
[
'0:7:2 3:9:1 4:12:2 7:12:2 10:9:2 12:7:3',
'0:6:2 3:9:2 6:13:3 10:9:1 12:6:2 14:4:1',
'0:5:2 3:9:1 4:12:2 7:14:2 10:12:1 12:9:3',
'0:11:3 4:9:2 7:7:5 14:4:1',
'0:7:2 3:9:1 4:12:2 7:12:2 10:14:2 12:16:3',
'0:14:3 4:11:2 7:8:2 10:6:1 12:4:2',
'0:5:2 3:7:2 6:9:2 10:12:2 12:9:2 14:5:1',
'0:7:3 4:9:2 7:11:2 10:14:3 14:12:1',
'0:12:4 6:9:3 10:5:4','2:9:2 4:10:2 7:12:6','0:16:4 6:14:3 10:12:3 14:9:1','0:13:5 7:9:2 10:6:4',
'0:5:3 4:7:2 7:9:4 12:12:2','0:15:2 3:12:3 7:9:4','0:12:7 8:14:4','0:11:3 4:9:2 6:7:2 10:2:2 12:4:2 14:5:2'
],
[
'0:12:5 6:7:2 9:10:3 12:14:3',
'0:15:6 8:14:2 10:12:2 12:7:3',
'0:8:4 6:7:2 9:3:3 12:10:3',
'0:5:5 6:2:6 13:7:2',
'0:12:5 6:7:2 9:10:3 12:14:3',
'0:15:6 8:19:3 12:17:3',
'0:15:4 6:12:2 9:8:3 12:7:2',
'0:5:5 6:10:4 12:14:2 14:10:2',
'0:3:6 8:7:6','0:10:6 8:8:3 12:7:2','0:5:6 8:2:4 12:5:3','0:10:10 12:5:2 14:7:2',
'0:7:4 6:10:4 12:12:2','0:15:9 10:14:3','0:12:4 6:8:4 12:5:3','0:11:5 6:7:3 12:11:3'
],
[
'0:4:2 3:7:2 6:9:3 11:7:1 12:4:2',
'2:5:2 5:9:2 8:12:4 13:9:2',
'0:5:2 3:4:1 4:2:2 7:5:3 11:9:2 14:12:1',
'0:11:3 5:7:2 8:2:4 14:2:1',
'0:4:2 3:7:2 6:9:3 11:12:2 14:16:1',
'0:17:3 5:16:2 8:12:4 13:9:2',
'0:5:2 3:9:2 6:12:3 10:14:2 13:12:2',
'0:11:3 5:9:2 8:7:4 13:5:2',
'0:9:6 8:7:3 13:5:2','0:4:4 6:5:2 9:7:5','0:11:6 8:9:4 13:7:2','0:4:3 6:7:8',
'0:9:3 5:12:2 8:16:4 13:12:2','0:11:3 6:8:2 9:4:5','0:9:5 6:12:3 11:16:3','0:14:3 4:11:2 6:7:3 11:5:2 14:2:2'
],
[
'0:0:3 4:7:2 7:12:4 12:10:2 14:7:2',
'0:8:6 7:7:3 12:3:3',
'0:7:3 4:10:2 7:15:4 12:14:2 14:10:2',
'0:14:6 8:10:2 10:5:2 12:10:3',
'0:0:3 4:7:2 7:12:4 12:14:2 14:15:2',
'0:19:6 7:15:3 12:12:3',
'0:10:2 3:7:2 6:3:3 10:7:2 12:12:3',
'0:14:6 8:10:2 10:5:2 12:7:2 14:10:2',
'0:15:10 11:12:4','0:14:6 7:10:6','0:12:6 7:7:5 13:3:2','0:7:10 12:10:4',
'0:8:4 6:12:5 12:15:3','0:17:6 7:14:4 12:10:3','0:12:7 8:14:6','0:11:6 8:7:2 11:11:2 14:14:2'
]]
# Cadences on the second and fourth passes.
ENDS=[
['0:9:2 3:12:2 6:16:2 10:14:2 12:12:3','0:11:3 4:8:2 7:4:5','0:6:3 4:9:2 7:12:3 11:14:2 14:12:2','0:11:2 3:9:2 6:7:5 13:2:1 14:4:1 15:5:1'],
['0:15:5 6:12:2 9:8:3 12:7:2','0:5:7 8:0:3 12:3:3','0:8:4 6:7:2 9:12:3 12:15:3','0:14:4 6:11:4 12:7:3'],
['0:12:2 3:16:2 6:19:3 11:16:2 14:12:1','0:9:3 5:5:2 8:12:4 13:9:2','0:6:2 3:9:2 6:12:3 10:14:2 13:12:2','0:11:4 6:7:5 12:2:2'],
['0:17:3 4:15:2 7:12:4 12:8:3','0:15:6 8:12:3 12:7:3','0:10:3 4:14:2 7:17:4 12:14:3','0:11:6 8:7:2 10:11:2 12:14:3']
]

def render(idx):
    name,bpm,root,lead,bass,chart = SONGS[idx]
    chart = chart.split()
    unit = 15/bpm
    N = round(32*16*unit*SR)
    drums,low,back,mel = [np.zeros((N,2)) for _ in range(4)]
    duck = np.ones(N)
    for bar,code in enumerate(chart):
        offset = int(code[:-1])
        chord = VOICES[code[-1]]
        base = root+offset
        if base>45: base-=12
        tones = sorted(53+((base+n-53)%12) for n in chord)
        start = bar*16
        section = bar//8
        sparse = 16<=bar<20
        fill = bar%8==7
        swing = [.075,0,.145,.012][idx]
        def pos(step):
            return (start+step+(swing if step%2 else 0))*unit
        def drum(kind,j,gain,pan=0):
            put(drums,pos(j),hit(kind,(bar+int(j))%6),gain,pan)
        def key(bus,sound,j,pitch,duration,level,pan=0):
            put(bus,pos(j),note(sound,pitch,round(unit*duration*1000)),level,pan)
        if idx==0:
            kicks = [0,3,6,10,12] if bar%2==0 else [0,2,6,8,11]
        elif idx==1:
            kicks = [0,10] if bar%4!=3 else [0,6,10,15]
        elif idx==2:
            kicks = [0,4,8,12] if bar%2==0 else [0,4,7,10,12]
        else:
            kicks = [0,4,8,12]
        if sparse: kicks = [0,6,11] if bar%2==0 else [0,10]
        if fill: kicks = [0,4,8,10]
        for j in kicks:
            drum('kick',j,.86 if j%4==0 or idx==1 else .73)
            window = np.arange(round(.158*SR))
            duck[(round(pos(j)*SR)+window)%N] = .45+.55*(1-exp(-window/SR*24))
        for j in ([8] if sparse else [4,12]):
            drum('snare',j,.59)
            drum('clap',j+.07,.31,.19)
        if idx in [0,1] and not sparse:
            for j in ([7,9,15] if idx==1 else [9,15]):
                drum('snare',j,.16 if j==7 else .11,-.22)
        for j in range(0,16,4 if sparse else 2):
            instr = 'open' if j in [6,14] and idx!=1 else 'hat'
            drum(instr,j,.15 if j%4 else .092,-.32)
            if idx==1 and j%4==2: drum('hat',j+1,.066,.46)
            if idx==2 or section in [1,3]: drum('shaker',j+1,.109,.58)
        if idx==2:
            for j in [3,7,10,13]:
                drum('rim' if j in [3,10] else 'conga',j,.22,.34)
        if bar%8==0: drum('crash',0,.228,.25)
        if bar%4==3:
            for j in ([10,11,13,14,15] if fill else [14,15]):
                drum('tom' if j>=14 else 'snare',j,.31+.02*(j-10),.55*(j-13)/3)
        if fill:
            put(drums,pos(16)-1,hit('rise',0),.18,-.08)
        patterns = [
          [(0,0,2.4),(3,12,.8),(5,0,.8),(6,7,1.7),(8,0,1.5),(10,12,1.4),(13,7,1.2),(15,12,.7)],
          [(0,0,5.7),(6,12,1.3),(9,0,3.6),(14,7,1.6)],
          [(0,0,2.6),(3,7,1.65),(6,12,1.7),(8,0,2.7),(11,7,1.6),(14,12,1.7)],
          [(j,12 if j%8 in [2,6] else 0,1.67) for j in range(0,16,2)]
        ]
        groove = [(0,0,5.6),(6,7,1.6),(9,0,4.8)] if sparse else patterns[idx]
        for j,interval,length in groove:
            if fill and j>12: continue
            if j>=14 and bar%2:
                dest = root+int(chart[(bar+1)%32][:-1])
                if dest>45: dest-=12
                interval = dest-1-base
            key(low,bass,j,base+interval,length,.43 if interval<10 else .34)
        if section or idx==1:
            for i,p in enumerate(tones):
                key(back,'string',0,p,15.1,.092 if sparse else .059,(-1)**i*.76)
        stabs = [[0,3,6,10,12],[2,6,9,14],[2,6,10,14],[0,6,10]][idx]
        for j in ([0,9] if sparse else stabs):
            if fill and j>=12: continue
            for i,p in enumerate(tones):
                key(back,('chop','keys','keys','chop')[idx],j,p,3.5 if sparse else 1.25,
                    .112 if idx!=1 else .087,[-.32,.4,-.61,.64][i])
        if (idx in (1,3) or section in (1,3)) and not sparse:
            for j in range(0,16,1 if idx==3 and section in [1,3] else 2):
                p = tones[[0,2,1,3,2,1,3,1][j%8 if idx==3 else j//2]]+12
                key(back,'pluck',j,p,.89,.093 if idx==3 else .073,.48*(-1)**(j//2))
        line = HOOKS[idx][bar%8+(8 if section==2 else 0)]
        if section in (1,3) and bar%8>=4: line=ENDS[idx][bar%4]
        for token in line.split():
            j,n,l = map(int,token.split(':'))
            midi = root+24+n
            sound = ('keys','pan','bell','keys')[idx] if sparse else lead
            gain = (.38,.336,.317,.37)[idx]
            key(mel,sound,j,midi,l*.9,gain*(.86 if l==1 else 1))
            if section==3 or (section==1 and j%4==0):
                key(mel,'chop' if idx!=1 else 'synth',j,midi-12,l*.77,.15,-.16)
            if section in (1,3) and l>=3:
                key(back,'bell' if idx!=1 else 'pluck',j+1,midi+12,l*.52,.082,.48)
    # Wrap the echoes around the loop point.
    bus = filt(mel,190,'highpass')
    for repeat in range(1,5):
        bus += np.roll(mel,round(SR*unit*3*repeat),axis=0)*(.36**repeat)*np.array([.55,1][::(-1)**repeat])
    wet = .0
    send = filt(back+.74*bus+.23*drums,[430,7900],'bandpass')
    for i in range(26):
        delay = rng.uniform(.018,.31)
        wet += np.roll(send,int(SR*delay),axis=0)*exp(-delay*9)*np.array([.036,.123][::(-1)**i])
    mix = drums+(low+back+wet)*duck[:,None]+bus*(.68+.32*duck[:,None])
    mix = filt(mix,33,'highpass')
    mix = np.tanh(mix*1.13)
    mix *= .235/np.sqrt(np.mean(mix*mix))
    mix = np.clip(mix,-.92,.92)
    print(name,len(mix)/SR,abs(mix).max(),flush=True)
    subprocess.run([
        'ffmpeg', '-y', '-loglevel', 'error', '-f', 's16le', '-ar', str(SR),
        '-ac', '2', '-i', 'pipe:0', '-c:a', 'libvorbis', '-q:a', '2',
        str(OUT / (name + '.ogg'))
    ], input=(mix*32767).astype('<i2').tobytes(), check=True)


if __name__ == '__main__':
    OUT.mkdir(exist_ok=True, parents=True)
    for i in range(len(SONGS)):
        render(i)
