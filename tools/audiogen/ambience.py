# /// script
# requires-python = ">=3.12"
# dependencies = ["numpy", "soundfile"]
# ///
"""Sons de la nature et du village, synthétisés de zéro.

Nappes en boucle (stéréo, sans couture) :
- vent dans les feuilles ;
- bourdonnement d'insectes du jour ;
- grillons de la nuit ;
- murmure de la rivière.

Cris ponctuels (mono, joués en 3D autour du héros) :
- le jour : quatre chants d'oiseaux, un pigeon ramier, un pic qui tambourine ;
- la nuit : une chouette, des grenouilles ;
- au village : un bruissement de feuilles et l'enclume du forgeron.

Usage : uv run tools/audiogen/ambience.py
"""

from pathlib import Path

import numpy as np
import soundfile as sf

from audiogen import SR, lowpass_noise, reverb

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "audio" / "ambience"
RNG = np.random.default_rng(31)


def tone(freq, seconds, phase=0.0):
    """Sinus à fréquence variable : `freq` est un nombre ou un tableau (Hz par échantillon)."""
    n = int(seconds * SR)
    f = np.broadcast_to(np.asarray(freq, np.float64), (n,))
    return np.sin(phase + 2 * np.pi * np.cumsum(f) / SR)


def envelope(n, attack, release):
    t = np.arange(n) / SR
    total = n / SR
    return np.clip(t / max(attack, 1e-4), 0, 1) * np.clip((total - t) / max(release, 1e-4), 0, 1)


def place(track, clip, at):
    start = int(at * SR)
    end = min(len(track), start + len(clip))
    if start < len(track):
        track[start:end] += clip[: end - start]


def seamless(left, right, fade_seconds=0.8):
    fade = int(fade_seconds * SR)
    ramp = np.linspace(0, 1, fade)
    out = []
    for ch in (left, right):
        ch = ch.copy()
        ch[:fade] = ch[:fade] * ramp + ch[-fade:] * (1 - ramp)
        out.append(ch[:-fade])
    return out


def save_loop(name, left, right, peak=0.5):
    left, right = seamless(left, right)
    stereo = np.stack([left, right], axis=1)
    stereo = stereo / (np.abs(stereo).max() or 1) * peak
    OUT.mkdir(parents=True, exist_ok=True)
    sf.write(OUT / f"{name}.ogg", stereo.astype(np.float32), SR, format="OGG", subtype="VORBIS")


def save_call(name, mono, wet=0.25, tail=1.2):
    mono = np.concatenate([mono, np.zeros(int(tail * SR))])
    left, _ = reverb(mono.copy(), mono.copy(), seconds=tail, wet=wet)
    left = left / (np.abs(left).max() or 1) * 0.8
    energy = np.abs(left)
    last = np.nonzero(energy > 0.002)[0]
    left = left[: (last[-1] + 1 if len(last) else len(left))]
    OUT.mkdir(parents=True, exist_ok=True)
    sf.write(OUT / f"{name}.ogg", left.astype(np.float32), SR, format="OGG", subtype="VORBIS")


# --- Nappes ----------------------------------------------------------------------

def wind_leaves(seconds=16.0):
    """Le vent : souffle grave qui enfle par rafales, et le froissement aigu des feuilles."""
    n = int(seconds * SR)
    t = np.arange(n) / SR
    out = []
    for side in range(2):
        gust = 0.55 + 0.45 * np.sin(2 * np.pi * t / seconds * 2 + side) * np.sin(2 * np.pi * t / seconds * 3 + 1.3)
        body = lowpass_noise(n, 500, 60) * gust
        rustle = lowpass_noise(n, 7000, 2500)
        crackle = (RNG.random(n) < 0.0009 * gust ** 2) * RNG.standard_normal(n)
        crackle = np.convolve(crackle, np.exp(-np.arange(300) / 40), mode="same")
        out.append(body * 0.9 + rustle * gust ** 3 * 0.35 + crackle * 0.25)
    save_loop("wind_leaves", *out, peak=0.45)


def day_insects(seconds=12.0):
    """Bourdonnement lointain : des insectes qui stridulent par vagues, très bas dans le mix."""
    n = int(seconds * SR)
    t = np.arange(n) / SR
    out = []
    for side in range(2):
        band = lowpass_noise(n, 6500, 4800)
        swell = 0.4 + 0.6 * (0.5 + 0.5 * np.sin(2 * np.pi * t / seconds * 3 + side * 2.1))
        pulse = 0.6 + 0.4 * np.sin(2 * np.pi * 42 * t)
        hum = tone(180 + 6 * np.sin(2 * np.pi * 0.3 * t), seconds) * 0.05
        out.append(band * swell * pulse * 0.5 + hum)
    save_loop("day_insects", *out, peak=0.3)


def crickets(seconds=12.0):
    """Grillons : chacun chante sa phrase (trois à cinq stridulations rapides), à sa hauteur."""
    n = int(seconds * SR)
    left, right = np.zeros(n), np.zeros(n)
    for c in range(7):
        pitch = RNG.uniform(3900, 5200)
        rate = RNG.uniform(0.55, 1.1)
        pan = RNG.uniform(0.1, 0.9)
        gain = RNG.uniform(0.3, 1.0)
        at = RNG.uniform(0, rate)
        while at < seconds - 0.4:
            pulses = int(RNG.integers(3, 6))
            for p in range(pulses):
                length = 0.018
                chirp = tone(pitch, length) * envelope(int(length * SR), 0.003, 0.008) * gain
                place(left, chirp * (1 - pan), at + p * 0.032)
                place(right, chirp * pan, at + p * 0.032)
            at += rate * RNG.uniform(0.85, 1.15)
    save_loop("night_crickets", left, right, peak=0.35)


def river(seconds=12.0):
    """Rivière : un fond d'eau qui coule, et des clapotis (bulles qui montent d'un ton)."""
    n = int(seconds * SR)
    out = []
    for side in range(2):
        flow = lowpass_noise(n, 1800, 150) * 0.8 + lowpass_noise(n, 6000, 2500) * 0.15
        for _ in range(int(seconds * 14)):
            length = RNG.uniform(0.02, 0.06)
            start = RNG.uniform(500, 1400)
            sweep = np.linspace(start, start * RNG.uniform(1.4, 2.2), int(length * SR))
            bubble = tone(sweep, length) * envelope(int(length * SR), 0.002, length * 0.7) * RNG.uniform(0.1, 0.35)
            place(flow, bubble, RNG.uniform(0, seconds - length))
        out.append(flow)
    save_loop("river", *out, peak=0.45)


# --- Cris ponctuels -------------------------------------------------------------

def note(f0, f1, seconds, vibrato=0.0, vib_rate=30.0, harmonic=0.15):
    n = int(seconds * SR)
    t = np.arange(n) / SR
    freq = np.linspace(f0, f1, n) * (1 + vibrato * np.sin(2 * np.pi * vib_rate * t))
    body = tone(freq, seconds) + harmonic * tone(freq * 2, seconds)
    return body * envelope(n, min(0.01, seconds * 0.2), seconds * 0.4)


def silence(seconds):
    return np.zeros(int(seconds * SR))


def bird_warbler():
    """Fauvette : une phrase rapide de notes glissées, qui monte et redescend."""
    parts = []
    base = RNG.uniform(2600, 3400)
    for i in range(int(RNG.integers(7, 11))):
        f0 = base * RNG.uniform(0.85, 1.4)
        parts += [note(f0, f0 * RNG.uniform(0.8, 1.3), RNG.uniform(0.05, 0.1), 0.02), silence(RNG.uniform(0.015, 0.04))]
    return np.concatenate(parts)


def bird_tit():
    """Mésange : « ti-tu, ti-tu, ti-tu », deux notes alternées."""
    parts = []
    hi, lo = RNG.uniform(5200, 6200), RNG.uniform(3600, 4200)
    for _ in range(int(RNG.integers(3, 5))):
        parts += [note(hi, hi * 0.97, 0.07), silence(0.03), note(lo, lo * 0.95, 0.1), silence(0.09)]
    return np.concatenate(parts)


def bird_trill():
    """Roitelet : un trille serré qui file vers l'aigu."""
    parts = []
    f = RNG.uniform(4500, 5200)
    for i in range(int(RNG.integers(14, 22))):
        parts += [note(f, f * 1.05, 0.025), silence(0.018)]
        f *= 1.012
    return np.concatenate(parts)


def bird_robin():
    """Rouge-gorge : notes flûtées et liquides, en cascade descendante."""
    parts = []
    f = RNG.uniform(3800, 4600)
    for i in range(int(RNG.integers(5, 8))):
        parts += [note(f, f * RNG.uniform(0.75, 1.1), RNG.uniform(0.09, 0.16), 0.01, 18, 0.05), silence(RNG.uniform(0.04, 0.09))]
        f *= RNG.uniform(0.86, 1.02)
    return np.concatenate(parts)


def dove():
    """Pigeon ramier : roucoulement grave et doux, « hou-houu hou-hou hou »."""
    parts = []
    for length in (0.32, 0.5, 0.26, 0.3, 0.45):
        f = RNG.uniform(430, 470)
        n = note(f, f * 0.9, length, 0.03, 9, 0.35)
        parts += [n * 0.9, silence(0.12)]
    return np.concatenate(parts)


def woodpecker():
    """Pic : un roulement de coups secs sur le bois, qui ralentit et s'éteint."""
    parts = []
    gap = 0.045
    for i in range(int(RNG.integers(14, 20))):
        n = int(0.02 * SR)
        knock = lowpass_noise(n, 2600, 500) * np.exp(-np.arange(n) / 120) * (1 - i * 0.03)
        knock += tone(RNG.uniform(900, 1100), 0.02) * np.exp(-np.arange(n) / 90) * 0.5
        parts += [knock, silence(gap)]
        gap *= 1.03
    return np.concatenate(parts)


def owl():
    """Chouette hulotte : « hou… hou-hou-houuu », grave, avec un léger trémolo."""
    parts = [note(400, 380, 0.5, 0.02, 7, 0.25), silence(0.6)]
    for length in (0.14, 0.14, 0.7):
        parts += [note(420, 395, length, 0.03, 12, 0.25), silence(0.09)]
    return np.concatenate(parts)


def frog():
    """Grenouille : coassement rauque, une rafale d'impulsions graves résonantes."""
    parts = []
    for _ in range(int(RNG.integers(2, 4))):
        n = int(0.22 * SR)
        t = np.arange(n) / SR
        pulses = (np.sin(2 * np.pi * RNG.uniform(28, 40) * t) > 0.6).astype(float)
        body = tone(RNG.uniform(210, 280), 0.22) + 0.5 * tone(RNG.uniform(600, 800), 0.22)
        parts += [body * pulses * envelope(n, 0.01, 0.06), silence(RNG.uniform(0.15, 0.3))]
    return np.concatenate(parts)


def rustle():
    """Bruissement : une bouffée de vent dans un buisson proche."""
    n = int(1.4 * SR)
    t = np.arange(n) / SR
    return lowpass_noise(n, 6000, 1500) * np.sin(np.pi * t / 1.4) ** 2 * (0.6 + 0.4 * RNG.random(n) ** 4)


def anvil():
    """Enclume : un tintement métallique aux partiels inharmoniques, qui s'éteint vite."""
    n = int(1.2 * SR)
    t = np.arange(n) / SR
    f = RNG.uniform(820, 900)
    ring = sum(a * np.sin(2 * np.pi * f * r * t) * np.exp(-t * d) for r, a, d in
               ((1.0, 1.0, 4.0), (2.76, 0.6, 6.0), (5.4, 0.35, 9.0), (8.9, 0.2, 14.0)))
    hit = lowpass_noise(n, 5000, 800) * np.exp(-t * 60) * 0.8
    return ring * 0.6 + hit


def main():
    wind_leaves()
    day_insects()
    crickets()
    river()
    for i, make in enumerate((bird_warbler, bird_tit, bird_trill, bird_robin)):
        for k in range(2):
            save_call(f"bird_{i}{k}", make())
    save_call("dove", dove(), wet=0.3)
    save_call("woodpecker", woodpecker(), wet=0.35)
    save_call("owl", owl(), wet=0.4, tail=1.8)
    for k in range(2):
        save_call(f"frog_{k}", frog(), wet=0.2)
    save_call("rustle", rustle(), wet=0.1)
    for k in range(3):
        save_call(f"anvil_{k}", anvil(), wet=0.2)
    print("ambiance :", sorted(p.stem for p in OUT.glob("*.ogg")))


if __name__ == "__main__":
    main()
