# /// script
# requires-python = ">=3.12"
# dependencies = ["numpy", "soundfile"]
# ///
"""Musiques du jeu, synthétisées de zéro. Les bruitages, eux, sont montés à partir de
vraies prises de son libres : voir sfxbank.py.

Instruments additifs (harpe, luth, flûte, cordes, célesta, accordéon, cuivres,
tambours), réverbération par convolution, boucles sans couture : chaque
morceau est rendu deux fois de suite et l'on garde la seconde, qui contient
déjà la queue de réverbération de la première.

Usage : uv run tools/audiogen/audiogen.py [music]
"""

import re
import sys
from functools import lru_cache
from pathlib import Path

import numpy as np
import soundfile as sf

SR = 44100
ROOT = Path(__file__).resolve().parents[2]
MUSIC = ROOT / "assets" / "audio" / "music"
RNG = np.random.default_rng(7)

NOTE = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def midi(name) -> int:
    if isinstance(name, (int, np.integer)):
        return int(name)
    m = re.fullmatch(r"([A-G])([#b]?)(-?\d)", name)
    base = NOTE[m.group(1)] + {"#": 1, "b": -1, "": 0}[m.group(2)]
    return base + 12 * (int(m.group(3)) + 1)


def hz(m) -> float:
    return 440.0 * 2 ** ((midi(m) - 69) / 12)


def t_axis(seconds: float) -> np.ndarray:
    return np.arange(int(seconds * SR)) / SR


def env_adsr(n, attack, release, total):
    """Montée, maintien, chute : enveloppe de `total` secondes, chute comprise."""
    t = np.arange(n) / SR
    env = np.clip(t / max(attack, 1e-4), 0, 1)
    hold = total - release
    env *= np.clip(1 - (t - hold) / max(release, 1e-4), 0, 1)
    return env


def lowpass_noise(n, cutoff, high=None):
    noise = RNG.standard_normal(n)
    spectrum = np.fft.rfft(noise)
    freqs = np.fft.rfftfreq(n, 1 / SR)
    mask = np.exp(-(freqs / cutoff) ** 2)
    if high is not None:
        mask *= 1 - np.exp(-(freqs / high) ** 2)
    return np.fft.irfft(spectrum * mask, n)


# --- Instruments -----------------------------------------------------------

@lru_cache(maxsize=4096)
def pluck(m, dur, bright=1.0, decay=1.4, harmonics=16):
    """Corde pincée : harmoniques qui s'éteignent d'autant plus vite qu'elles sont aiguës."""
    f = hz(m)
    length = min(dur + 1.8, 4.0)
    t = t_axis(length)
    out = np.zeros_like(t)
    for k in range(1, harmonics + 1):
        fk = k * f * np.sqrt(1 + 0.0003 * k * k)
        if fk > SR / 2.2:
            break
        amp = (1 / k ** 1.25) * (bright if k > 1 else 1.0) ** (k - 1) ** 0.5
        out += amp * np.exp(-t * decay * (1 + 0.55 * (k - 1))) * np.sin(2 * np.pi * fk * t + RNG.uniform(0, 0.3))
    out *= np.clip(t / 0.004, 0, 1)
    damp = np.clip(1 - (t - dur - 0.6) / 1.2, 0, 1)
    return out * damp * 0.5


def harp(m, dur, vel=1.0):
    return pluck(midi(m), round(dur, 3), 0.85, 1.1) * vel


def lute(m, dur, vel=1.0):
    return pluck(midi(m), round(dur, 3), 1.15, 2.4, 20) * vel


@lru_cache(maxsize=2048)
def _flute(m, dur):
    f = hz(m)
    total = dur + 0.18
    t = t_axis(total)
    vib = 1 + 0.0045 * np.sin(2 * np.pi * 5.2 * t) * np.clip((t - 0.18) / 0.3, 0, 1)
    phase = 2 * np.pi * f * np.cumsum(vib) / SR
    tone = np.sin(phase) + 0.32 * np.sin(2 * phase) + 0.11 * np.sin(3 * phase) + 0.04 * np.sin(4 * phase)
    breath = lowpass_noise(len(t), 3200, 900) * 0.05
    env = env_adsr(len(t), 0.07, 0.16, total)
    swell = 0.85 + 0.15 * np.clip(t / max(dur, 0.1), 0, 1)
    return (tone + breath) * env * swell * 0.33


def flute(m, dur, vel=1.0):
    return _flute(midi(m), round(dur, 3)) * vel


@lru_cache(maxsize=2048)
def _pad(m, dur, bright):
    f = hz(m)
    total = dur + 1.0
    t = t_axis(total)
    out = np.zeros_like(t)
    for detune in (-0.006, 0.0, 0.0065):
        phase0 = RNG.uniform(0, 2 * np.pi)
        for k in range(1, 11):
            if k * f > 9000:
                break
            out += (1 / k) * np.exp(-k / bright) * np.sin(2 * np.pi * f * (1 + detune) * k * t + phase0 * k)
    env = env_adsr(len(t), 0.55, 1.0, total)
    return out * env * 0.09


def pad(m, dur, vel=1.0, bright=3.5):
    return _pad(midi(m), round(dur, 3), bright) * vel


@lru_cache(maxsize=2048)
def _bell(m, dur, ratio, index, decay):
    f = hz(m)
    total = min(dur + 2.5, 4.0)
    t = t_axis(total)
    mod = index * np.exp(-t * 5) * np.sin(2 * np.pi * f * ratio * t)
    tone = np.sin(2 * np.pi * f * t + mod) * np.exp(-t * decay)
    return tone * np.clip(t / 0.002, 0, 1) * 0.3


def celesta(m, dur, vel=1.0):
    return _bell(midi(m), round(dur, 3), 4.0, 1.6, 2.2) * vel


def bell(m, dur, vel=1.0):
    return _bell(midi(m), round(dur, 3), 1.41, 3.0, 1.2) * vel


@lru_cache(maxsize=2048)
def _bass(m, dur):
    f = hz(m)
    total = dur + 0.25
    t = t_axis(total)
    tone = np.sin(2 * np.pi * f * t) + 0.35 * np.sin(4 * np.pi * f * t) + 0.08 * np.sin(6 * np.pi * f * t)
    env = np.exp(-t * 1.3) * np.clip(t / 0.006, 0, 1) * np.clip(1 - (t - dur) / 0.25, 0, 1)
    return tone * env * 0.42


def bass(m, dur, vel=1.0):
    return _bass(midi(m), round(dur, 3)) * vel


@lru_cache(maxsize=2048)
def _reed(m, dur):
    f = hz(m)
    total = dur + 0.1
    t = t_axis(total)
    amps = [1, 0.55, 0.62, 0.3, 0.33, 0.18, 0.15, 0.08, 0.07]
    out = np.zeros_like(t)
    for detune in (-0.0045, 0.0045):
        for k, a in enumerate(amps, 1):
            out += a * np.sin(2 * np.pi * f * (1 + detune) * k * t)
    env = env_adsr(len(t), 0.035, 0.1, total)
    return out * env * 0.09


def accordion(m, dur, vel=1.0):
    return _reed(midi(m), round(dur, 3)) * vel


@lru_cache(maxsize=2048)
def _brass(m, dur):
    f = hz(m)
    total = dur + 0.15
    t = t_axis(total)
    bright = 2 + 9 * np.clip(t / 0.12, 0, 1) * np.exp(-t * 0.6)
    out = np.zeros_like(t)
    for k in range(1, 14):
        if k * f > 8000:
            break
        out += (1 / k) * np.exp(-k / bright) * np.sin(2 * np.pi * f * k * t)
    env = env_adsr(len(t), 0.05, 0.15, total)
    return out * env * 0.26


def brass(m, dur, vel=1.0):
    return _brass(midi(m), round(dur, 3)) * vel


@lru_cache(maxsize=2048)
def _strings_short(m, dur):
    f = hz(m)
    total = dur + 0.12
    t = t_axis(total)
    out = np.zeros_like(t)
    for detune in (-0.004, 0.004):
        for k in range(1, 12):
            if k * f > 9000:
                break
            out += (1 / k) * np.exp(-k / 4) * np.sin(2 * np.pi * f * (1 + detune) * k * t)
    env = np.clip(t / 0.008, 0, 1) * np.exp(-t * 7) * np.clip(1 - (t - dur) / 0.12, 0, 1)
    return out * env * 0.22


def strings_short(m, dur, vel=1.0):
    return _strings_short(midi(m), round(dur, 3)) * vel


def taiko(vel=1.0, pitch=1.0):
    t = t_axis(0.9)
    freq = (55 + 90 * np.exp(-t * 18)) * pitch
    body = np.sin(2 * np.pi * np.cumsum(freq) / SR) * np.exp(-t * 5.5)
    skin = lowpass_noise(len(t), 1400) * np.exp(-t * 30) * 0.5
    return (body + skin) * vel * 0.8


def tambourine(vel=1.0):
    t = t_axis(0.16)
    jingle = lowpass_noise(len(t), 12000, 5000) * np.exp(-t * 28)
    return jingle * vel * 0.25


def shaker(vel=1.0):
    t = t_axis(0.08)
    return lowpass_noise(len(t), 9000, 3500) * np.exp(-t * 45) * vel * 0.15


# --- Mixage --------------------------------------------------------------------

class Mix:
    def __init__(self, seconds):
        self.left = np.zeros(int(seconds * SR) + SR * 5)
        self.right = np.zeros_like(self.left)

    def add(self, signal, at, pan=0.0, gain=1.0):
        start = int(at * SR)
        end = min(start + len(signal), len(self.left))
        if end <= start:
            return
        angle = (pan + 1) * np.pi / 4
        self.left[start:end] += signal[: end - start] * np.cos(angle) * gain
        self.right[start:end] += signal[: end - start] * np.sin(angle) * gain


def reverb(left, right, seconds=2.4, wet=0.24):
    n = int(seconds * SR)
    t = np.arange(n) / SR
    tails = []
    for seed in (1, 2):
        rng = np.random.default_rng(seed)
        ir = rng.standard_normal(n) * np.exp(-t * 6.9 / seconds)
        ir[: int(0.012 * SR)] = 0
        # Les aigus s'éteignent plus vite que les graves.
        spectrum = np.fft.rfft(ir)
        freqs = np.fft.rfftfreq(n, 1 / SR)
        ir = np.fft.irfft(spectrum / (1 + (freqs / 5000) ** 2), n)
        ir /= np.sqrt(np.sum(ir ** 2))
        tails.append(ir)
    size = 1 << int(np.ceil(np.log2(len(left) + n)))
    out = []
    for signal, ir in zip((left, right), tails):
        wet_signal = np.fft.irfft(np.fft.rfft(signal, size) * np.fft.rfft(ir, size), size)[: len(signal)]
        out.append(signal + wet_signal * wet)
    return out


def master(left, right, peak=0.72):
    stereo = np.stack([left, right], axis=1)
    level = np.percentile(np.abs(stereo), 99.9) or 1.0
    stereo = np.tanh(stereo / level * 0.9) / np.tanh(0.9) * peak
    return stereo.astype(np.float32)


def render_loop(name, seconds, compose, wet=0.24):
    """Rend deux passages et garde le second : la boucle se raccorde avec sa réverbération."""
    mix = Mix(seconds * 2)
    for offset in (0.0, seconds):
        compose(mix, offset)
    left, right = reverb(mix.left, mix.right, wet=wet)
    start = int(seconds * SR)
    stereo = master(left[start:start + int(seconds * SR)], right[start:start + int(seconds * SR)])
    MUSIC.mkdir(parents=True, exist_ok=True)
    sf.write(MUSIC / f"{name}.ogg", stereo, SR, format="OGG", subtype="VORBIS")
    print(f"musique {name} : {seconds:.1f} s")


# --- Écriture ------------------------------------------------------------------

CHORDS = {
    "D": ["D3", "F#3", "A3"], "Bm": ["B2", "D3", "F#3"], "G": ["G2", "B2", "D3"], "A": ["A2", "C#3", "E3"],
    "Em": ["E3", "G3", "B3"], "F#m": ["F#2", "A2", "C#3"], "Am": ["A2", "C3", "E3"], "F": ["F2", "A2", "C3"],
    "C": ["C3", "E3", "G3"], "Dm": ["D3", "F3", "A3"], "E": ["E2", "G#2", "B2"], "Dmaj": ["D3", "F#3", "A3"],
    "Bb": ["Bb2", "D3", "F3"], "Gm": ["G2", "Bb2", "D3"],
}


def up(note, octaves=1):
    return midi(note) + 12 * octaves


def play_melody(mix, offset, beat, start_beat, notes, instrument, pan=0.0, gain=1.0, octave=0, legato=0.95):
    position = start_beat
    for note, length in notes:
        if note != "-":
            mix.add(instrument(up(note, octave), length * beat * legato), offset + position * beat, pan, gain)
        position += length
    return position


def village(mix, offset, title=False):
    """Brumeval : ré majeur, 6/8, une chanson de village au bord de l'eau."""
    beat = 0.30  # une croche
    bar = 6
    a_chords = ["D", "Bm", "G", "A", "D", "Bm", "Em", "A"]
    b_chords = ["G", "A", "F#m", "Bm", "G", "A", "D", "D"]
    a_melody = [("F#4", 2), ("A4", 1), ("D5", 2), ("C#5", 1), ("B4", 3), ("A4", 2), ("F#4", 1),
                ("G4", 2), ("B4", 1), ("D5", 2), ("B4", 1), ("A4", 4), ("G4", 1), ("E4", 1),
                ("F#4", 2), ("A4", 1), ("D5", 2), ("E5", 1), ("F#5", 3), ("E5", 2), ("D5", 1),
                ("E5", 2), ("D5", 1), ("B4", 2), ("G4", 1), ("A4", 6)]
    b_melody = [("D5", 3), ("B4", 2), ("D5", 1), ("E5", 3), ("C#5", 2), ("A4", 1),
                ("F#5", 2), ("E5", 1), ("C#5", 2), ("A4", 1), ("B4", 4), ("C#5", 1), ("D5", 1),
                ("E5", 2), ("D5", 1), ("B4", 2), ("G4", 1), ("A4", 2), ("B4", 1), ("C#5", 2), ("E5", 1),
                ("D5", 6), ("-", 3), ("A4", 1), ("B4", 1), ("C#5", 1)]
    form = [(a_chords, a_melody, "flute"), (b_chords, b_melody, "flute"), (a_chords, a_melody, "celesta"), (b_chords, b_melody, "both")]
    if title:
        form = [(a_chords, a_melody, "celesta"), (b_chords, b_melody, "flute")]
    pattern = [0, 1, 2, 3, 2, 1]
    for section, (chords, melody, lead) in enumerate(form):
        start = section * 8 * bar
        for i, name in enumerate(chords):
            tones = [midi(n) for n in CHORDS[name]]
            arp = [tones[0], tones[1] + 12 if tones[1] < tones[0] + 12 else tones[1], tones[2] + 12, tones[1] + 12, tones[2] + 12, tones[0] + 12]
            bar_start = (start + i * bar) * beat
            for k, idx in enumerate(pattern):
                note = arp[[0, 1, 2, 4, 3, 5][k]]
                mix.add(harp(note, beat * 1.6, 0.55 if k else 0.7), offset + bar_start + k * beat, pan=-0.25 + 0.1 * k)
            mix.add(bass(tones[0] - 12, beat * 2.8, 0.9), offset + bar_start, 0.0)
            mix.add(bass(tones[0] - 12 + 7, beat * 2.6, 0.6), offset + bar_start + 3 * beat, 0.0)
            mix.add(pad(tones[1] + 12, bar * beat, 0.35 if section % 2 == 0 else 0.6), offset + bar_start, 0.4)
            mix.add(pad(tones[2] + 12, bar * beat, 0.3 if section % 2 == 0 else 0.55), offset + bar_start, -0.4)
            if section % 2 == 1 and not title:
                mix.add(tambourine(0.6), offset + bar_start, 0.5)
                mix.add(tambourine(0.35), offset + bar_start + 3 * beat, 0.5)
        if lead in ("flute", "both"):
            play_melody(mix, offset, beat, start, melody, flute, pan=0.1, gain=1.0)
        if lead in ("celesta", "both"):
            play_melody(mix, offset, beat, start, melody, celesta, pan=-0.15, gain=0.8 if lead == "both" else 1.0, octave=1)


def forest(mix, offset):
    """Bois de la Brume : la dorien, lent, harpe en vagues et célesta lointain."""
    beat = 0.82
    chords = ["Am", "Dmaj", "Am", "G", "F", "C", "Dm", "E"]
    melody = [("E5", 2), ("D5", 1), ("C5", 1), ("A4", 3), ("B4", 1), ("C5", 2), ("B4", 1), ("A4", 1), ("G4", 4),
              ("A4", 2), ("C5", 1), ("F5", 1), ("E5", 3), ("D5", 1), ("D5", 2), ("F5", 1), ("E5", 1), ("E5", 4)]
    for section in range(2):
        for i, name in enumerate(chords):
            tones = [midi(n) for n in CHORDS[name]]
            bar_start = (section * 32 + i * 4) * beat
            wave = [tones[0], tones[1] + 12, tones[2] + 12, tones[0] + 24, tones[2] + 12, tones[1] + 12, tones[0] + 12, tones[1] + 12]
            for k, note in enumerate(wave):
                mix.add(harp(note, beat * 1.2, 0.45 + 0.1 * (k == 0)), offset + bar_start + k * beat * 0.5, pan=-0.35 + 0.1 * k)
            mix.add(pad(tones[0] - 12, 4 * beat, 0.8, 2.5), offset + bar_start, 0.0)
            mix.add(pad(tones[2], 4 * beat, 0.45, 2.5), offset + bar_start, 0.3)
            if section == 1:
                for k, note in enumerate([tones[2] + 24, tones[1] + 24, tones[0] + 24, tones[1] + 24]):
                    mix.add(celesta(note, beat, 0.5), offset + bar_start + (k + 0.5) * beat, pan=0.5 - 0.3 * k)
        if section == 0:
            play_melody(mix, offset, beat, 0, melody, flute, pan=0.15, gain=0.9)
        else:
            play_melody(mix, offset, beat, 32, melody[:9], flute, pan=-0.2, gain=0.55, octave=-1)


def inn(mix, offset):
    """Au Héron Gris : valse en sol, luth et accordéon."""
    beat = 0.44
    a = ["G", "G", "C", "G", "D", "D", "G", "G"]
    b = ["Em", "C", "G", "D", "C", "D", "G", "G"]
    a_mel = [("B4", 2), ("D5", 1), ("G5", 2), ("F#5", 1), ("E5", 2), ("C5", 1), ("D5", 3),
             ("A4", 2), ("B4", 1), ("C5", 1), ("B4", 1), ("A4", 1), ("B4", 2), ("A4", 1), ("G4", 3)]
    b_mel = [("E5", 2), ("F#5", 1), ("G5", 2), ("E5", 1), ("D5", 2), ("B4", 1), ("A4", 3),
             ("C5", 2), ("E5", 1), ("D5", 1), ("C5", 1), ("A4", 1), ("G4", 2), ("B4", 1), ("G4", 3)]
    chords_d = dict(CHORDS, D=["D3", "F#3", "A3"])
    for section, (chords, mel) in enumerate([(a, a_mel), (b, b_mel), (a, a_mel), (b, b_mel)]):
        start = section * 24
        for i, name in enumerate(chords):
            tones = [midi(n) for n in chords_d[name]]
            bar_start = (start + i * 3) * beat
            mix.add(bass(tones[0] - 12, beat * 0.9, 0.9), offset + bar_start, 0.0)
            for k in (1, 2):
                for note in tones:
                    mix.add(lute(note + 12, beat * 0.5, 0.32), offset + bar_start + k * beat, pan=-0.3)
            if section >= 2:
                mix.add(tambourine(0.45), offset + bar_start, 0.5)
                mix.add(shaker(0.5), offset + bar_start + beat, 0.4)
                mix.add(shaker(0.5), offset + bar_start + 2 * beat, 0.4)
        play_melody(mix, offset, beat, start, mel, accordion, pan=0.2, gain=1.0)
        if section >= 2:
            play_melody(mix, offset, beat, start, mel, lute, pan=-0.1, gain=0.5, octave=1)


def boss(mix, offset):
    """Le Gardien moussu : ré mineur, tambours, cordes en ostinato, cuivres."""
    beat = 0.43
    chords = ["Dm", "Bb", "C", "A"] * 4
    mel1 = [("D5", 2), ("F5", 1), ("E5", 1), ("D5", 2), ("C5", 2), ("Bb4", 2), ("C5", 1), ("D5", 1), ("A4", 4)]
    mel2 = [("F5", 2), ("G5", 1), ("A5", 1), ("Bb5", 2), ("A5", 2), ("G5", 1), ("F5", 1), ("E5", 1), ("C#5", 1), ("D5", 4)]
    for i, name in enumerate(chords):
        tones = [midi(n) for n in CHORDS[name]]
        if name == "A":
            tones = [midi("A2"), midi("C#3"), midi("E3")]
        bar_start = i * 4 * beat
        ostinato = [tones[0], tones[0], tones[1], tones[0], tones[2], tones[0], tones[1], tones[0]]
        for k, note in enumerate(ostinato):
            mix.add(strings_short(note + 12, beat * 0.45, 0.85 if k % 2 == 0 else 0.6), offset + bar_start + k * beat * 0.5, pan=-0.3)
        for k, (hit, vel) in enumerate([(0, 1.0), (1.5, 0.6), (2, 0.9), (3, 0.7), (3.5, 0.5)]):
            mix.add(taiko(vel, 1.0 if k != 1 else 1.3), offset + bar_start + hit * beat, pan=0.1 * (k - 2))
        mix.add(bass(tones[0] - 12, beat * 3.6, 1.0), offset + bar_start, 0.0)
        if 8 <= i < 12:
            mix.add(pad(tones[0] + 12, 4 * beat, 0.7, 4.0), offset + bar_start, -0.3)
            mix.add(pad(tones[2] + 12, 4 * beat, 0.6, 4.0), offset + bar_start, 0.3)
    play_melody(mix, offset, beat, 16, mel1, brass, pan=0.15, gain=1.0)
    play_melody(mix, offset, beat, 48, mel2, brass, pan=0.15, gain=1.0)
    play_melody(mix, offset, beat, 48, mel2, brass, pan=-0.15, gain=0.5, octave=-1)


def rain():
    """Pluie en boucle : bruit filtré, gouttes éparses, fondu circulaire pour raccorder."""
    seconds = 8.0
    n = int(seconds * SR)
    left = lowpass_noise(n, 5000, 400) * 0.5
    right = lowpass_noise(n, 5000, 400) * 0.5
    for _ in range(260):
        at = int(RNG.uniform(0, seconds - 0.05) * SR)
        drop = lowpass_noise(1200, 9000, 2500) * np.exp(-np.arange(1200) / 120) * RNG.uniform(0.3, 1.0)
        target = left if RNG.random() < 0.5 else right
        target[at:at + 1200] += drop
    fade = int(0.5 * SR)
    for ch in (left, right):
        ramp = np.linspace(0, 1, fade)
        ch[:fade] = ch[:fade] * ramp + ch[-fade:] * (1 - ramp)
    stereo = np.stack([left[:-fade], right[:-fade]], axis=1)
    stereo = stereo / np.abs(stereo).max() * 0.6
    sf.write(MUSIC / "rain.ogg", stereo.astype(np.float32), SR, format="OGG", subtype="VORBIS")
    print("ambiance pluie")


def music():
    rain()
    render_loop("village", 32 * 6 * 0.30, village)
    render_loop("title", 16 * 6 * 0.30, lambda m, o: village(m, o, title=True), wet=0.3)
    render_loop("forest", 64 * 0.82, forest, wet=0.34)
    render_loop("inn", 96 * 0.44, inn, wet=0.18)
    render_loop("boss", 64 * 0.43, boss, wet=0.2)


if __name__ == "__main__":
    targets = sys.argv[1:] or ["music"]
    if "music" in targets:
        music()
