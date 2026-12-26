"""Generate Egyptian Arabic voice WAVs for Ali, Salim, and Grandpa Hakim via the ElevenLabs CLI."""

import os
from pathlib import Path
import shutil
import struct
import subprocess
import tempfile
import miniaudio
import numpy as np

SR = 24000
MODEL_ID = "eleven_multilingual_v2"
OUT_DIR = Path(__file__).resolve().parent.parent / "assets" / "conductors" / "voice"

# All 3 characters use native Egyptian Arabic Amr (yrPIy5b3iLnVLIBfUSw8) via ElevenLabs CLI,
# with age-matched speed & clean pitch resampling so Grandpa, Salim, and Ali are all 100% Egyptian.
# Tuple: (voice_id, el_speed, stability, similarity, style, pitch_ratio)
PROFILES = {
    "grandpa": ("yrPIy5b3iLnVLIBfUSw8", 0.85, 0.46, 0.78, 0.22, 1.00),
    "salim":   ("yrPIy5b3iLnVLIBfUSw8", 0.88, 0.42, 0.78, 0.30, 1.15),
    "ali":     ("yrPIy5b3iLnVLIBfUSw8", 0.84, 0.44, 0.78, 0.24, 1.26),
}

CLIPS = [
    # Level 1 (conductors_1)
    ("ali_remember", "ali", "استنّى يا سليم… أنا فاكر جدو حكيم كان بيقول لي حاجة عن الكهرباء."),
    ("salim_grate_live", "salim", "برافو! المعدن وصّل الكهرباء… بس استنّى! الشبكة اللي في الأرض بدأت تطلّع شرارة!"),
    ("ali_grate_insulate", "ali", "الأرض بقت بتكهرب! لازم نفرش عليها مادة عازلة، مطاط أو خشب، عشان نعدّي بأمان."),
    ("ali_zap", "ali", "آخ! الأرض بتكهرب! محتاجين نفرش فوقها مادة عازلة تمنع الكهرباء عن رجلينا."),
    ("salim_insulated", "salim", "الله! العازل غطّى الكهرباء وبقيت تقدر تمشي فوقها بأمان!"),
    ("grandpa_insulator_safety", "grandpa", "شاطر يا علي! العازل مش بس بيوقف التيار، ده كمان بيحمينا من الكهرباء."),
    ("ali_second_metal", "ali", "فاضل آخر فراغ جنب الباب… هجيب المعدن التاني علشان أوصّل التيار للمحرك!"),
    # Level 2 (series_switches)
    ("salim_door_half", "salim", "إيه ده! الباب اترفع حتة ووقف… القفل الأخير متوصّل بالتلات زراير مع بعض!"),
    ("ali_use_crate", "ali", "تلات زراير وإحنا اتنين بس؟ زُقّ الصندوق الخشب على زر، وسليم على زر، وإنت على التالت!"),
    # Level 3 (electromagnet)
    ("salim_bridge1_open", "salim", "عاش يا علي! لما فصلت التيار، الصندوق وقع وفتح الجسر الأول! أنا جايلك على الجزيرة أهو!"),
    ("ali_pad2_ask", "ali", "المفتاح التاني هنا بيشغّل المغناطيس التاني. اقف عليه يا سليم عشان أعدّي!"),
]


def resolve_cli() -> str:
    cli = shutil.which("elevenlabs") or shutil.which("elevenlabs.cmd") or shutil.which("elevenlabs.exe")
    if not cli:
        raise FileNotFoundError("elevenlabs CLI not found on PATH")
    return cli


def synth_one(cli: str, name: str, char: str, text: str) -> None:
    voice_id, speed, stability, sim, style, pitch_ratio = PROFILES[char]
    tmp_fd, tmp_name = tempfile.mkstemp(suffix=".mp3", prefix=f"el_{name}_")
    os.close(tmp_fd)
    tmp_path = Path(tmp_name)
    try:
        cmd = [
            cli,
            "-q",
            "text-to-speech",
            "convert",
            "--voice-id", voice_id,
            "--model-id", MODEL_ID,
            "--output-format", "mp3_44100_128",
            "--text", text,
            "--voice-settings.speed", f"{speed:.2f}",
            "--voice-settings.stability", f"{stability:.2f}",
            "--voice-settings.similarity-boost", f"{sim:.2f}",
            "--voice-settings.style", f"{style:.2f}",
            "-o", str(tmp_path),
        ]
        res = subprocess.run(cmd, capture_output=True, text=True, check=False)
        if res.returncode != 0:
            raise RuntimeError(f"elevenlabs failed for {name}: {(res.stderr or res.stdout).strip()}")
        mp3_bytes = tmp_path.read_bytes()
    finally:
        tmp_path.unlink(missing_ok=True)

    decoded = miniaudio.decode(
        mp3_bytes,
        output_format=miniaudio.SampleFormat.SIGNED16,
        nchannels=1,
        sample_rate=SR,
    )
    pcm = np.frombuffer(decoded.samples, dtype=np.int16).astype(np.float64) / 32768.0
    pcm -= np.mean(pcm)
    if abs(pitch_ratio - 1.0) > 0.005 and pcm.size > 16:
        new_len = max(16, int(round(pcm.size / pitch_ratio)))
        xp = np.linspace(0.0, 1.0, pcm.size)
        x = np.linspace(0.0, 1.0, new_len)
        pcm = np.interp(x, xp, pcm)
    win = max(1, int(0.015 * SR))
    env = np.sqrt(np.convolve(pcm * pcm, np.ones(win) / win, mode="same") + 1e-12)
    active = np.where(env > 0.008)[0]
    if active.size > 0:
        i0 = max(0, int(active[0]) - int(0.04 * SR))
        i1 = min(pcm.size, int(active[-1]) + int(0.08 * SR))
        pcm = pcm[i0:i1]
    peak = float(np.max(np.abs(pcm))) if pcm.size else 1.0
    if peak > 1e-6:
        pcm = np.clip(pcm * (0.88 / peak), -1.0, 1.0)
    samples = (pcm * 32767.0).astype(np.int16).tobytes()
    out_path = OUT_DIR / f"{name}.wav"
    with open(out_path, "wb") as f:
        data_size = len(samples)
        f.write(b"RIFF")
        f.write(struct.pack("<I", 36 + data_size))
        f.write(b"WAVEfmt ")
        f.write(struct.pack("<IHHIIHH", 16, 1, 1, SR, SR * 2, 2, 16))
        f.write(b"data")
        f.write(struct.pack("<I", data_size))
        f.write(samples)
    print(f"OK {out_path.name} ({pcm.size / SR:.2f}s) [{char}:{voice_id}]")


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    cli = resolve_cli()
    for name, char, text in CLIPS:
        synth_one(cli, name, char, text)


if __name__ == "__main__":
    main()
