"""Sons des rappels d'Imtidad (synthèse, aucun droit tiers).

Doux exprès : attaque progressive, notes graves, presque pas d'aigus, niveau
bas. Écrit les Ogg d'Android et les CAF d'iPhone. Demande numpy et ffmpeg.

    python3 tool/sons/make_sounds.py [dossier pour garder aussi les WAV]
"""

import subprocess
import sys
import tempfile
import wave
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
RATE = 22050


def note(freq, seconds, decay, attack, partials=((1, 1.0),), glide=0.0):
    """Une note qui monte en [attack] s puis s'éteint ([decay] s)."""
    t = np.arange(int(seconds * RATE)) / RATE
    # Glissement vers [freq] au début (goutte).
    phase = 2 * np.pi * freq * (t - glide * 0.03 * (1 - np.exp(-t / 0.03)))
    y = sum(a * np.sin(m * phase) * np.exp(-t * m / decay) for m, a in partials)
    y *= np.sin(np.pi / 2 * np.minimum(t / attack, 1)) ** 2
    # Fondu final : pas de clic.
    n = int(0.08 * RATE)
    y[-n:] *= np.linspace(1, 0, n)
    return y


def mix(length, *notes):
    out = np.zeros(int(length * RATE))
    for start, gain, y in notes:
        i = int(start * RATE)
        out[i : i + len(y)] += gain * y[: len(out) - i]
    return out


SOFT = ((1, 1.0), (2, 0.12), (3, 0.03))

# (son, niveau de crête en dB)
SOUNDS = {
    # Deux notes qui montent, comme un carillon lointain.
    "rappel_cloche": (
        mix(
            2.2,
            (0, 1.0, note(523.25, 1.8, 0.45, 0.025, SOFT)),
            (0.22, 0.8, note(783.99, 1.9, 0.5, 0.03, SOFT)),
        ),
        -15,
    ),
    "rappel_goutte": (
        mix(
            0.8,
            (0, 1.0, note(587.33, 0.5, 0.10, 0.012, glide=0.35)),
            (0.16, 0.55, note(698.46, 0.6, 0.12, 0.012, glide=0.35)),
        ),
        -14,
    ),
    "rappel_bip": (
        mix(0.6, (0, 1.0, note(659.25, 0.55, 0.14, 0.03))),
        -16,
    ),
}


def main():
    keep = Path(sys.argv[1]) if len(sys.argv) > 1 else None
    with tempfile.TemporaryDirectory() as tmp:
        for name, (y, peak) in SOUNDS.items():
            y = y / np.abs(y).max() * 10 ** (peak / 20)
            wav = (keep or Path(tmp)) / f"{name}.wav"
            with wave.open(str(wav), "wb") as w:
                w.setnchannels(1)
                w.setsampwidth(2)
                w.setframerate(RATE)
                w.writeframes((y * 32767).astype("<i2").tobytes())
            for out, codec in (
                (
                    ROOT / f"android/app/src/main/res/raw/{name}.ogg",
                    ["-c:a", "libvorbis", "-q:a", "5"],
                ),
                (
                    ROOT / f"ios/Runner/Sounds/{name}.caf",
                    ["-c:a", "adpcm_ima_qt"],
                ),
            ):
                subprocess.run(
                    ["ffmpeg", "-v", "error", "-y", "-i", wav, *codec, out],
                    check=True,
                )


if __name__ == "__main__":
    main()
