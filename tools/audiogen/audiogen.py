# /// script
# requires-python = ">=3.12"
# dependencies = ["numpy", "soundfile"]
# ///
"""Musiques et bruitages du jeu, synthétisés de zéro.

Instruments additifs (harpe, luth, flûte, cordes, célesta, accordéon, cuivres,
tambours), réverbération par convolution, boucles sans couture : chaque
morceau est rendu deux fois de suite et l'on garde la seconde, qui contient
déjà la queue de réverbération de la première.

Usage : uv run tools/audiogen/audiogen.py [music] [sfx]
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
SFX = ROOT / "assets" / "audio" / "sfx"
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


# --- Bruitages -----------------------------------------------------------------

def save_sfx(name, mono, wet=0.12, seconds=1.0, limit=None):
    pad_len = int(seconds * SR)
    mono = np.concatenate([mono, np.zeros(pad_len)])
    left, right = reverb(mono.copy(), mono.copy(), seconds=seconds, wet=wet)
    stereo = np.stack([left, right], axis=1)
    peak = np.max(np.abs(stereo)) or 1.0
    stereo = stereo / peak * 0.85
    # Coupe le silence de fin.
    energy = np.abs(stereo).max(axis=1)
    last = np.nonzero(energy > 0.002)[0]
    stereo = stereo[: (last[-1] + 1 if len(last) else len(stereo))]
    if limit is not None and len(stereo) > int(limit * SR):
        # Queue de réverbération écourtée : un son fréquent ne doit pas s'empiler.
        stereo = stereo[: int(limit * SR)].copy()
        fade = int(limit * SR * 0.35)
        stereo[-fade:] *= np.linspace(1.0, 0.0, fade)[:, None] ** 2
    SFX.mkdir(parents=True, exist_ok=True)
    sf.write(SFX / f"{name}.ogg", stereo.astype(np.float32), SR, format="OGG", subtype="VORBIS")


def whoosh(length, low, high, gain=1.0):
    n = int(length * SR)
    t = np.arange(n) / SR
    noise = RNG.standard_normal(n)
    out = np.zeros(n)
    chunk = 512
    for i in range(0, n, chunk):
        part = noise[i:i + chunk]
        progress = i / n
        center = low + (high - low) * np.sin(np.pi * progress)
        spectrum = np.fft.rfft(part, chunk)
        freqs = np.fft.rfftfreq(chunk, 1 / SR)
        mask = np.exp(-((freqs - center) / (center * 0.6)) ** 2)
        out[i:i + len(part)] = np.fft.irfft(spectrum * mask, chunk)[: len(part)]
    env = np.sin(np.pi * np.clip(t / length, 0, 1)) ** 1.5
    return out * env * gain


def thump(freq=110, length=0.25, drop=2.0):
    t = t_axis(length)
    f = freq * (1 + drop * np.exp(-t * 30))
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 14)


def click(length=0.03):
    t = t_axis(length)
    return lowpass_noise(len(t), 6000, 1500) * np.exp(-t * 120)


def tone(freq, length, kind="sine", decay=8.0, attack=0.004):
    t = t_axis(length)
    if kind == "square":
        wave = np.sign(np.sin(2 * np.pi * freq * t)) * 0.5
    elif kind == "tri":
        wave = 2 / np.pi * np.arcsin(np.sin(2 * np.pi * freq * t))
    else:
        wave = np.sin(2 * np.pi * freq * t)
    return wave * np.exp(-t * decay) * np.clip(t / attack, 0, 1)


def seq(*parts):
    """Assemble des sons décalés : (décalage en secondes, signal)."""
    length = max(int(o * SR) + len(s) for o, s in parts)
    out = np.zeros(length)
    for o, s in parts:
        start = int(o * SR)
        out[start:start + len(s)] += s
    return out


def sfx():
    save_sfx("swing", whoosh(0.17, 900, 3200, 0.9), 0.05, 0.3)
    save_sfx("swing_heavy", seq((0, whoosh(0.32, 350, 1500)), (0.02, thump(70, 0.2) * 0.3)), 0.06, 0.4)
    save_sfx("dodge", whoosh(0.2, 1500, 4500, 0.7), 0.05, 0.3)
    save_sfx("enemy_attack", seq((0, whoosh(0.22, 500, 1800)), (0, tone(180, 0.18, "tri", 10) * 0.25)), 0.05, 0.3)
    save_sfx("hit", seq((0, thump(120, 0.2) * 0.9), (0, click(0.05) * 0.8), (0.005, lowpass_noise(int(0.08 * SR), 3000) * np.exp(-t_axis(0.08) * 40) * 0.6)), 0.06, 0.4)
    save_sfx("crit", seq((0, thump(110, 0.25)), (0, click(0.06)), (0.01, bell(84, 0.3) * 0.9)), 0.12, 0.6)
    save_sfx("hit_weak", seq((0, thump(130, 0.2)), (0, click(0.05)), (0.0, celesta(91, 0.2) * 1.2), (0.05, celesta(96, 0.2) * 0.8)), 0.15, 0.6)
    shards = [(RNG.uniform(0, 0.25), _bell(int(RNG.integers(88, 104)), 0.1, 3.7, 2.5, 7.0) * RNG.uniform(0.4, 0.9)) for _ in range(14)]
    save_sfx("break", seq((0, thump(60, 0.6, 3.0) * 1.2), (0, lowpass_noise(int(0.4 * SR), 8000, 1500) * np.exp(-t_axis(0.4) * 9) * 0.8), *shards), 0.25, 1.2)
    save_sfx("hurt", seq((0, thump(90, 0.3) * 1.0), (0, tone(150, 0.2, "tri", 14) * 0.4), (0, click(0.05))), 0.05, 0.3)
    save_sfx("enemy_die", seq((0, whoosh(0.5, 2500, 400, 0.8)), (0, thump(80, 0.4) * 0.5), (0.1, celesta(76, 0.3) * 0.4)), 0.2, 0.8)
    save_sfx("heal", seq(*[(i * 0.07, celesta(m, 0.4) * 0.8) for i, m in enumerate([72, 76, 79, 84, 88])]), 0.3, 1.2)
    save_sfx("cast", seq((0, whoosh(0.4, 800, 5000, 0.4)), *[(i * 0.04, _bell(m, 0.2, 2.0, 1.0, 6.0) * 0.5) for i, m in enumerate([79, 83, 86, 91])]), 0.25, 0.8)
    save_sfx("shoot", seq((0, pluck(45, 0.15, 1.3, 9.0) * 1.6), (0.01, whoosh(0.18, 2000, 5000, 0.5))), 0.05, 0.3)
    fire_n = int(0.6 * SR)
    crackle = lowpass_noise(fire_n, 2500, 200) * np.exp(-t_axis(0.6) * 4)
    pops = np.zeros(fire_n)
    for _ in range(12):
        p = int(RNG.uniform(0, 0.5) * SR)
        pops[p:p + 200] += RNG.uniform(0.3, 1) * np.exp(-np.arange(200) / 30)
    save_sfx("fire", crackle + pops * 0.6, 0.1, 0.5)
    save_sfx("ice", seq(*[(RNG.uniform(0, 0.15), _bell(int(RNG.integers(93, 106)), 0.1, 5.2, 2.0, 5.0) * 0.7) for _ in range(8)], (0, whoosh(0.3, 3000, 7000, 0.4))), 0.3, 0.8)
    save_sfx("lightning", seq((0, lowpass_noise(int(0.35 * SR), 9000, 300) * np.exp(-t_axis(0.35) * 10) * 1.2), (0.02, thump(50, 0.6, 1.0))), 0.3, 1.0)
    save_sfx("wind", whoosh(0.6, 400, 1800, 1.0), 0.2, 0.6)
    save_sfx("light", seq(*[(i * 0.05, bell(m, 0.5) * 0.6) for i, m in enumerate([79, 86, 91])]), 0.35, 1.2)
    save_sfx("boost", seq(*[(i * 0.045, tone(440 * 2 ** (n / 12), 0.2, "tri", 10) * 0.5) for i, n in enumerate([0, 4, 7, 12])]), 0.15, 0.5)
    save_sfx("cursor", tone(1320, 0.05, "square", 40) * 0.35, 0.02, 0.1)
    save_sfx("confirm", seq((0, tone(988, 0.08, "square", 30) * 0.3), (0.06, tone(1480, 0.14, "square", 22) * 0.3)), 0.05, 0.2)
    save_sfx("cancel", seq((0, tone(740, 0.08, "square", 30) * 0.3), (0.06, tone(494, 0.12, "square", 22) * 0.3)), 0.05, 0.2)
    save_sfx("open", seq((0, whoosh(0.18, 1200, 3000, 0.4)), (0.05, celesta(84, 0.2) * 0.6)), 0.12, 0.4)
    save_sfx("unlock", seq(*[(i * 0.06, celesta(m, 0.5) * 0.7) for i, m in enumerate([79, 83, 86, 91])], (0.25, bell(91, 0.6) * 0.5)), 0.3, 1.0)
    save_sfx("talk", tone(880, 0.04, "tri", 50) * 0.5, 0.02, 0.1)
    save_sfx("door", seq((0, thump(95, 0.25, 0.6) * 0.9), (0, click(0.04) * 0.6), (0.03, lowpass_noise(int(0.25 * SR), 1200, 300) * np.exp(-t_axis(0.25) * 12) * 0.4)), 0.15, 0.4)
    fanfare = [(0.0, 67, 0.12), (0.12, 71, 0.12), (0.24, 74, 0.12), (0.36, 79, 0.5)]
    save_sfx("level_up", seq(*[(o, brass(m, d) * 0.9) for o, m, d in fanfare], *[(o, celesta(m + 12, d) * 0.5) for o, m, d in fanfare]), 0.3, 1.0)
    print("bruitages :", len(list(SFX.glob("*.ogg"))))


def metal(freq, length, decay=6.0, partials=(1.0, 2.76, 5.40, 8.93), amps=(1.0, 0.6, 0.4, 0.22)):
    """Résonance métallique : partiels inharmoniques (plaque, lame), les aigus s'éteignent plus vite."""
    t = t_axis(length)
    out = np.zeros(len(t))
    for i, (ratio, amp) in enumerate(zip(partials, amps)):
        out += np.sin(2 * np.pi * freq * ratio * t + i) * amp * np.exp(-t * decay * (1 + i * 0.6))
    return out * np.clip(t / 0.002, 0, 1)


def creak(length, rate0, rate1, pitch0, pitch1):
    """Grincement (corde d'arc, bois) : frottements dont la cadence accélère, sur une plainte grave."""
    n = int(length * SR)
    t = np.arange(n) / SR
    rate = rate0 + (rate1 - rate0) * t / length
    phase = np.cumsum(rate) / SR
    ticks = np.zeros(n)
    edges = np.nonzero(np.diff(np.floor(phase)) > 0)[0]
    for e in edges:
        burst = lowpass_noise(220, 2600, 500) * np.exp(-np.arange(220) / 40)
        ticks[e:e + 220] += burst[: max(0, min(220, n - e))]
    groan = np.sin(2 * np.pi * np.cumsum(pitch0 + (pitch1 - pitch0) * t / length) / SR)
    groan *= 0.25 * (1 + 0.3 * np.sin(2 * np.pi * 7 * t))
    env = np.clip(t / 0.05, 0, 1) * np.clip((length - t) / 0.06, 0, 1)
    return (ticks * 0.8 + groan) * env


def class_sfx():
    """Bruitages des mécaniques de classe. Chaque geste a une signature reconnaissable :
    la charge monte par paliers, le tir parfait tinte haut et court, la parade sonne
    plus clair et plus longtemps qu'un simple blocage."""
    # Lame : trois paliers de charge, de plus en plus aigus ; le dernier gronde.
    for level, (note, extra) in enumerate(((64, 0.0), (69, 0.0), (76, 1.0)), start=1):
        parts = [(0, click(0.03) * 0.6), (0, tone(hz(note), 0.28, "tri", 9) * 0.6), (0.01, metal(hz(note + 12), 0.4, 7.0) * 0.35)]
        if extra:
            parts += [(0, thump(55, 0.5, 1.5) * 0.8), (0.03, seq(*[(i * 0.03, celesta(m, 0.35) * 0.5) for i, m in enumerate((88, 91, 95))]))]
        save_sfx(f"charge_{level}", seq(*parts), 0.15 + 0.05 * level, 0.6, limit=1.4)
    # Arcaniste : la téléportation aspire puis claque ; la rune tinte, doublée à la quinte.
    zip_ = whoosh(0.16, 6000, 1200, 0.8)[::-1].copy()
    drop = np.sin(2 * np.pi * np.cumsum(np.linspace(1400, 300, int(0.14 * SR))) / SR) * np.exp(-t_axis(0.14) * 18)
    save_sfx("blink", seq((0, zip_), (0.12, drop * 0.5), (0.13, celesta(96, 0.25) * 0.5), (0.13, click(0.03) * 0.4)), 0.25, 0.6, limit=1.0)
    save_sfx("rune", seq((0, celesta(84, 0.5) * 0.7), (0.014, celesta(91, 0.45) * 0.35), (0.0, whoosh(0.22, 2500, 6000, 0.25))), 0.35, 0.8, limit=1.1)
    # Chasseur : la corde grince en se tendant ; le tir parfait tinte haut, avec la quinte.
    save_sfx("draw", creak(0.62, 14, 46, 95, 150), 0.08, 0.3)
    save_sfx("perfect", seq((0, bell(93, 0.5) * 0.8), (0.0, bell(100, 0.45) * 0.55), (0.02, tone(hz(105), 0.15, "sine", 20) * 0.3)), 0.3, 0.8, limit=1.4)
    # Clerc : la garde se lève, le blocage cogne, la parade sonne clair et longtemps.
    save_sfx("guard", seq((0, whoosh(0.18, 700, 2200, 0.5)), (0.1, thump(130, 0.15, 0.5) * 0.5), (0.1, metal(330, 0.25, 14.0) * 0.25)), 0.08, 0.3)
    save_sfx("block", seq((0, thump(150, 0.18, 1.0)), (0, click(0.04) * 0.9), (0, metal(260, 0.3, 11.0) * 0.5)), 0.08, 0.4)
    save_sfx("parry", seq((0, click(0.03)), (0, metal(620, 0.9, 3.2) * 0.9), (0, thump(120, 0.2) * 0.6),
                         (0.005, whoosh(0.12, 5000, 9000, 0.5)), (0.04, bell(98, 0.5) * 0.4)), 0.3, 1.0, limit=1.6)
    burst = [(i * 0.035, bell(m, 0.6) * 0.6) for i, m in enumerate((79, 83, 86, 91, 95))]
    save_sfx("seal_burst", seq((0, thump(70, 0.4, 2.0) * 0.9), (0, lowpass_noise(int(0.3 * SR), 7000, 1500) * np.exp(-t_axis(0.3) * 10) * 0.5), *burst), 0.35, 1.2, limit=1.8)
    print("bruitages de classe : charge_1-3, blink, rune, draw, perfect, guard, block, parry, seal_burst")


if __name__ == "__main__":
    targets = sys.argv[1:] or ["music", "sfx", "class_sfx"]
    if "sfx" in targets:
        sfx()
    if "class_sfx" in targets:
        class_sfx()
    if "music" in targets:
        music()
