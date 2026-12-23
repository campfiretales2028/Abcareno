"""Rebuild Grandpa's narration from the untouched WAVs outside the Godot project."""
import json
import shutil
import wave
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets/sfx/voice"
SOURCE = ROOT.parent / "grandpa-originals"
RATE = 24000


def tempo(x, speed):
    """Waveform similarity overlap-add. Align voiced cycles before crossfading."""
    hop, overlap, search = 720, 360, 300
    length = round(len(x) / speed)
    y = np.zeros(length + hop + overlap)
    y[:hop + overlap] = x[:hop + overlap]
    fade = np.sin(np.linspace(0, np.pi / 2, overlap)) ** 2
    x = np.pad(x, (0, hop + overlap + search))
    for i in range(hop, length, hop):
        lo = round(i * speed) - search
        window = x[lo:lo + 2 * search + overlap]
        prev = y[i:i + overlap]
        energy = np.cumsum(np.r_[0, window ** 2])
        score = np.correlate(window, prev) / (
            energy[overlap:] - energy[:-overlap] + prev @ prev + 1e-10)
        offset = lo + np.argmax(score)
        block = x[offset:offset + hop + overlap]
        prev += fade * (block[:overlap] - prev)
        y[i + overlap:i + hop + overlap] = block[overlap:]
    return y[:length]


def save(path, x):
    assert np.max(np.abs(x)) < 0.90
    with wave.open(str(path), "wb") as w:
        w.setparams((1, 2, RATE, 0, "NONE", ""))
        w.writeframes(np.rint(x * 32767).astype("<i2").tobytes())


def cue(times):
    return "PackedFloat32Array(" + ", ".join(map(str, times)) + ")"


def main():
    manifest = "voice_timings.json"
    if not SOURCE.exists():
        SOURCE.mkdir()
        for item in [OUT / manifest, *OUT.glob("voice_*.wav")]:
            shutil.copy2(item, SOURCE)
    data = json.loads((SOURCE / manifest).read_text(encoding="utf8"))
    current = json.loads((OUT / manifest).read_text(encoding="utf8"))
    scenes = {}
    for name, info in data.items():
        scene = ROOT / f"scenes/level_{name[7]}.tscn"
        if scene not in scenes:
            scenes[scene] = scene.read_bytes()
        with wave.open(str(SOURCE / (name + ".wav"))) as w:
            assert w.getparams()[:3] == (1, 2, RATE)
            x = np.frombuffer(w.readframes(w.getnframes()), "<i2") / 32768.
        starts = [round(t * RATE) for t in info["caption_times"]] + [len(x)]
        parts = [x[:starts[0]]]
        times = []
        # A conversational opening, a slower explanation, then a clear action cue.
        for i, (speed, gap) in enumerate(zip([1.13, 1.07, 1.12, 1.09], [.63, .38, .66, .16])):
            times.append(round(sum(map(len, parts)) / RATE, 2))
            phrase = x[starts[i]:starts[i+1]]
            # Remove only the generator's known pauses, which contain room tone.
            end = len(phrase) - round([.48, .48, .58, .14][i] * RATE)
            line = tempo(phrase[:end], speed)
            ramp = np.linspace(0, 1, 120)
            line[:120] *= ramp
            line[-120:] *= ramp[::-1]
            parts.extend([line, np.zeros(round(gap * RATE))])
        y = np.concatenate(parts)
        y *= min(.86 / np.max(abs(y)), .14 / np.std(y))
        old = cue(current[name]["caption_times"]).encode()
        assert scenes[scene].count(old) == 1, name
        scenes[scene] = scenes[scene].replace(old, cue(times).encode())
        info.update(caption_times=times, duration_sec=round(len(y)/RATE, 2))
        save(OUT / (name + ".wav"), y)
        print(name, info["duration_sec"], times, round(20*np.log10(max(abs(y))), 2))
        if name == "voice_l1_lever":
            save(ROOT.parent / "Grandpa-comparison.wav", np.r_[
                x[:starts[1]] * .88, np.zeros(RATE), parts[1]])
    for scene, content in scenes.items():
        scene.write_bytes(content)
    (OUT / manifest).write_text(json.dumps(data, ensure_ascii=False, indent=2), encoding="utf8")


if __name__ == "__main__":
    main()
