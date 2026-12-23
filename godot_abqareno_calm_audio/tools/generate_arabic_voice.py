"""Generate calm, warmly mastered Egyptian/MSA Arabic voice-over WAVs for Grandpa Hakim."""

import argparse
import asyncio
import json
import os
from pathlib import Path
import shutil
import struct
import subprocess
import tempfile
import edge_tts
import miniaudio
import numpy as np

SR_VOICE = 24000
PROJECT_DIR = Path(__file__).resolve().parent.parent
WORKSPACE_DIR = PROJECT_DIR.parent
OUT_DIR = PROJECT_DIR / "assets" / "sfx" / "voice"

VOICES = {
    "eg": "ar-EG-ShakirNeural",
    "msa": "ar-SA-HamedNeural",
}

DEFAULT_ELEVENLABS_VOICE_ID = "yrPIy5b3iLnVLIBfUSw8"
DEFAULT_ELEVENLABS_MODEL_ID = "eleven_multilingual_v2"

# Pause durations (seconds) between sentences 1->2, 2->3, 3->4 for calm storytelling cadence
INTER_PAUSE_SEC = [0.48, 0.48, 0.58]

SCRIPTS = {
    "voice_l1_lever": {
        "eg": [
            "أهلاً يا علي... فاكر لما كنا في الورشة بنجرّب نرفع الحجر التقيل بعصاية خشب صغيرة؟",
            "وقتها علّمتك قانون الرافعة والعزم... العزم بيساوي القوة مضروبة في المسافة بينها وبين نقطة الارتكاز.",
            "يعني كل ما تحط الوزن على الطرف البعيد عن الصخرة، قوتك بتتضاعف من غير ما تحتاج مجهود كبير.",
            "دلوقتي زُق الصندوق الخشبي على الطرف الشمال لجذع الشجرة، عشان يضغط لتحت ويرفعلك الطرف التاني وتعبر الوادي.",
        ],
        "msa": [
            "أهلاً يا علي... هل تذكر حين كنا في الورشة نرفع الحجر الثقيل بعصا خشبية صغيرة؟",
            "وقتها علّمتك قانون الرافعة والعزم... العزم يساوي القوة مضروبةً في المسافة بينها وبين نقطة الارتكاز.",
            "أي أنه كلما وضعت الثقل على الطرف البعيد عن الصخرة، تضاعفت قوتك دون مجهود كبير.",
            "الآن ادفع الصندوق الخشبي إلى الطرف الأيسر لجذع الشجرة، ليضغط لأسفل ويرفع لك الطرف الآخر وتعبر الوادي.",
        ],
    },
    "voice_l1_climb": {
        "eg": [
            "برافو عليك يا بطل... وصلت للحافة العالية، بس نطّة واحدة مش هتكفي تطلّعك فوق.",
            "في الفيزياء، عشان تتغلب على الجاذبية وتوصل لارتفاع أكبر، لازم تبذل شغل وتخزّن طاقة وضع خطوة بخطوة.",
            "لو قسمت المسافة العالية لدرجات صغيرة، جسمك يقدر يرفع نفسه بسهولة من غير ما يتعب.",
            "زُق الصندوق الخشبي جنب الحافة واستخدمه كدرجة، وبعدها امسك في الأعشاب المعلّقة واتسلّق لفوق لحد الهضبة.",
        ],
        "msa": [
            "أحسنت يا بطل... لقد وصلت إلى الحافة العالية، لكن قفزة واحدة لن تكفي للصعود.",
            "في الفيزياء، للتغلب على الجاذبية والوصول لارتفاع أكبر، لا بد من بذل شغل وتخزين طاقة وضع تدريجياً.",
            "إذا قسّمت المسافة العالية إلى درجات صغيرة، استطاع جسمك الارتفاع بسهولة دون عناء.",
            "ادفع الصندوق الخشبي بجانب الحافة واستخدمه كدرجة، ثم تمسّك بالأعشاب المعلّقة وتسلّق حتى الهضبة.",
        ],
    },
    "voice_l1_momentum": {
        "eg": [
            "استنّى يا علي وبُص كويس على الصخرة الكبيرة اللي واقفة فوق قمة التل.",
            "طول ما الصخرة عالية كده، هي مخزّنة جواها طاقة وضع كبيرة جداً بسبب ارتفاعها ووزنها التقيل.",
            "أول ما تسيبها تتدحرج على المنحدر، الجاذبية بتحوّل طاقة الوضع دي لسرعة عالية وزخم قوي جداً.",
            "ابعد السدادة الخشبية الصغيرة من قدامها، وسيب الصخرة تنزل بكل زخمها وتكسّر السد الخشبي القديم وتفتحلك الطريق.",
        ],
        "msa": [
            "تمهّل يا علي وانظر جيداً إلى الصخرة الكبيرة المستقرة فوق قمة التل.",
            "ما دامت الصخرة مرتفعة هكذا، فهي تختزن طاقة وضع كبيرة جداً بسبب ارتفاعها وكتلتها.",
            "بمجرد تركها تتدحرج على المنحدر، تحوّل الجاذبية طاقة الوضع هذه إلى سرعة عالية وزخم قوي.",
            "أبعِد السدادة الخشبية الصغيرة من أمامها، ودَع الصخرة تندفع بزخمها لتحطّم السد القديم وتفتح الطريق.",
        ],
    },
    "voice_l2_momentum": {
        "eg": [
            "المرحلة دي بتفكرني بتجربة الكورة التقيلة اللي عملناها سوا... هنا هنستخدم قانون حفظ الطاقة والزخم.",
            "الزخم بيساوي الكتلة مضروبة في السرعة، يعني كل ما الجسم يكون تقيل وسريع، قوة تصادمه بتبقى هايلة.",
            "لو حاولت تكسر الحاجز بنفسك مش هتقدر، لأن وزنك صغير... لكن الصخرة التقيلة فوق المنحدر عندها طاقة جاهزة.",
            "نُط بحذر فوق الصخرة، وزُق السدادة الخشبية لقدّام، عشان تنطلق الصخرة وتكتسب سرعة وزخم يحطّموا الحاجز بالكامل.",
        ],
        "msa": [
            "تذكّرني هذه المرحلة بتجربة الكرة الثقيلة التي أجريناها معاً... سنستخدم هنا قانون حفظ الطاقة والزخم.",
            "الزخم يساوي الكتلة مضروبة في السرعة؛ فكلما كان الجسم أثقل وأسرع، كانت قوة تصادمه هائلة.",
            "لن تستطيع كسر الحاجز وحدك لصِغَر كتلتك، لكن الصخرة الثقيلة أعلى المنحدر تملك طاقة جاهزة.",
            "اقفز بحذر فوق الصخرة وادفع السدادة الخشبية للأمام، لتنطلق الصخرة وتكتسب زخماً يحطّم الحاجز بالكامل.",
        ],
    },
    "voice_l3_buoyancy": {
        "eg": [
            "خلي بالك قدامك حوض ميه عميق وبوابة مقفولة... وهنا وقت قاعدة أرخميدس للطفو والكثافة!",
            "الميه دايماً بتدفع أي جسم ينزل فيها لفوق بقوة طفو... لكن مصير الجسم بيتحدد حسب كثافته مقارنة بالميه.",
            "الحديد كثافته أكبر بكتير من الميه، فبيغوص لتحت مهما كان... أما الخشب فكثافته أقل، عشان كده بيطفو على السطح.",
            "وقّع الثقل الحديدي في الميه عشان يغوص ويضغط المفتاح ويفتح البوابة، وبعدها زُق الطوف الخشبي ونُط فوقه للناحية التانية.",
        ],
        "msa": [
            "انتبه، أمامك حوض ماء عميق وبوابة مغلقة... وهنا يأتي دور قاعدة أرخميدس للطفو والكثافة!",
            "يدفع الماء أي جسم يغمر فيه للأعلى بقوة طفو، لكن مصير الجسم يتحدد بكثافته مقارنة بالماء.",
            "كثافة الحديد أكبر بكثير من الماء فيغوص للأسفل، أما الخشب فكثافته أقل ولذلك يطفو على السطح.",
            "ألقِ الثقل الحديدي في الماء ليغوص ويضغط المفتاح ويفتح البوابة، ثم ادفع الطوف الخشبي واقفز فوقه للضفة الأخرى.",
        ],
    },
}


async def _synth_phrase_mp3(text: str, voice: str, rate: str, pitch: str) -> bytes:
    comm = edge_tts.Communicate(text, voice, rate=rate, pitch=pitch)
    chunks = []
    async for msg in comm.stream():
        if msg["type"] == "audio":
            chunks.append(msg["data"])
    return b"".join(chunks)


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
    # Measure smooth short-window RMS envelope so gentle breaths aren't clipped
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


def _apply_vocal_warmth_eq(sig: np.ndarray, sr: int) -> np.ndarray:
    n = sig.size
    if n < 64:
        return sig
    spec = np.fft.rfft(sig)
    freqs = np.fft.rfftfreq(n, 1.0 / float(sr))

    # 1. Sub-rumble roll-off below 75 Hz
    hp = np.where(freqs < 75.0, (freqs / 75.0) ** 2.2, 1.0)
    # 2. Warm grandfather chest body (+2.2 dB @ 190 Hz)
    chest_db = 2.2 * np.exp(-0.5 * ((np.log2(np.maximum(freqs, 20.0) / 190.0)) / 0.55) ** 2)
    # 3. Natural vocal presence (+0.8 dB @ 1.2 kHz)
    pres_db = 0.8 * np.exp(-0.5 * ((np.log2(np.maximum(freqs, 20.0) / 1200.0)) / 0.60) ** 2)
    # 4. Smooth metallic TTS sibilance/harshness (-2.8 dB across 4.2-7.5 kHz)
    harsh_db = -2.8 * np.exp(-0.5 * ((np.log2(np.maximum(freqs, 20.0) / 5600.0)) / 0.45) ** 2)
    # 5. Gentle top roll-off above 9.5 kHz (-4.5 dB shelf)
    hf_t = np.clip((freqs - 8000.0) / 4000.0, 0.0, 1.0)
    top_db = -4.5 * (hf_t ** 1.4)

    gain = hp * (10.0 ** ((chest_db + pres_db + harsh_db + top_db) / 20.0))
    return np.fft.irfft(spec * gain, n=n)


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

    # Comfortable narrator loudness (~ -16 dBFS RMS) then warm soft-clipping ceiling at -1.5 dBFS (0.84)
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
    """Load ELEVENLABS_API_KEY (and optional vars) from workspace/project .env without printing secrets."""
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
    tmp_fd, tmp_name = tempfile.mkstemp(suffix=".mp3", prefix="el_phrase_")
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


async def generate_all(
    engine: str,
    dialect: str,
    rate: str,
    pitch: str,
    voice_id: str,
    model_id: str,
    speed: float,
) -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    voice = VOICES[dialect] if engine == "edge" else voice_id
    timings_out: dict[str, dict] = {}
    rng = np.random.default_rng(2026)
    cli_env = _load_dotenv_keys() if engine == "elevenlabs" else {}

    for idx_clip, (clip_id, langs) in enumerate(SCRIPTS.items()):
        sentences = langs[dialect]
        parts: list[np.ndarray] = []
        caption_times: list[float] = []
        cursor_samples = int(0.08 * SR_VOICE)
        parts.append(np.zeros(cursor_samples, dtype=np.float64))

        for s_idx, sentence in enumerate(sentences):
            caption_times.append(round(float(cursor_samples) / float(SR_VOICE), 2))
            if engine == "elevenlabs":
                prev_txt = sentences[s_idx - 1] if s_idx > 0 else None
                next_txt = sentences[s_idx + 1] if s_idx + 1 < len(sentences) else None
                mp3_bytes = _synth_phrase_elevenlabs_mp3(
                    sentence, voice_id, model_id, speed, prev_txt, next_txt, cli_env
                )
            else:
                mp3_bytes = await _synth_phrase_mp3(sentence, voice, rate, pitch)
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
        warm = _apply_gentle_highpass(full, SR_VOICE) if engine == "elevenlabs" else _apply_vocal_warmth_eq(full, SR_VOICE)
        warm = warm + _room_air_bed(rng, warm.size, SR_VOICE)

        out_path = OUT_DIR / f"{clip_id}.wav"
        _write_wav_16bit(out_path, warm, SR_VOICE)
        dur = float(warm.size) / float(SR_VOICE)
        size_kb = out_path.stat().st_size / 1024.0
        timings_out[clip_id] = {
            "engine": engine,
            "voice": voice,
            "duration_sec": round(dur, 2),
            "caption_times": caption_times,
            "captions": sentences,
        }
        print(
            f"Generated {out_path.name} ({engine}:{voice}, "
            f"dur={dur:.2f}s, times={caption_times}, {size_kb:.1f} KB)"
        )

    timings_path = OUT_DIR / "voice_timings.json"
    timings_path.write_text(json.dumps(timings_out, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"Saved timings manifest to {timings_path.name}")


def main() -> None:
    parser = argparse.ArgumentParser(description="Generate calm warm Arabic Mentor voice WAVs.")
    parser.add_argument("--engine", choices=["edge", "elevenlabs"], default="edge")
    parser.add_argument("--dialect", choices=["eg", "msa"], default="eg")
    parser.add_argument("--rate", default="-20%")
    parser.add_argument("--pitch", default="-8Hz")
    parser.add_argument("--voice-id", default=DEFAULT_ELEVENLABS_VOICE_ID)
    parser.add_argument("--model-id", default=DEFAULT_ELEVENLABS_MODEL_ID)
    parser.add_argument("--speed", type=float, default=0.85)
    args = parser.parse_args()
    asyncio.run(
        generate_all(
            args.engine,
            args.dialect,
            args.rate,
            args.pitch,
            args.voice_id,
            args.model_id,
            args.speed,
        )
    )


if __name__ == "__main__":
    main()
