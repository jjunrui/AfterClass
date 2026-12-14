"""Synthesize seamless rain and distinct thunder recordings using the standard library."""

from array import array
from math import cos, exp, pi, sin
from pathlib import Path
from random import Random
from sys import byteorder
from wave import open as open_wave

RATE = 24000
OUTPUT = Path(__file__).resolve().parents[1] / "assets" / "weather"

THUNDER = (
    ("thunder-crack", 4.4, 571, 0.90, ((0.00, 1.0, 2.6), (0.31, 0.40, 1.6), (0.91, 0.35, 1.1))),
    ("thunder-split", 5.3, 939, 0.68, ((0.00, 0.9, 1.9), (0.44, 0.67, 2.0), (1.22, 0.49, 1.3))),
    ("thunder-roll", 6.4, 167, 0.29, ((0.12, 0.7, 1.5), (0.73, 0.9, 1.06), (1.65, 0.42, 0.81))),
    ("thunder-distant", 7.0, 814, 0.12, ((0.25, 0.75, 1.0), (1.10, 0.71, 0.93), (2.02, 0.6, 0.75))),
)


def write_wave(name, channels, ceiling):
    peak = max(abs(value) for channel in channels for value in channel)
    gain = ceiling * 32767 / peak
    pcm = array("h", (round(value * gain) for frame in zip(*channels) for value in frame))
    if byteorder != "little":
        pcm.byteswap()
    with open_wave(str(OUTPUT / f"{name}.wav"), "wb") as stream:
        stream.setparams((len(channels), 2, RATE, 0, "NONE", "not compressed"))
        stream.writeframes(pcm.tobytes())


def rain_channel(seconds, seed, sheltered):
    length, overlap = round(seconds * RATE), round(0.37 * RATE)
    rng = Random(seed)
    slow = middle = fast = drops = 0.0
    samples = []
    for frame in range(length + overlap):
        noise = rng.uniform(-1, 1)
        slow += (noise - slow) * 0.013
        middle += (noise - middle) * 0.071
        fast += (noise - fast) * 0.48
        drops *= 0.935 if sheltered else 0.875
        if rng.random() < (0.014 if sheltered else 0.028):
            drops += rng.uniform(-1, 1) * (0.61 if sheltered else 0.37)
        wash = (middle - slow) * (0.48 if sheltered else 0.6)
        fizz = (fast - middle) * (0.085 if sheltered else 0.63)
        wind = 0.87 + 0.13 * sin(2.0 * pi * frame / length + 0.48)
        samples.append(wash * wind + fizz * wind + drops)
    for frame in range(overlap):
        blend = 0.5 - 0.5 * cos(pi * frame / overlap)
        samples[frame] = samples[length + frame] * (1 - blend) + samples[frame] * blend
    return samples[:length]


def thunder_sample(seconds, seed, crack, pulses):
    rng = Random(seed)
    envelopes = []
    for onset, strength, falloff in pulses:
        rise = 23.0 if crack > 0.5 else 4.4
        envelopes.append((round(onset * RATE), strength, exp(-falloff / RATE), exp(-rise / RATE)))
    low = middle = bright = 0.0
    samples = []
    for frame in range(round(RATE * seconds)):
        time = frame / RATE
        noise = rng.uniform(-1, 1)
        low += 0.015 * (noise - low)
        middle += 0.043 * (noise - middle)
        bright += 0.31 * (noise - bright)
        rumble = 0.0
        for delay, strength, fall, rise in envelopes:
            age = frame - delay
            if age >= 0:
                rumble += (1 - rise ** age) * fall ** age * strength
        snap = (1 - exp(-time * 145.0)) * exp(-time * 10.0) * crack
        taper = min(1.0, (seconds - time) * 1.6)
        samples.append(((low * 2.45 + middle * 0.9) * rumble + bright * snap) * taper)
    samples[-1] = 0.0
    return samples


def surf_channel(seed, phase):
    # Three overlapping swells with a slower undertow and a short, bright wash.
    rng = Random(seed)
    length = RATE * 16
    roll = foam = wind = 0.0
    samples = []
    for frame in range(length):
        t = 2 * pi * frame / length
        swell = (.5 + .5 * sin(3 * t + .54 * sin(t) + phase)) ** 2
        wind += (rng.uniform(-1, 1) - wind) * .009
        roll += (rng.uniform(-1, 1) - roll) * .038
        foam += (rng.uniform(-1, 1) - foam) * .33
        value = wind * 1.8 + roll * (.25 + swell) + foam * (.018 + .18 * swell ** 3)
        samples.append(value * min(1, frame / 1500, (length - frame - 1) / 1500))
    return samples


def build_surf():
    write_wave("harbor-surf", [surf_channel(482, 0), surf_channel(533, .48)], .70)


def build_weather_audio():
    OUTPUT.mkdir(parents=True, exist_ok=True)
    build_surf()
    for name, sheltered, seconds, seed in (("rain-open", False, 14.1, 301), ("rain-covered", True, 16.6, 821)):
        channels = [rain_channel(seconds, seed + offset, sheltered) for offset in (0, 911)]
        write_wave(name, channels, 0.82)
    for name, seconds, seed, crack, pulses in THUNDER:
        write_wave(name, [thunder_sample(seconds, seed, crack, pulses)], 0.76)


if __name__ == "__main__":
    build_weather_audio()
