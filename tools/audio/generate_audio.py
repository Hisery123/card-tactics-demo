"""Synthesises every audio asset of the demo: music, ambience and sound effects.

    <blender-venv>/bin/python tools/audio/generate_audio.py     (needs numpy + soundfile)

Everything is generated from code (oscillators, noise, envelopes, a small
convolution reverb), so the audio is original to this project and free of
third-party licences. Output: audio/music/*.ogg, audio/ambience/*.ogg,
audio/sfx/*.wav. Music and ambience are seamless loops (the reverb tail is
folded back onto the start). Deterministic.

To replace a sound, overwrite the file with the same name (or edit
resources/audio/audio_library.tres to point somewhere else).
"""

import os

import numpy as np
import soundfile as sf

SR = 44100
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(ROOT, "audio")
RNG = np.random.default_rng(42)
NOTE = {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11}


def hz(name):
    """'A3' -> frequency."""
    return 440.0 * 2 ** ((NOTE[name[:-1]] + 12 * (int(name[-1]) - 4) - 9) / 12.0)


def tone(freq, seconds, shape="sine", vibrato=0.0, harmonics=None):
    t = np.arange(int(seconds * SR)) / SR
    phase = 2 * np.pi * freq * t + (vibrato * np.sin(2 * np.pi * 5.2 * t) if vibrato else 0.0)
    if shape == "sine":
        return np.sin(phase)
    if shape == "tri":
        return 2 / np.pi * np.arcsin(np.sin(phase))
    if shape == "saw":
        return sum(np.sin(k * phase) / k for k in range(1, 12)) * 0.6
    if shape == "harm":
        return sum(a * np.sin(k * phase) for k, a in harmonics)
    raise ValueError(shape)


def env(n, attack, release, sustain=1.0, decay=0.0):
    out = np.full(n, sustain)
    a, d, r = int(attack * SR), int(decay * SR), int(release * SR)
    a, r = min(a, n), min(r, n)
    if a:
        out[:a] = np.linspace(0, 1, a)
    if d and a + d < n:
        out[a:a + d] = np.linspace(1, sustain, d)
    if r:
        out[n - r:] *= np.linspace(1, 0, r)
    return out


def lowpass(signal, cutoff, order=2):
    spectrum = np.fft.rfft(signal)
    freqs = np.fft.rfftfreq(len(signal), 1 / SR)
    return np.fft.irfft(spectrum / np.sqrt(1 + (freqs / cutoff) ** (2 * order)), len(signal))


def highpass(signal, cutoff, order=2):
    return signal - lowpass(signal, cutoff, order)


def noise(seconds):
    return RNG.uniform(-1, 1, int(seconds * SR))


def pluck(freq, seconds, bright=1.0):
    n = int(seconds * SR)
    t = np.arange(n) / SR
    return sum(np.sin(2 * np.pi * freq * k * t) * np.exp(-t * (2.2 + k * 1.6 / bright)) / k for k in range(1, 9)) * env(n, 0.003, 0.05)


def pad(freq, seconds):
    n = int(seconds * SR)
    raw = sum(tone(freq * d, seconds, "saw") for d in (0.996, 1.0, 1.004)) / 3
    return lowpass(raw, 900) * env(n, min(1.2, seconds * 0.3), min(1.5, seconds * 0.4))


def flute(freq, seconds):
    n = int(seconds * SR)
    breath = lowpass(noise(seconds), 3000) * 0.05
    return (tone(freq, seconds, "harm", vibrato=0.25, harmonics=[(1, 1.0), (2, 0.25), (3, 0.08)]) + breath) * env(n, 0.06, 0.12)


def bell(freq, seconds):
    n = int(seconds * SR)
    t = np.arange(n) / SR
    return sum(a * np.sin(2 * np.pi * freq * r * t) * np.exp(-t * d) for r, a, d in ((1, 1, 1.2), (2.76, 0.5, 2.0), (5.4, 0.25, 3.5), (8.9, 0.12, 5.0)))


def drum(seconds=0.5, pitch=70.0, snap=0.25):
    n = int(seconds * SR)
    t = np.arange(n) / SR
    body = np.sin(2 * np.pi * (pitch * t + 40 * (1 - np.exp(-t * 30)) / 30)) * np.exp(-t * 9)
    return body + lowpass(noise(seconds), 2500) * np.exp(-t * 40) * snap


def reverb(signal, seconds=1.8, mix=0.3, wrap=True):
    n = int(seconds * SR)
    impulse = RNG.normal(0, 1, n) * np.exp(-np.arange(n) / SR * (6.0 / seconds))
    impulse = lowpass(impulse, 5000)
    wet = np.fft.irfft(np.fft.rfft(signal, len(signal) + n) * np.fft.rfft(impulse, len(signal) + n), len(signal) + n)
    wet /= max(np.abs(wet).max(), 1e-9)
    dry = np.concatenate([signal, np.zeros(n)])
    out = dry * (1 - mix) + wet * mix * np.abs(signal).max()
    if wrap:                                  # fold the tail onto the start for a seamless loop
        out[:n] += out[len(signal):]
        out = out[:len(signal)]
    return out


class Track:
    def __init__(self, bpm, beats):
        self.beat = 60.0 / bpm
        self.n = int(beats * self.beat * SR)
        self.left = np.zeros(self.n)
        self.right = np.zeros(self.n)

    def add(self, sound, beat, gain=1.0, pan=0.0):
        start = int(beat * self.beat * SR)
        for channel, k in ((self.left, np.sqrt(0.5 * (1 - pan))), (self.right, np.sqrt(0.5 * (1 + pan)))):
            idx = (start + np.arange(len(sound))) % self.n          # notes that run past the end wrap around
            np.add.at(channel, idx, sound * gain * k * 1.4)

    def render(self, reverb_seconds=2.0, mix=0.28):
        stereo = np.stack([reverb(self.left, reverb_seconds, mix), reverb(self.right, reverb_seconds * 1.07, mix)], axis=1)
        return stereo / np.abs(stereo).max() * 0.8


def save(path, data, fmt):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    if fmt == "ogg":
        # libsndfile's Vorbis encoder can crash on one large write; feed it in blocks.
        with sf.SoundFile(path, "w", SR, data.shape[1], format="OGG", subtype="VORBIS") as handle:
            for start in range(0, len(data), 8192):
                handle.write(data[start:start + 8192])
    else:
        sf.write(path, data, SR, subtype="PCM_16")
    print("wrote %-34s %5.1fs %4d KB" % (os.path.relpath(path, ROOT), len(data) / SR, os.path.getsize(path) // 1024))


# ---------------------------------------------------------------------- music
def chords(track, progression, beats_per_chord, gain=0.12):
    for index, names in enumerate(progression):
        for name in names:
            track.add(pad(hz(name), beats_per_chord * track.beat * 1.15), index * beats_per_chord, gain)


def music_menu():
    t = Track(66, 64)
    progression = [("D3", "A3", "F4"), ("A#2", "F3", "D4"), ("F3", "C4", "A4"), ("C3", "G3", "E4")] * 2
    chords(t, progression, 8)
    arp = {0: ["D4", "F4", "A4", "D5", "A4", "F4", "A4", "D5"], 1: ["A#3", "D4", "F4", "A#4", "F4", "D4", "F4", "A#4"],
           2: ["F4", "A4", "C5", "F5", "C5", "A4", "C5", "F5"], 3: ["C4", "E4", "G4", "C5", "G4", "E4", "G4", "C5"]}
    for bar in range(8):
        for step, name in enumerate(arp[bar % 4]):
            t.add(pluck(hz(name), 2.2), bar * 8 + step, 0.16, pan=(-0.4 if step % 2 else 0.4))
    melody = [("A5", 16, 3), ("F5", 19, 1), ("D5", 20, 4), ("C5", 24, 3), ("D5", 27, 1), ("F5", 28, 4),
              ("A5", 48, 2), ("G5", 50, 2), ("F5", 52, 3), ("E5", 56, 2), ("C5", 58, 2), ("D5", 60, 4)]
    for name, beat, length in melody:
        t.add(flute(hz(name), length * t.beat), beat, 0.16)
    save(os.path.join(OUT, "music", "music_menu.ogg"), t.render(2.8, 0.35), "ogg")


def music_forest():
    t = Track(92, 96)
    progression = [("G3", "D4", "B4"), ("E3", "B3", "G4"), ("C3", "G3", "E4"), ("D3", "A3", "F#4")] * 3
    chords(t, progression, 8, 0.09)
    pattern = {0: ["G3", "D4", "G4", "B4"], 1: ["E3", "B3", "E4", "G4"], 2: ["C3", "G3", "C4", "E4"], 3: ["D3", "A3", "D4", "F#4"]}
    for bar in range(12):
        for step in range(8):
            t.add(pluck(hz(pattern[bar % 4][step % 4]), 1.6), bar * 8 + step, 0.15, pan=-0.3)
    tune = [("B4", 0, 1.5), ("D5", 1.5, 0.5), ("G5", 2, 2), ("E5", 4, 1), ("D5", 5, 1), ("B4", 6, 2),
            ("G4", 8, 1.5), ("B4", 9.5, 0.5), ("E5", 10, 2), ("D5", 12, 1), ("B4", 13, 1), ("G4", 14, 2),
            ("E5", 16, 1.5), ("G5", 17.5, 0.5), ("C5", 18, 2), ("D5", 20, 1), ("E5", 21, 1), ("G5", 22, 2),
            ("A5", 24, 2), ("F#5", 26, 2), ("D5", 28, 2), ("A4", 30, 2)]
    for start in (32, 64):
        for name, beat, length in tune:
            t.add(flute(hz(name), length * t.beat), start + beat, 0.15, pan=0.25)
    for beat in range(32, 96, 4):                       # soft hand drum
        t.add(drum(0.4, 95, 0.1), beat, 0.10)
        t.add(drum(0.25, 150, 0.3), beat + 2.5, 0.05)
    save(os.path.join(OUT, "music", "music_forest.ogg"), t.render(2.2, 0.3), "ogg")


def music_battle():
    t = Track(138, 64)
    roots = ["D2", "D2", "A#1", "C2"] * 2
    for bar, root in enumerate(roots):
        for step in range(16):                          # driving low strings
            name = root if step % 4 != 3 else root[:-1] + str(int(root[-1]) + 1)
            seconds = t.beat * 0.45
            stab = lowpass(tone(hz(name) * 2, seconds, "saw"), 1400) * env(int(seconds * SR), 0.005, 0.06)
            t.add(stab, bar * 8 + step * 0.5, 0.2, pan=-0.2)
        for beat in (0, 3, 4, 6.5):
            t.add(drum(0.5, 62, 0.25), bar * 8 + beat, 0.42)
        for beat in (2, 6):
            t.add(highpass(noise(0.18), 1800) * np.exp(-np.arange(int(0.18 * SR)) / SR * 28), bar * 8 + beat, 0.16, pan=0.3)
    brass = [("D4", 0, 3), ("F4", 3, 1), ("A4", 4, 4), ("G4", 8, 3), ("F4", 11, 1), ("D4", 12, 4),
             ("A#3", 16, 3), ("D4", 19, 1), ("F4", 20, 4), ("E4", 24, 2), ("G4", 26, 2), ("C5", 28, 4)]
    for start in (0, 32):
        for name, beat, length in brass:
            seconds = length * t.beat
            note = lowpass(tone(hz(name), seconds, "saw") + 0.5 * tone(hz(name) * 2.0, seconds, "saw"), 1900) * env(int(seconds * SR), 0.04, 0.12)
            t.add(note, start + beat, 0.16 if start == 0 else 0.2, pan=0.2)
    save(os.path.join(OUT, "music", "music_battle.ogg"), t.render(1.2, 0.2), "ogg")


def music_dungeon():
    t = Track(54, 48)
    for bar, (low, fifth) in enumerate([("D2", "A2"), ("C2", "G2"), ("A#1", "F2"), ("D2", "A2"), ("F2", "C3"), ("D2", "A2")]):
        for name in (low, fifth):
            seconds = 8 * t.beat * 1.2
            t.add(lowpass(tone(hz(name), seconds, "saw"), 260) * env(int(seconds * SR), 2.5, 3.0), bar * 8, 0.3)
    for name, beat in (("D5", 2), ("A5", 6), ("F5", 11), ("E5", 17), ("D5", 22), ("C5", 27), ("A4", 30), ("D5", 35), ("F5", 41), ("A5", 44)):
        t.add(bell(hz(name), 4.0), beat, 0.10, pan=RNG.uniform(-0.6, 0.6))
    for beat in (0, 16, 32):
        t.add(drum(1.4, 42, 0.05), beat, 0.25)
    save(os.path.join(OUT, "music", "music_dungeon.ogg"), t.render(4.0, 0.5), "ogg")


def stinger(name, notes, shape, gain=0.5, tail=1.6):
    total = max(start + length for _, start, length in notes) + tail
    out = np.zeros(int(total * SR))
    for note_name, start, length in notes:
        seconds = length
        if shape == "brass":
            sound = lowpass(tone(hz(note_name), seconds, "saw") + 0.4 * tone(hz(note_name) * 2, seconds, "saw"), 2200) * env(int(seconds * SR), 0.03, 0.2)
        else:
            sound = bell(hz(note_name), seconds + 1.0) * 0.8
        s = int(start * SR)
        out[s:s + len(sound)] += sound[:len(out) - s] * gain
    out = reverb(out, 1.6, 0.3, wrap=False)
    save(os.path.join(OUT, "music", name + ".ogg"), np.stack([out, out], axis=1) / np.abs(out).max() * 0.8, "ogg")


# ------------------------------------------------------------------- ambience
def ambience_forest():
    seconds = 28.0
    n = int(seconds * SR)
    t = np.arange(n) / SR
    wind = lowpass(noise(seconds), 600) * (0.5 + 0.5 * np.sin(2 * np.pi * t / 14.0)) * 0.5
    leaves = highpass(lowpass(noise(seconds), 6000), 2500) * (0.3 + 0.3 * np.sin(2 * np.pi * t / 7.0 + 1.0)) * 0.12
    out = wind + leaves
    for _ in range(22):                                  # bird calls
        start = RNG.uniform(0, seconds - 1.0)
        base = RNG.uniform(2400, 4200)
        for chirp in range(RNG.integers(2, 5)):
            d = RNG.uniform(0.06, 0.12)
            tt = np.arange(int(d * SR)) / SR
            call = np.sin(2 * np.pi * (base + RNG.uniform(-300, 600) * tt / d) * tt) * env(len(tt), 0.01, 0.03) * RNG.uniform(0.03, 0.08)
            s = int((start + chirp * RNG.uniform(0.11, 0.18)) * SR)
            out[s:s + len(call)] += call[:max(0, n - s)]
    fade = int(0.5 * SR)                                # crossfade the ends for the loop
    out[:fade] = out[:fade] * np.linspace(0, 1, fade) + out[-fade:] * np.linspace(1, 0, fade)
    out = out[:-fade]
    save(os.path.join(OUT, "ambience", "ambience_forest.ogg"), np.stack([out, np.roll(out, 900)], axis=1) / np.abs(out).max() * 0.6, "ogg")


def ambience_cave():
    seconds = 26.0
    n = int(seconds * SR)
    t = np.arange(n) / SR
    out = lowpass(noise(seconds), 140) * (0.6 + 0.4 * np.sin(2 * np.pi * t / 11.0)) * 0.9
    out += lowpass(noise(seconds), 900) * 0.04
    for _ in range(16):                                  # water drips
        s = int(RNG.uniform(0, seconds - 1.0) * SR)
        freq = RNG.uniform(900, 1700)
        tt = np.arange(int(0.12 * SR)) / SR
        out[s:s + len(tt)] += np.sin(2 * np.pi * (freq + 900 * tt) * tt) * np.exp(-tt * 45) * RNG.uniform(0.1, 0.25)
    out = reverb(out, 3.0, 0.4)
    save(os.path.join(OUT, "ambience", "ambience_cave.ogg"), np.stack([out, np.roll(out, 1300)], axis=1) / np.abs(out).max() * 0.6, "ogg")


# ------------------------------------------------------------------------ sfx
def sfx(name, data, gain=0.8, room=0.0):
    if room:
        data = reverb(data, room, 0.25, wrap=False)
    save(os.path.join(OUT, "sfx", name + ".wav"), data / max(np.abs(data).max(), 1e-9) * gain, "wav")


def sweep(f0, f1, seconds, shape="sine"):
    t = np.arange(int(seconds * SR)) / SR
    phase = 2 * np.pi * (f0 * t + (f1 - f0) * t * t / (2 * seconds))
    return np.sin(phase) if shape == "sine" else 2 / np.pi * np.arcsin(np.sin(phase))


def decay(signal, rate):
    return signal * np.exp(-np.arange(len(signal)) / SR * rate)


def mix(*parts):
    out = np.zeros(max(len(p) for p in parts))
    for p in parts:
        out[:len(p)] += p
    return out


def at(seconds, sound):
    return np.concatenate([np.zeros(int(seconds * SR)), sound])


def all_sfx():
    sfx("ui_click", mix(decay(tone(880, 0.07, "tri"), 60), decay(highpass(noise(0.03), 3000), 120) * 0.4), 0.5)
    sfx("ui_back", mix(decay(tone(520, 0.09, "tri"), 45), decay(tone(390, 0.1, "tri"), 40) * 0.6), 0.5)
    sfx("card_select", mix(decay(highpass(noise(0.12), 2500), 30) * 0.5, decay(sweep(500, 900, 0.12), 25) * 0.6), 0.6)
    sfx("card_place", mix(decay(lowpass(noise(0.12), 900), 35), decay(tone(180, 0.12), 30) * 0.8), 0.7)
    sfx("card_cancel", mix(decay(sweep(700, 350, 0.14), 22), decay(highpass(noise(0.08), 2000), 50) * 0.3), 0.5)
    sfx("round_start", mix(decay(lowpass(noise(0.5), 1200), 7) * 0.5, decay(tone(hz("D3"), 0.6, "saw"), 5) * 0.4, at(0.05, bell(hz("D5"), 0.8) * 0.3)), 0.7, 0.8)
    sfx("attack_swing", highpass(lowpass(noise(0.28), 2500), 500) * env(int(0.28 * SR), 0.08, 0.14) * (0.4 + 0.6 * np.linspace(0, 1, int(0.28 * SR))), 0.7)
    sfx("bow_shot", mix(decay(tone(140, 0.2, "tri"), 28), at(0.02, highpass(noise(0.3), 1500) * env(int(0.3 * SR), 0.02, 0.25) * 0.5)), 0.7)
    sfx("magic_cast", mix(sweep(300, 1400, 0.45) * env(int(0.45 * SR), 0.1, 0.2) * 0.5, at(0.1, bell(hz("A5"), 0.7) * 0.5),
                          highpass(noise(0.45), 4000) * env(int(0.45 * SR), 0.2, 0.2) * 0.15), 0.7, 0.9)
    sfx("hit_impact", mix(decay(lowpass(noise(0.2), 1500), 28), decay(tone(90, 0.22), 22) * 1.2, decay(highpass(noise(0.05), 3000), 90) * 0.5), 0.85)
    sfx("hurt", mix(decay(sweep(320, 160, 0.25, "tri"), 12) * 0.8, decay(lowpass(noise(0.15), 800), 25) * 0.6), 0.7)
    sfx("death", mix(decay(sweep(260, 70, 0.7, "tri"), 5), at(0.25, decay(lowpass(noise(0.5), 500), 8) * 1.2), at(0.3, decay(tone(55, 0.6), 7))), 0.8, 0.8)
    sfx("blink", mix(sweep(1800, 300, 0.22) * env(int(0.22 * SR), 0.01, 0.15) * 0.6, at(0.12, sweep(400, 2000, 0.2) * env(int(0.2 * SR), 0.02, 0.12) * 0.5),
                     highpass(noise(0.3), 5000) * env(int(0.3 * SR), 0.05, 0.2) * 0.2), 0.6, 0.6)
    sfx("status_apply", mix(sweep(900, 500, 0.3, "tri") * env(int(0.3 * SR), 0.02, 0.2) * 0.5, at(0.05, decay(tone(1320, 0.25), 14) * 0.3)), 0.5, 0.5)
    sfx("chest_open", mix(decay(lowpass(noise(0.25), 700), 12) * 0.9, at(0.05, sweep(180, 320, 0.3, "tri") * env(int(0.3 * SR), 0.05, 0.2) * 0.4),
                          at(0.3, bell(hz("E5"), 0.9) * 0.35), at(0.42, bell(hz("B5"), 0.9) * 0.3)), 0.75, 0.8)
    sfx("ore_mine", mix(decay(highpass(noise(0.06), 2500), 70), decay(tone(1900, 0.18), 30) * 0.5, at(0.16, decay(highpass(noise(0.06), 2500), 70) * 0.8),
                        at(0.16, decay(tone(2300, 0.2), 28) * 0.4), at(0.2, decay(lowpass(noise(0.3), 900), 14) * 0.5)), 0.7, 0.4)
    sfx("teleport", mix(sweep(200, 1600, 0.7) * env(int(0.7 * SR), 0.3, 0.2) * 0.5, at(0.45, bell(hz("D6"), 1.0) * 0.4),
                        highpass(noise(0.8), 3500) * env(int(0.8 * SR), 0.4, 0.3) * 0.15), 0.7, 1.2)
    sfx("coin", mix(decay(tone(1568, 0.25), 16), at(0.07, decay(tone(2093, 0.3), 14)), decay(tone(3136, 0.2), 25) * 0.3), 0.55)
    sfx("ui_deny", mix(decay(tone(196, 0.16, "tri"), 14), at(0.12, decay(tone(165, 0.22, "tri"), 12))), 0.5)
    sfx("interact", mix(decay(tone(660, 0.12, "tri"), 25), at(0.06, decay(tone(990, 0.16, "tri"), 20) * 0.7)), 0.5)
    sfx("objective", mix(bell(hz("G5"), 0.9) * 0.5, at(0.14, bell(hz("D6"), 1.0) * 0.45)), 0.6, 0.8)
    step = decay(lowpass(noise(0.09), 700), 45)
    sfx("footstep", mix(step, at(0.01, decay(tone(95, 0.08), 50) * 0.5)), 0.35)


if __name__ == "__main__":
    music_menu()
    music_forest()
    music_battle()
    music_dungeon()
    stinger("stinger_victory", [("D4", 0, 0.25), ("F#4", 0.22, 0.25), ("A4", 0.44, 0.25), ("D5", 0.66, 1.2), ("A4", 0.66, 1.2), ("F#4", 0.66, 1.2)], "brass")
    stinger("stinger_defeat", [("D4", 0, 0.7), ("C4", 0.7, 0.7), ("A#3", 1.4, 0.7), ("A3", 2.1, 1.6), ("D3", 2.1, 1.6)], "brass", 0.4)
    stinger("stinger_demo_complete", [("G4", 0, 0.3), ("B4", 0.3, 0.3), ("D5", 0.6, 0.3), ("G5", 0.9, 0.6), ("E5", 1.5, 0.3), ("G5", 1.8, 0.3),
                                      ("B5", 2.1, 1.8), ("G5", 2.1, 1.8), ("D5", 2.1, 1.8), ("G4", 2.1, 1.8)], "brass")
    ambience_forest()
    ambience_cave()
    all_sfx()
