"""Generate calm, warmly mastered English voice-over WAVs for Grandpa Hakim via ElevenLabs CLI."""

import argparse
import json
import os
from pathlib import Path
import shutil
import struct
import subprocess
import tempfile
import miniaudio
import numpy as np

SR_VOICE = 24000
PROJECT_DIR = Path(__file__).resolve().parent.parent
WORKSPACE_DIR = PROJECT_DIR.parent
OUT_DIR = PROJECT_DIR / "assets" / "sfx" / "voice" / "en"

# Bookmarked warm grandfather voice on the user's ElevenLabs account ("Grandpa Spuds Oxley")
DEFAULT_ELEVENLABS_VOICE_ID = "NOpBlnGInO9m6vDvFkFC"
DEFAULT_ELEVENLABS_MODEL_ID = "eleven_multilingual_v2"

# Pause durations (seconds) between sentences 1->2, 2->3, 3->4 for calm storytelling cadence
INTER_PAUSE_SEC = [0.46, 0.48, 0.54]

SCRIPTS = {
    "voice_l1_lever": [
        "Hello, Ali... remember when we tried to lift that heavy stone in the workshop with a small wooden stick?",
        "That day I taught you the law of levers and torque... torque equals force multiplied by distance from the pivot.",
        "So the farther you place the weight from the rock, the more your strength multiplies without extra effort.",
        "Now push the wooden crate onto the left end of the log, so it presses down and lifts the other side to cross the valley.",
    ],
    "voice_l1_climb": [
        "Well done, Ali... you reached the high ledge, but a single jump will not carry you up to the top.",
        "In physics, to overcome gravity and climb higher, you must do work and store potential energy step by step.",
        "When you break a tall climb into smaller steps, your body lifts itself easily without wearing out.",
        "Push the wooden crate next to the cliff to use it as a step, then grab the hanging vines and climb to the plateau.",
    ],
    "voice_l1_momentum": [
        "Hold on, Ali, and look closely at that large boulder resting at the top of the hill.",
        "While it sits up high, it stores a huge amount of potential energy from its height and heavy mass.",
        "The moment you let it roll down the slope, gravity turns that potential energy into speed and powerful momentum.",
        "Push the small wooden stopper out of its way, and let the boulder smash through the old timber dam to clear your path.",
    ],
    "voice_l2_momentum": [
        "This pass reminds me of our heavy-ball experiment... here we will use the conservation of energy and momentum.",
        "Momentum equals mass multiplied by velocity, so the heavier and faster an object moves, the stronger its impact.",
        "You cannot break the barrier by yourself because you are light... but the heavy boulder above the slope has energy waiting.",
        "Jump carefully behind the boulder and push the wooden stopper forward, so it rolls down with enough momentum to shatter the wall.",
    ],
    "voice_l3_buoyancy": [
        "Careful ahead—there is a deep basin of water and a locked gate... it is time for Archimedes' principle of buoyancy!",
        "Water always pushes upward on any submerged object... yet whether it sinks or floats depends on its density compared to water.",
        "Iron is much denser than water so it sinks to the bottom... while wood is less dense, so it floats on the surface.",
        "Drop the iron weight into the water so it sinks and trips the gate, then push the wooden raft and hop across to the far bank.",
    ],
}


def _decode_mp3_pcm(mp3_bytes: bytes) -> np.ndarray:
    decoded = miniaudio.decode(
        mp3_bytes,
        output_format=miniaudio.SampleFormat.SIGNED16,
        nchannels=1,
        sample_rate=SR_VOICE,
    )
    pcm = np.frombuffer(decoded.samples, dtype=np.int16).astype(np.float64) / 32768.0
    return pcm - np.mean(pcm)


def _trim_silence(sig: np.ndarray, sr: int) -> np.ndarray:
    if sig.size == 0:
        return sig
    win = max(1, int(0.015 * sr))
    kernel = np.ones(win, dtype=np.float64) / float(win)
    env = np.sqrt(np.convolve(sig * sig, kernel, mode="same") + 1e-12)
    active = np.where(env > 0.008)[0]
    if active.size == 0:
        return sig
    pre = int(0.040 * sr)
    tail = int(0.080 * sr)
    i0 = max(0, int(active[0]) - pre)
    i1 = min(sig.size, int(active[-1]) + tail)
    trimmed = sig[i0:i1].copy()
    fade_n = min(int(0.015 * sr), max(1, trimmed.size // 8))
    if fade_n > 1:
        ramp = np.linspace(0.0, 1.0, fade_n)
        trimmed[:fade_n] *= ramp
        trimmed[-fade_n:] *= ramp[::-1]
    return trimmed


def _apply_gentle_highpass(sig: np.ndarray, sr: int, cutoff_hz: float = 65.0) -> np.ndarray:
    n = sig.size
    if n < 64:
        return sig
    spec = np.fft.rfft(sig)
    freqs = np.fft.rfftfreq(n, 1.0 / float(sr))
    hp = np.where(freqs < cutoff_hz, (freqs / cutoff_hz) ** 2.0, 1.0)
    return np.fft.irfft(spec * hp, n=n)


def _room_air_bed(rng: np.random.Generator, length: int, sr: int) -> np.ndarray:
    if length < 32:
        return np.zeros(length, dtype=np.float64)
    noise = rng.standard_normal(length)
    spec = np.fft.rfft(noise)
    freqs = np.fft.rfftfreq(length, 1.0 / float(sr))
    band = np.exp(-0.5 * ((np.log2(np.maximum(freqs, 20.0) / 360.0)) / 1.1) ** 2)
    band *= (freqs >= 90.0) & (freqs <= 1100.0)
    shaped = np.fft.irfft(spec * band, n=length)
    rms = float(np.sqrt(np.mean(shaped * shaped) + 1e-12))
    target = 10.0 ** (-58.0 / 20.0)
    return shaped * (target / rms)


def _write_wav_16bit(path: Path, samples: np.ndarray, sr: int) -> None:
    arr = np.asarray(samples, dtype=np.float64)
    arr = arr - np.mean(arr)

    rms = float(np.sqrt(np.mean(arr * arr) + 1e-12))
    target_rms = 10.0 ** (-16.0 / 20.0)
    if rms > 1e-6:
        arr = arr * min(target_rms / rms, 3.2)

    peak = float(np.max(np.abs(arr)))
    if peak > 0.84:
        arr = np.tanh(arr / peak * 1.35) / np.tanh(1.35) * 0.84

    arr = arr - np.mean(arr)
    pcm = np.clip(np.round(arr * 32767.0), -32768, 32767).astype("<i2")
    pcm_bytes = pcm.tobytes()
    data_size = len(pcm_bytes)
    riff_size = 4 + 24 + 8 + data_size
    header = struct.pack(
        "<4sI4s4sIHHIIHH4sI",
        b"RIFF",
        riff_size,
        b"WAVE",
        b"fmt ",
        16,
        1,
        1,
        sr,
        sr * 2,
        2,
        16,
        b"data",
        data_size,
    )
    path.write_bytes(header + pcm_bytes)


def _load_dotenv_keys() -> dict[str, str]:
    env = os.environ.copy()
    for env_path in [WORKSPACE_DIR / ".env", PROJECT_DIR / ".env"]:
        if not env_path.is_file():
            continue
        for raw_line in env_path.read_text(encoding="utf-8", errors="ignore").splitlines():
            line = raw_line.strip()
            if not line or line.startswith("#") or "=" not in line:
                continue
            key, val = line.split("=", 1)
            key = key.strip()
            val = val.strip().strip('"').strip("'")
            if key and val and key not in env:
                env[key] = val
    return env


def _resolve_elevenlabs_cli() -> str:
    cli = shutil.which("elevenlabs") or shutil.which("elevenlabs.cmd") or shutil.which("elevenlabs.exe")
    if not cli:
        raise FileNotFoundError(
            "ElevenLabs CLI ('elevenlabs') was not found on PATH. Install with: npm install -g @elevenlabs/cli"
        )
    return cli


def _synth_phrase_elevenlabs_mp3(
    text: str,
    voice_id: str,
    model_id: str,
    speed: float,
    previous_text: str | None,
    next_text: str | None,
    env: dict[str, str],
) -> bytes:
    cli = _resolve_elevenlabs_cli()
    tmp_fd, tmp_name = tempfile.mkstemp(suffix=".mp3", prefix="el_en_phrase_")
    os.close(tmp_fd)
    tmp_path = Path(tmp_name)
    try:
        cmd = [
            cli,
            "-q",
            "text-to-speech",
            "convert",
            "--voice-id",
            voice_id,
            "--model-id",
            model_id,
            "--output-format",
            "mp3_44100_128",
            "--text",
            text,
            "--voice-settings.speed",
            f"{speed:.2f}",
            "--voice-settings.stability",
            "0.46",
            "--voice-settings.similarity-boost",
            "0.78",
            "--voice-settings.style",
            "0.22",
            "-o",
            str(tmp_path),
        ]
        if previous_text:
            cmd.extend(["--previous-text", previous_text])
        if next_text:
            cmd.extend(["--next-text", next_text])

        res = subprocess.run(cmd, env=env, capture_output=True, text=True, check=False)
        if res.returncode != 0:
            err_msg = (res.stderr or res.stdout or "").strip()
            raise RuntimeError(
                f"elevenlabs CLI failed (exit {res.returncode}): {err_msg}\n"
                "Make sure you are signed in via `elevenlabs auth login` or have set ELEVENLABS_API_KEY."
            )
        return tmp_path.read_bytes()
    finally:
        tmp_path.unlink(missing_ok=True)


def generate_all(voice_id: str, model_id: str, speed: float) -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    timings_out: dict[str, dict] = {}
    rng = np.random.default_rng(202602)
    cli_env = _load_dotenv_keys()

    for clip_id, sentences in SCRIPTS.items():
        parts: list[np.ndarray] = []
        caption_times: list[float] = []
        cursor_samples = int(0.08 * SR_VOICE)
        parts.append(np.zeros(cursor_samples, dtype=np.float64))

        for s_idx, sentence in enumerate(sentences):
            caption_times.append(round(float(cursor_samples) / float(SR_VOICE), 2))
            prev_txt = sentences[s_idx - 1] if s_idx > 0 else None
            next_txt = sentences[s_idx + 1] if s_idx + 1 < len(sentences) else None
            mp3_bytes = _synth_phrase_elevenlabs_mp3(
                sentence, voice_id, model_id, speed, prev_txt, next_txt, cli_env
            )
            pcm = _trim_silence(_decode_mp3_pcm(mp3_bytes), SR_VOICE)
            parts.append(pcm)
            cursor_samples += pcm.size
            if s_idx < len(sentences) - 1:
                pause_sec = INTER_PAUSE_SEC[min(s_idx, len(INTER_PAUSE_SEC) - 1)]
                pause_n = int(round(pause_sec * SR_VOICE))
                parts.append(np.zeros(pause_n, dtype=np.float64))
                cursor_samples += pause_n

        parts.append(np.zeros(int(0.14 * SR_VOICE), dtype=np.float64))
        full = np.concatenate(parts)
        warm = _apply_gentle_highpass(full, SR_VOICE)
        warm = warm + _room_air_bed(rng, warm.size, SR_VOICE)

        out_path = OUT_DIR / f"{clip_id}.wav"
        _write_wav_16bit(out_path, warm, SR_VOICE)
        dur = float(warm.size) / float(SR_VOICE)
        size_kb = out_path.stat().st_size / 1024.0
        timings_out[clip_id] = {
            "engine": "elevenlabs",
            "voice": voice_id,
            "language": "en",
            "duration_sec": round(dur, 2),
            "caption_times": caption_times,
            "captions": sentences,
        }
        print(
            f"Generated {out_path.name} (elevenlabs:{voice_id}, "
            f"dur={dur:.2f}s, times={caption_times}, {size_kb:.1f} KB)"
        )

    timings_path = OUT_DIR / "voice_timings_en.json"
    timings_path.write_text(json.dumps(timings_out, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"Saved timings manifest to {timings_path.name}")


def main() -> None:
    parser = argparse.ArgumentParser(description="Generate calm warm English Mentor voice WAVs via ElevenLabs.")
    parser.add_argument("--voice-id", default=DEFAULT_ELEVENLABS_VOICE_ID)
    parser.add_argument("--model-id", default=DEFAULT_ELEVENLABS_MODEL_ID)
    parser.add_argument("--speed", type=float, default=0.88)
    args = parser.parse_args()
    generate_all(args.voice_id, args.model_id, args.speed)


if __name__ == "__main__":
    main()
