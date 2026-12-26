"""Reproduce the original synthesized arcade SFX (Python stdlib, no samples).
The generated mono 22.05 kHz WAVs are the runtime assets. No music/third-party audio.
"""
from pathlib import Path
import math
import random
import struct
import wave

RATE = 22050
ROOT = Path(__file__).parent
SPECS = {
    # seconds, noise mix, initial/final pitch, decay, secondary metallic partial
    "reaper": (.28, .70, 260, 74, 3.3, .19),
    "blade": (.30, .52, 420, 120, 3.2, .30),
    "revolver": (.20, .58, 132, 45, 5.5, .15),
    "boosted": (.35, .50, 166, 35, 4.1, .34),
    "rifle": (.095, .72, 220, 65, 5.0, .14),
    "sniper": (.33, .57, 98, 31, 4.8, .26),
    "reload": (.24, .65, 660, 300, 6.0, .48),
    "reload_finish": (.14, .44, 400, 780, 4.5, .22),
    "charge_start": (.17, .08, 180, 300, 2.8, .27),
    "charge_1": (.18, .07, 300, 440, 2.9, .22),
    "charge_2": (.22, .09, 440, 620, 2.9, .32),
    "charge_3": (.28, .08, 620, 900, 2.9, .42),
    "energy": (.42, .25, 790, 100, 3.0, .46),
    "poison": (.22, .55, 390, 95, 4.1, .32),
    "impact": (.13, .57, 160, 70, 5.2, .17),
}

for index, (name, spec) in enumerate(SPECS.items()):
    duration, noise_mix, f0, f1, decay, metallic = spec
    rng = random.Random(3051 + index)
    phase, filtered = 0.0, 0.0
    values = []
    for i in range(round(RATE * duration)):
        t = i / RATE
        x = t / duration
        phase += math.tau * (f0 * (f1 / f0) ** x) / RATE
        noise = rng.uniform(-1, 1)
        filtered = .68 * filtered + .32 * noise
        wavepart = math.sin(phase) + metallic * math.sin(phase * 2.71)
        transient = noise * math.exp(-x * 19) * .34
        if name.startswith("reload"):
            transient += (filtered + .30 * math.sin(phase * 4.2)) * math.exp(-abs(x - .53) * 32)
        envelope = min(1.0, t / .004) * math.exp(-x * decay) * min(1.0, (1 - x) * 15)
        sample = envelope * ((1 - noise_mix) * wavepart + noise_mix * filtered + transient)
        values.append(sample)
    peak = max(abs(x) for x in values) or 1
    gain = (.50 if name.startswith("charge") or name in {"poison", "impact", "reload", "reload_finish"} else .76)
    with wave.open(str(ROOT / (name + ".wav")), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes(b"".join(struct.pack("<h", round(v / peak * gain * 32767)) for v in values))
