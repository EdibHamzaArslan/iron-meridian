"""Synthesises every sound and the music loop. Usage: python3 tools/build_sounds.py OUT_DIR (needs numpy)"""
import sys, wave, os
import numpy as np
R = 22050
rng = np.random.default_rng(7)
def t(s): return np.arange(int(R * s)) / R
def noise(s): return rng.uniform(-1, 1, int(R * s))
def low(x, k):
    """Simple low-pass; k is the window in samples."""
    return np.convolve(x, np.ones(k) / k, "same")
def decay(s, k): return np.exp(-t(s) * k)
def sweep(a, b, s): return np.sin(2 * np.pi * np.cumsum(np.geomspace(a, b, int(R * s))) / R)
def tones(fs, each, k=9, shape=0.3):
    out = []
    for f in fs:
        x = t(each); w = np.sin(2 * np.pi * f * x) + shape * np.sin(4 * np.pi * f * x)
        out.append(w * np.minimum(x * 200, 1) * np.exp(-x * k))
    return np.concatenate(out)
def save(name, x, peak=0.8):
    fade = min(200, len(x)); 
    if name != "music": x[-fade:] *= np.linspace(1, 0, fade)
    x = x / np.abs(x).max() * peak
    with wave.open(os.path.join(sys.argv[1], name + ".wav"), "wb") as f:
        f.setnchannels(1); f.setsampwidth(2); f.setframerate(R); f.writeframes((x * 32767).astype("<i2").tobytes())
    print("%-10s %.2fs rms %.2f" % (name, len(x) / R, np.sqrt((x ** 2).mean())))

save("rifle", noise(.12) * decay(.12, 45) + .5 * sweep(500, 120, .12) * decay(.12, 40), .5)
save("cannon", low(noise(.6), 7) * 2 * decay(.6, 9) + sweep(160, 38, .6) * decay(.6, 7), .8)
save("missile", low(noise(.7), 3) * np.minimum(t(.7) * 12, 1) * decay(.7, 4.5) + .2 * sweep(300, 900, .7) * decay(.7, 5), .55)
save("rocket", low(noise(.9), 9) * 2 * np.minimum(t(.9) * 20, 1) * decay(.9, 4) + .3 * sweep(200, 90, .9) * decay(.9, 4), .65)
save("boom", low(noise(.8), 12) * 3 * decay(.8, 6) + sweep(110, 30, .8) * decay(.8, 6), .75)
save("bigboom", low(noise(1.9), 22) * 5 * decay(1.9, 2.6) + 1.2 * sweep(85, 22, 1.9) * decay(1.9, 2.8), .9)
save("click", tones([1300], .05, 70), .3)
save("inf", tones([520, 660], .07, 16), .35)
save("veh", tones([230, 175], .09, 14, .8), .4)
save("air", tones([700, 930, 1180], .055, 18), .3)
save("ready", tones([440, 587, 880], .1, 9), .4)
save("built", tones([294, 440, 587, 740], .11, 8), .45)
save("alert", np.tile(tones([620, 465], .16, 5, .6), 2), .5)
save("deny", tones([190, 150], .1, 10, .9), .35)
save("win", tones([294, 370, 440, 587, 740], .2, 4), .6)
save("lose", tones([392, 349, 294, 233, 147], .28, 3), .6)

# Music: 16 bars, slow pads, a bass pulse, soft drums and a sparse random line. Tails wrap so the loop is seamless.
beat = 60 / 84; n = int(R * beat * 64); mix = np.zeros(n)
def put(x, at):
    i = (int(at * beat * R) + np.arange(len(x))) % n; np.add.at(mix, i, x)
def hz(m): return 440 * 2 ** ((m - 69) / 12)
chords = [(38, (57, 62, 65)), (34, (58, 62, 65)), (31, (55, 58, 62)), (36, (55, 60, 63))] 
scale = [62, 65, 67, 70, 72, 74, 77]
for bar in range(16):
    root, notes = chords[(bar // 2) % 4]
    if bar % 2 == 0:
        L = beat * 9; x = t(L); env = np.sin(np.pi * x / L) ** .7
        for m in notes: put(sum(np.sin(2 * np.pi * hz(m) * d * x + m) for d in (.997, 1, 1.004)) * env * .05, bar * 4)
    for b in range(8):
        x = t(.32); put((np.sin(2 * np.pi * hz(root) * x) + .4 * np.sin(4 * np.pi * hz(root) * x)) * np.exp(-x * 9) * (.24 if b % 4 == 0 else .13), bar * 4 + b * .5)
    for b in (0, 2.5): put(sweep(95, 40, .3) * decay(.3, 12) * .3, bar * 4 + b)
    for b in (2,): put(low(noise(.25), 2) * decay(.25, 20) * .1, bar * 4 + b)
    if bar >= 4:
        for b in np.arange(0, 4, 1):
            if rng.random() < .4:
                x = t(1.4); f = hz(rng.choice(scale)); put((np.sin(2 * np.pi * f * x) + .2 * np.sin(6 * np.pi * f * x)) * np.exp(-x * 3.2) * np.minimum(x * 80, 1) * .09, bar * 4 + b)
save("music", mix, .6)

# Superpowers. Kept after the music so the sounds above stay the same on every run.
save("siren", np.tile(np.concatenate([sweep(330, 660, .7), sweep(660, 330, .7)]), 3), .5)
save("launch", low(noise(3.2), 14) * 4 * np.minimum(t(3.2) * 6, 1) * decay(3.2, 1.1) + .5 * sweep(60, 140, 3.2) * decay(3.2, 1.2), .85)
save("hyper", (low(noise(.7), 2) + .6 * sweep(2600, 300, .7)) * t(.7) ** 2, .7)
save("strike", low(noise(4.5), 40) * 9 * decay(4.5, 1.0) + noise(4.5) * decay(4.5, 14) + 1.6 * sweep(70, 16, 4.5) * decay(4.5, 1.3), .97)
buzz = sum(np.sign(np.sin(2 * np.pi * f * t(16.) + 3 * np.sin(2 * np.pi * v * t(16.)))) for f, v in ((92, .7), (117, .43), (143, .9), (171, .31), (208, .57)))
save("swarm", low(buzz, 9) * np.minimum(t(16.) / 2, 1) * np.minimum((16 - t(16.)) / 4, 1), .5)
