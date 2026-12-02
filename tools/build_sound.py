# /// script
# requires-python = ">=3.11"
# dependencies = []
# ///
"""Sound as code: build the game's sound effects, sounds/*.wav, from math.

deno task sound   writes sounds/start.wav, sounds/gem.wav, and sounds/crash.wav

No recordings and no audio library: each sound is a list of samples made from sine
waves, pitch sweeps, and seeded noise, shaped by an envelope, then written with
Python's built-in wave module as 16-bit mono WAV, which Godot imports as an
AudioStreamWAV. Change a recipe below and rerun; the same code always makes the
same file, because the noise is seeded.
"""

import math
import random
import struct
import wave
from pathlib import Path

# Paths from this file, not the current directory, so the script works from anywhere.
SOUNDS = Path(__file__).resolve().parent.parent / "sounds"
RATE = 22050  # samples per second; plenty for short effects, and small files


# --- Building blocks: each returns a list of samples between about -1 and 1 ----------


def tone(freq, seconds, attack=0.01, decay=6.0, harmonics=((1, 1.0),)):
    """A note: sine waves at freq and its multiples, with a quick fade-in (attack) and
    an exponential fade-out (decay; bigger is shorter). harmonics are (multiple, level)."""
    samples = []
    for i in range(int(RATE * seconds)):
        t = i / RATE
        envelope = min(1.0, t / attack) * math.exp(-decay * t)
        wave_sum = sum(level * math.sin(2 * math.pi * freq * m * t) for m, level in harmonics)
        samples.append(envelope * wave_sum)
    return samples


def sweep(start_freq, end_freq, seconds, decay=6.0):
    """A sine whose pitch slides from start_freq to end_freq: falling sounds heavy."""
    samples = []
    phase = 0.0
    for i in range(int(RATE * seconds)):
        t = i / RATE
        freq = start_freq * (end_freq / start_freq) ** (t / seconds)
        phase += 2 * math.pi * freq / RATE  # add up phase so the slide has no clicks
        samples.append(min(1.0, t / 0.005) * math.exp(-decay * t) * math.sin(phase))
    return samples


def noise(seconds, decay=10.0, seed=121, smooth=0.0):
    """Seeded white noise that fades out. smooth (0 to just under 1) is a simple
    low-pass filter: higher keeps only the low rumble."""
    rng = random.Random(seed)
    samples = []
    level = 0.0
    for i in range(int(RATE * seconds)):
        t = i / RATE
        level += (rng.uniform(-1, 1) - level) * (1 - smooth)
        samples.append(math.exp(-decay * t) * level)
    return samples


def delay(samples, seconds):
    """The same samples, starting later."""
    return [0.0] * int(RATE * seconds) + samples


def mix(*tracks):
    """Add tracks together, sample by sample; shorter ones count as silence at the end."""
    length = max(len(track) for track in tracks)
    return [sum(track[i] for track in tracks if i < len(track)) for i in range(length)]


def scaled(samples, factor):
    return [s * factor for s in samples]


def normalized(samples, peak):
    """Scale so the loudest sample hits peak (0 to 1), whatever the recipe added up to."""
    loudest = max(abs(s) for s in samples) or 1.0
    return [s * peak / loudest for s in samples]


def write(name, samples):
    """Save as 16-bit mono WAV in sounds/."""
    path = SOUNDS / f"{name}.wav"
    with wave.open(str(path), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        clamped = (max(-1.0, min(1.0, s)) for s in samples)
        file.writeframes(b"".join(struct.pack("<h", int(s * 32767)) for s in clamped))
    print(f"Built {path.name}: {len(samples) / RATE:.2f}s")


# --- Recipes: one function per sound, listed in SOUNDS_TO_BUILD ----------------------

SOFT = ((1, 1.0), (2, 0.25))  # a sine with a little warmth
BELL = ((1, 1.0), (2, 0.4), (3, 0.15))  # brighter, like a small chime


def build_start():
    """The dragon wakes: a soft rising arpeggio, C E G C."""
    notes = [523.25, 659.25, 783.99, 1046.50]
    parts = [delay(tone(f, 0.45, attack=0.01, decay=5.0, harmonics=SOFT), i * 0.08)
             for i, f in enumerate(notes)]
    return normalized(mix(*parts), 0.55)


def build_gem():
    """A gem is caught: two quick bright chime notes, E6 then B6."""
    first = tone(1318.51, 0.35, attack=0.003, decay=9.0, harmonics=BELL)
    second = delay(tone(1975.53, 0.40, attack=0.003, decay=8.0, harmonics=BELL), 0.06)
    return normalized(mix(first, second), 0.6)


def build_crash():
    """The run ends: a soft falling thump with a short rumble, more bonk than bang."""
    thump = sweep(220.0, 45.0, 0.55, decay=6.0)
    rumble = scaled(noise(0.35, decay=12.0, seed=121, smooth=0.85), 0.5)
    return normalized(mix(thump, rumble), 0.75)


SOUNDS_TO_BUILD = {  # the game plays each by this name: res://sounds/<name>.wav
    "start": build_start,
    "gem": build_gem,
    "crash": build_crash,
}


def main():
    SOUNDS.mkdir(exist_ok=True)
    for name, build in SOUNDS_TO_BUILD.items():
        write(name, build())


# Run only as a script, not when another file imports this one for its recipes.
if __name__ == "__main__":
    main()
