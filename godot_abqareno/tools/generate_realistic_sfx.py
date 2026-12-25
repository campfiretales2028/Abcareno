"""Generate realistic Foley SFX, continuous physics loops, and stereo ambience/music for Abqareno."""

from pathlib import Path
import struct
import numpy as np

SR_SFX = 44100
SR_AMB = 22050
OUT_DIR = Path(__file__).resolve().parent.parent / "assets" / "sfx"


def write_wav(path: Path, samples: np.ndarray, sample_rate: int = SR_SFX, loop: bool = False) -> None:
    arr = np.asarray(samples, dtype=np.float64)
    # Strip any DC offset cleanly across channels
    if arr.ndim == 1:
        arr = arr - np.mean(arr)
        channels = 1
        num_frames = arr.shape[0]
        if not loop:
            fade_n = min(int(0.002 * sample_rate), max(1, num_frames // 8))
            if fade_n > 1:
                ramp = np.linspace(0.0, 1.0, fade_n)
                arr = arr.copy()
                arr[:fade_n] *= ramp
                arr[-fade_n:] *= ramp[::-1]
        interleaved = arr
    elif arr.ndim == 2 and arr.shape[1] == 2:
        arr = arr - np.mean(arr, axis=0, keepdims=True)
        channels = 2
        num_frames = arr.shape[0]
        if not loop:
            fade_n = min(int(0.002 * sample_rate), max(1, num_frames // 8))
            if fade_n > 1:
                ramp = np.linspace(0.0, 1.0, fade_n)[:, None]
                arr = arr.copy()
                arr[:fade_n] *= ramp
                arr[-fade_n:] *= ramp[::-1]
        interleaved = arr.reshape(-1)
    else:
        raise ValueError(f"Unsupported sample shape: {arr.shape}")

    # Enforce <= -1.2 dBFS peak ceiling (0.87) with warm soft clipping
    peak = np.max(np.abs(interleaved))
    if peak > 0.87:
        interleaved = np.tanh(interleaved / peak * 1.45) / np.tanh(1.45) * 0.85

    # Re-center DC cleanly after edge fades & soft-clipping
    if channels == 1:
        interleaved = interleaved - np.mean(interleaved)
    else:
        pair = interleaved.reshape(-1, 2)
        interleaved = (pair - np.mean(pair, axis=0, keepdims=True)).reshape(-1)

    pcm = np.clip(np.round(interleaved * 32767.0), -32768, 32767).astype("<i2")
    pcm_bytes = pcm.tobytes()
    data_size = len(pcm_bytes)

    smpl_bytes = b""
    if loop:
        sample_period_ns = int(round(1_000_000_000.0 / float(sample_rate)))
        smpl_payload = struct.pack(
            "<9I6I",
            0,  # manufacturer
            0,  # product
            sample_period_ns,
            60,  # MIDI unity note
            0,  # MIDI pitch fraction
            0,  # SMPTE format
            0,  # SMPTE offset
            1,  # num sample loops
            0,  # sampler data
            0,  # loop cue point id
            0,  # loop type: 0 = forward
            0,  # loop start frame
            max(0, num_frames - 1),  # loop end frame
            0,  # fraction
            0,  # play count (0 = infinite)
        )
        smpl_bytes = b"smpl" + struct.pack("<I", len(smpl_payload)) + smpl_payload

    riff_size = 4 + 24 + 8 + data_size + len(smpl_bytes)
    byte_rate = sample_rate * channels * 2
    block_align = channels * 2

    header = struct.pack(
        "<4sI4s4sIHHIIHH4sI",
        b"RIFF",
        riff_size,
        b"WAVE",
        b"fmt ",
        16,
        1,  # PCM
        channels,
        sample_rate,
        byte_rate,
        block_align,
        16,  # bits per sample
        b"data",
        data_size,
    )

    path.parent.mkdir(parents=True, exist_ok=True)
    with open(path, "wb") as f:
        f.write(header)
        f.write(pcm_bytes)
        if smpl_bytes:
            f.write(smpl_bytes)


def fft_shape_noise(rng: np.random.Generator, n: int, sr: int, mag_curve_fn) -> np.ndarray:
    white = rng.standard_normal(n)
    spec = np.fft.rfft(white)
    freqs = np.fft.rfftfreq(n, 1.0 / sr)
    mag = mag_curve_fn(freqs)
    mag[0] = 0.0
    out = np.fft.irfft(spec * mag, n=n)
    std = np.std(out)
    return out / max(std, 1e-8)


def fft_filter(sig: np.ndarray, sr: int, mag_curve_fn) -> np.ndarray:
    n = sig.shape[0]
    spec = np.fft.rfft(sig)
    freqs = np.fft.rfftfreq(n, 1.0 / sr)
    mag = mag_curve_fn(freqs)
    mag[0] = 0.0
    return np.fft.irfft(spec * mag, n=n)


def bandpass_curve(low_hz: float, high_hz: float, tilt: float = -0.3):
    def curve(f: np.ndarray) -> np.ndarray:
        f_safe = np.maximum(f, 1.0)
        hp = (f_safe / low_hz) ** 2 / (1.0 + (f_safe / low_hz) ** 2)
        lp = 1.0 / (1.0 + (f_safe / high_hz) ** 3)
        slope = (f_safe / max(low_hz, 20.0)) ** tilt
        return hp * lp * slope

    return curve


def early_reflections(sig: np.ndarray, sr: int, delays_ms=(11.0, 19.0, 31.0, 44.0), gains=(0.11, 0.07, 0.045, 0.025)) -> np.ndarray:
    out = sig.copy()
    lp_sig = fft_filter(sig, sr, bandpass_curve(90.0, 2400.0, -0.4))
    for d_ms, g in zip(delays_ms, gains):
        d = int(round(d_ms * 0.001 * sr))
        if 0 < d < len(out):
            out[d:] += lp_sig[:-d] * g
    return out


def make_loop_crossfade(sig: np.ndarray, fade_frames: int) -> np.ndarray:
    """Overlap-add equal-power crossfade using circular wrapping + DC removal."""
    n = sig.shape[0]
    cf = min(fade_frames, n // 4)
    if cf < 8:
        return sig - np.mean(sig, axis=0, keepdims=(sig.ndim == 2))
    theta = np.linspace(0.0, np.pi * 0.5, cf)
    w_in = np.sin(theta)
    w_out = np.cos(theta)
    if sig.ndim == 2:
        w_in = w_in[:, None]
        w_out = w_out[:, None]
    trimmed = sig[:-cf].copy()
    trimmed[:cf] = sig[:cf] * w_in + sig[-cf:] * w_out
    return trimmed - np.mean(trimmed, axis=0, keepdims=(trimmed.ndim == 2))


def norm_peak(sig: np.ndarray, target: float = 0.85) -> np.ndarray:
    pk = np.max(np.abs(sig))
    if pk < 1e-8:
        return sig
    return sig * (target / pk)


def gen_steps() -> None:
    dur = 0.125
    n = int(dur * SR_SFX)
    t = np.arange(n) / SR_SFX
    for idx in range(1, 5):
        rng = np.random.default_rng(1000 + idx * 73)
        # Grass bristle & soil crunch (upper mid pink-filtered noise)
        brush_f0 = rng.uniform(520.0, 680.0)
        brush_f1 = rng.uniform(2600.0, 3400.0)
        brush_noise = fft_shape_noise(rng, n, SR_SFX, bandpass_curve(brush_f0, brush_f1, -0.45))
        # Subtle two-stage heel -> toe scuff
        env_heel = np.exp(-t * rng.uniform(38.0, 48.0)) * np.minimum(1.0, t / 0.006)
        toe_t = np.maximum(0.0, t - rng.uniform(0.024, 0.036))
        env_toe = np.where(t > 0.024, np.exp(-toe_t * 44.0) * np.minimum(1.0, toe_t / 0.008), 0.0)
        brush = brush_noise * (env_heel * 0.55 + env_toe * 0.48)

        # Muted earth thump (filtered low-band noise, zero pitched sine wave)
        earth_noise = fft_shape_noise(rng, n, SR_SFX, bandpass_curve(55.0, 145.0, -0.7))
        env_earth = np.exp(-t * 42.0) * np.minimum(1.0, t / 0.004)
        earth = earth_noise * env_earth * 0.52

        sig = norm_peak(early_reflections(brush + earth, SR_SFX, (9.0, 18.0), (0.06, 0.03)), 0.78)
        write_wav(OUT_DIR / f"step_{idx}.wav", sig, SR_SFX)


def gen_wood_steps() -> None:
    """Warm resonant oak-plank footsteps for TreeTrunk, crates, and wooden rafts."""
    dur = 0.14
    n = int(dur * SR_SFX)
    t = np.arange(n) / SR_SFX
    wood_modes = [138.0, 224.0, 356.0, 560.0]
    for idx in range(1, 4):
        rng = np.random.default_rng(1450 + idx * 67)
        pitch = rng.uniform(0.94, 1.07)
        body = np.zeros(n, dtype=np.float64)
        for k, f in enumerate(wood_modes):
            fk = f * pitch * rng.uniform(0.98, 1.02)
            ph = rng.uniform(0.0, 2.0 * np.pi)
            body += np.sin(2.0 * np.pi * fk * t + ph) * np.exp(-t * (32.0 + k * 14.0)) / (1.0 + k * 0.55)
        body /= max(np.std(body), 1e-6)

        sole = fft_shape_noise(rng, n, SR_SFX, bandpass_curve(180.0, 1450.0, -0.45))
        scuff = fft_shape_noise(rng, n, SR_SFX, bandpass_curve(950.0, 3100.0, -0.35))
        env_h = np.exp(-t * 48.0) * np.minimum(1.0, t / 0.002)
        toe_t = np.maximum(0.0, t - 0.024)
        env_toe = np.where(t > 0.024, np.exp(-toe_t * 42.0) * np.minimum(1.0, toe_t / 0.005), 0.0)

        sig = body * env_h * 0.42 + sole * (env_h * 0.55 + env_toe * 0.36) + scuff * (env_h * 0.25 + env_toe * 0.28)
        sig = norm_peak(early_reflections(sig, SR_SFX, (8.0, 17.0), (0.08, 0.04)), 0.78)
        write_wav(OUT_DIR / f"step_wood_{idx}.wav", sig, SR_SFX)


def _boy_effort_breath(rng: np.random.Generator, dur: float, f0_start: float, f0_end: float,
                       formants_hz: tuple = (520.0, 1450.0, 2650.0), breathiness: float = 0.45) -> np.ndarray:
    """Subtle young-boy vocal effort pulse (soft glottal source + formant-shaped breath)."""
    n = int(dur * SR_SFX)
    t = np.arange(n) / SR_SFX
    u = np.clip(t / max(dur, 1e-4), 0.0, 1.0)
    f_inst = f0_start + (f0_end - f0_start) * (u ** 0.75)
    phase = np.cumsum(2.0 * np.pi * f_inst / SR_SFX)
    # Warm soft glottal harmonic stack (rapid roll-off so it stays natural and breathy)
    glottal = (
        np.sin(phase) * 0.65
        + np.sin(2.0 * phase) * 0.28
        + np.sin(3.0 * phase) * 0.11
        + np.sin(4.0 * phase) * 0.04
    )
    breath = fft_shape_noise(rng, n, SR_SFX, bandpass_curve(450.0, 3200.0, -0.35))

    def vocal_tract_curve(f: np.ndarray) -> np.ndarray:
        resp = np.zeros_like(f)
        bws = (95.0, 170.0, 240.0)
        gains = (1.0, 0.55, 0.24)
        for fk, bw, gk in zip(formants_hz, bws, gains):
            resp += gk * np.exp(-0.5 * ((f - fk) / bw) ** 2)
        return resp * (1.0 / (1.0 + (f / 3600.0) ** 3))

    shaped_voice = fft_filter(glottal * (1.0 - breathiness * 0.45) + breath * breathiness, SR_SFX, vocal_tract_curve)
    shaped_voice /= max(np.std(shaped_voice), 1e-6)
    env = np.minimum(1.0, t / 0.018) * (np.sin(np.pi * np.clip(u, 0.0, 1.0)) ** 0.75) * np.exp(-t * 6.5)
    return shaped_voice * env


def gen_jumps() -> None:
    dur = 0.21
    n = int(dur * SR_SFX)
    t = np.arange(n) / SR_SFX
    for idx in range(1, 4):
        rng = np.random.default_rng(2000 + idx * 59)
        cloth = fft_shape_noise(rng, n, SR_SFX, bandpass_curve(280.0, 1700.0, -0.50))
        grass = fft_shape_noise(rng, n, SR_SFX, bandpass_curve(850.0, 3800.0, -0.35))
        low_push = fft_shape_noise(rng, n, SR_SFX, bandpass_curve(65.0, 165.0, -0.6))
        env_cloth = np.sin(np.pi * np.clip(t / 0.16, 0.0, 1.0)) * np.exp(-t * 11.0)
        env_grass = np.exp(-t * 34.0) * np.minimum(1.0, t / 0.005)
        effort = _boy_effort_breath(
            rng, dur,
            f0_start=rng.uniform(248.0, 266.0),
            f0_end=rng.uniform(295.0, 322.0),
            formants_hz=(540.0, 1480.0, 2600.0),
            breathiness=0.50,
        )
        # Delay vocal effort slightly (18ms) after boot push-off for realism
        delay = int(0.018 * SR_SFX)
        effort_delayed = np.zeros(n, dtype=np.float64)
        effort_delayed[delay:] = effort[:-delay]
        sig = cloth * env_cloth * 0.48 + grass * env_grass * 0.34 + low_push * env_grass * 0.36 + effort_delayed * 0.32
        sig = norm_peak(early_reflections(sig, SR_SFX, (12.0, 24.0), (0.08, 0.04)), 0.78)
        write_wav(OUT_DIR / f"jump_{idx}.wav", sig, SR_SFX)


def gen_climb_sounds() -> None:
    # 1. climb_grab_1..2: two-handed palm slap/grip onto rock/wood edge + leather shift
    dur_grab = 0.20
    n_g = int(dur_grab * SR_SFX)
    t_g = np.arange(n_g) / SR_SFX
    for idx in range(1, 3):
        rng = np.random.default_rng(2600 + idx * 41)
        palm = fft_shape_noise(rng, n_g, SR_SFX, bandpass_curve(160.0, 1300.0, -0.45))
        grit = fft_shape_noise(rng, n_g, SR_SFX, bandpass_curve(950.0, 3600.0, -0.30))
        thump = fft_shape_noise(rng, n_g, SR_SFX, bandpass_curve(55.0, 155.0, -0.70))
        # Slight left-right two-hand stagger (14 ms apart)
        dt2 = np.maximum(0.0, t_g - 0.014)
        env_p = np.exp(-t_g * 44.0) * np.minimum(1.0, t_g / 0.002) + np.where(t_g > 0.014, np.exp(-dt2 * 48.0) * 0.70, 0.0)
        env_l = np.exp(-t_g * 32.0) * np.minimum(1.0, t_g / 0.003)
        cloth = fft_shape_noise(rng, n_g, SR_SFX, bandpass_curve(350.0, 1900.0, -0.5)) * np.exp(-t_g * 16.0)
        sig = palm * env_p * 0.60 + grit * env_p * 0.35 + thump * env_l * 0.55 + cloth * 0.22
        write_wav(OUT_DIR / f"climb_grab_{idx}.wav", norm_peak(early_reflections(sig, SR_SFX), 0.80), SR_SFX)

    # 2. climb_step_1..3: alternating hand-hold scuff + boot sole rub while ascending
    dur_st = 0.16
    n_s = int(dur_st * SR_SFX)
    t_s = np.arange(n_s) / SR_SFX
    for idx in range(1, 4):
        rng = np.random.default_rng(2700 + idx * 53)
        hand_rub = fft_shape_noise(rng, n_s, SR_SFX, bandpass_curve(320.0, 2400.0, -0.4))
        boot_tap = fft_shape_noise(rng, n_s, SR_SFX, bandpass_curve(75.0, 260.0, -0.6))
        dt_b = np.maximum(0.0, t_s - 0.028)
        env_h = np.sin(np.pi * np.clip(t_s / 0.09, 0.0, 1.0)) * np.exp(-t_s * 18.0)
        env_b = np.where(t_s > 0.028, np.exp(-dt_b * 36.0) * np.minimum(1.0, dt_b / 0.004), 0.0)
        sig = hand_rub * env_h * 0.52 + boot_tap * env_b * 0.58
        write_wav(OUT_DIR / f"climb_step_{idx}.wav", norm_peak(early_reflections(sig, SR_SFX, (10.0, 20.0), (0.06, 0.03)), 0.74), SR_SFX)

    # 3. climb_effort_1..2: realistic short pull-up effort breath/exhale + cloth strain
    dur_ef = 0.25
    n_e = int(dur_ef * SR_SFX)
    t_e = np.arange(n_e) / SR_SFX
    for idx in range(1, 3):
        rng = np.random.default_rng(2800 + idx * 67)
        effort = _boy_effort_breath(
            rng, dur_ef,
            f0_start=rng.uniform(210.0, 224.0),
            f0_end=rng.uniform(242.0, 262.0),
            formants_hz=(460.0, 1280.0, 2450.0),
            breathiness=0.58,
        )
        cloth = fft_shape_noise(rng, n_e, SR_SFX, bandpass_curve(260.0, 1600.0, -0.55))
        env_c = np.sin(np.pi * np.clip(t_e / 0.22, 0.0, 1.0)) * 0.35
        sig = effort * 0.68 + cloth * env_c
        write_wav(OUT_DIR / f"climb_effort_{idx}.wav", norm_peak(early_reflections(sig, SR_SFX, (12.0, 25.0), (0.08, 0.04)), 0.76), SR_SFX)


def gen_crouch_sounds() -> None:
    # 1. crouch_cloth_1..2: soft fabric rustle + backpack leather flex when ducking
    dur_c = 0.17
    n_c = int(dur_c * SR_SFX)
    t_c = np.arange(n_c) / SR_SFX
    for idx in range(1, 3):
        rng = np.random.default_rng(2900 + idx * 43)
        fabric = fft_shape_noise(rng, n_c, SR_SFX, bandpass_curve(240.0, 1600.0, -0.50))
        leather = fft_shape_noise(rng, n_c, SR_SFX, bandpass_curve(120.0, 420.0, -0.65))
        env_f = np.sin(np.pi * np.clip(t_c / 0.14, 0.0, 1.0)) * np.exp(-t_c * 13.0)
        env_l = np.exp(-t_c * 24.0) * np.minimum(1.0, t_c / 0.008)
        sig = fabric * env_f * 0.62 + leather * env_l * 0.44
        write_wav(OUT_DIR / f"crouch_cloth_{idx}.wav", norm_peak(early_reflections(sig, SR_SFX, (10.0, 19.0), (0.06, 0.03)), 0.70), SR_SFX)

    # 2. crouch_slide_1..2: grass/soil slide friction + turf weight + cloth whoosh
    dur_s = 0.36
    n_s = int(dur_s * SR_SFX)
    t_s = np.arange(n_s) / SR_SFX
    for idx in range(1, 3):
        rng = np.random.default_rng(2950 + idx * 59)
        slide_grit = fft_shape_noise(rng, n_s, SR_SFX, bandpass_curve(450.0, 3200.0, -0.35))
        turf_low = fft_shape_noise(rng, n_s, SR_SFX, bandpass_curve(70.0, 210.0, -0.65))
        whoosh = fft_shape_noise(rng, n_s, SR_SFX, bandpass_curve(220.0, 1200.0, -0.55))
        env_s = np.minimum(1.0, t_s / 0.020) * np.exp(-t_s * 6.5)
        env_l = np.minimum(1.0, t_s / 0.012) * np.exp(-t_s * 9.5)
        sig = slide_grit * env_s * 0.56 + turf_low * env_l * 0.52 + whoosh * env_s * 0.32
        write_wav(OUT_DIR / f"crouch_slide_{idx}.wav", norm_peak(early_reflections(sig, SR_SFX, (12.0, 24.0), (0.08, 0.04)), 0.78), SR_SFX)


def gen_lands() -> None:
    dur = 0.24
    n = int(dur * SR_SFX)
    t = np.arange(n) / SR_SFX
    for idx in range(1, 3):
        rng = np.random.default_rng(3000 + idx * 83)
        sub_earth = fft_shape_noise(rng, n, SR_SFX, bandpass_curve(42.0, 130.0, -0.8))
        turf = fft_shape_noise(rng, n, SR_SFX, bandpass_curve(220.0, 1400.0, -0.5))
        gravel = fft_shape_noise(rng, n, SR_SFX, bandpass_curve(1200.0, 4200.0, -0.25))

        env_sub = np.exp(-t * 24.0) * np.minimum(1.0, t / 0.003)
        # Left boot then micro-staggered right boot (14 ms apart)
        t2 = np.maximum(0.0, t - 0.015)
        env_turf = np.exp(-t * 30.0) * np.minimum(1.0, t / 0.004) + np.where(t > 0.015, np.exp(-t2 * 34.0) * 0.55, 0.0)
        env_gravel = np.exp(-t * 42.0) * np.minimum(1.0, t / 0.003)

        sig = sub_earth * env_sub * 0.85 + turf * env_turf * 0.55 + gravel * env_gravel * 0.32
        sig = norm_peak(early_reflections(sig, SR_SFX), 0.86)
        write_wav(OUT_DIR / f"land_{idx}.wav", sig, SR_SFX)


def _modal_impact(rng: np.random.Generator, dur: float, modes_hz: list, base_decay: float,
                  noise_band: tuple, noise_decay: float, noise_mix: float,
                  low_band: tuple, low_decay: float, low_mix: float) -> np.ndarray:
    n = int(dur * SR_SFX)
    t = np.arange(n) / SR_SFX
    body = np.zeros(n, dtype=np.float64)
    # Tightly damped, slightly noise-modulated inharmonic body resonances (hollow cavity, no bell!)
    for k, f in enumerate(modes_hz):
        freq_jitter = f * rng.uniform(0.97, 1.03)
        phase = rng.uniform(0.0, 2.0 * np.pi)
        # Higher frequencies damp much faster in wood/stone/dull iron
        damp = base_decay * (1.0 + k * 0.58)
        amp = 1.0 / (1.0 + k * 0.62)
        attack = np.minimum(1.0, t / 0.0018)
        body += np.sin(2.0 * np.pi * freq_jitter * t + phase) * np.exp(-t * damp) * attack * amp
    body /= max(np.std(body), 1e-6)

    crack = fft_shape_noise(rng, n, SR_SFX, bandpass_curve(noise_band[0], noise_band[1], -0.25))
    crack *= np.exp(-t * noise_decay) * np.minimum(1.0, t / 0.0008)

    thump = fft_shape_noise(rng, n, SR_SFX, bandpass_curve(low_band[0], low_band[1], -0.6))
    thump *= np.exp(-t * low_decay) * np.minimum(1.0, t / 0.002)

    return body * 0.42 + crack * noise_mix + thump * low_mix


def gen_wood_hits() -> None:
    # Hollow pine crate impact: fast-damped wooden cavity modes, sharp knock transient, zero bell ring
    base_modes = [118.0, 174.0, 263.0, 388.0, 542.0, 745.0, 990.0]
    for idx in range(1, 5):
        rng = np.random.default_rng(4000 + idx * 97)
        pitch_shift = rng.uniform(0.93, 1.08)
        modes = [m * pitch_shift for m in base_modes]
        sig = _modal_impact(
            rng, 0.24, modes, base_decay=28.0,
            noise_band=(550.0, 2800.0), noise_decay=55.0, noise_mix=0.68,
            low_band=(55.0, 160.0), low_decay=32.0, low_mix=0.65,
        )
        sig = norm_peak(early_reflections(sig, SR_SFX), 0.86)
        write_wav(OUT_DIR / f"wood_hit_{idx}.wav", sig, SR_SFX)


def gen_trunk_thuds() -> None:
    # Heavy dense oak trunk settling onto rock/meadow soil
    base_modes = [68.0, 108.0, 164.0, 248.0, 345.0]
    for idx in range(1, 4):
        rng = np.random.default_rng(4500 + idx * 61)
        modes = [m * rng.uniform(0.94, 1.06) for m in base_modes]
        sig = _modal_impact(
            rng, 0.36, modes, base_decay=19.0,
            noise_band=(260.0, 1650.0), noise_decay=36.0, noise_mix=0.55,
            low_band=(38.0, 105.0), low_decay=18.0, low_mix=0.95,
        )
        # Subtle secondary rock/bark settle 32ms later
        n = sig.shape[0]
        t = np.arange(n) / SR_SFX
        settle_t = np.maximum(0.0, t - 0.032)
        settle = fft_shape_noise(rng, n, SR_SFX, bandpass_curve(140.0, 900.0, -0.4))
        sig += np.where(t > 0.032, settle * np.exp(-settle_t * 38.0) * 0.22, 0.0)
        sig = norm_peak(early_reflections(sig, SR_SFX), 0.88)
        write_wav(OUT_DIR / f"trunk_thud_{idx}.wav", sig, SR_SFX)


def gen_stone_hits() -> None:
    # Dense granite boulder knock + pebble scatter
    base_modes = [195.0, 338.0, 560.0, 890.0, 1340.0]
    for idx in range(1, 4):
        rng = np.random.default_rng(5000 + idx * 71)
        modes = [m * rng.uniform(0.92, 1.08) for m in base_modes]
        sig = _modal_impact(
            rng, 0.30, modes, base_decay=34.0,
            noise_band=(850.0, 4800.0), noise_decay=48.0, noise_mix=0.80,
            low_band=(45.0, 140.0), low_decay=26.0, low_mix=0.72,
        )
        n = sig.shape[0]
        t = np.arange(n) / SR_SFX
        # Micro-pebble scatter ticks after heavy stone strike
        for p_delay, p_amp in [(0.042, 0.16), (0.078, 0.10), (0.118, 0.07)]:
            pebble = fft_shape_noise(rng, n, SR_SFX, bandpass_curve(1600.0, 5200.0, -0.2))
            dt = np.maximum(0.0, t - p_delay)
            sig += np.where(t > p_delay, pebble * np.exp(-dt * 95.0) * p_amp, 0.0)
        sig = norm_peak(early_reflections(sig, SR_SFX), 0.86)
        write_wav(OUT_DIR / f"stone_hit_{idx}.wav", sig, SR_SFX)


def gen_iron_hits() -> None:
    # Heavy solid cast-iron block clunk: dense deadened modes, NOT a chime bell
    base_modes = [212.0, 368.0, 595.0, 910.0, 1380.0, 1840.0]
    for idx in range(1, 4):
        rng = np.random.default_rng(5500 + idx * 89)
        modes = [m * rng.uniform(0.95, 1.05) for m in base_modes]
        sig = _modal_impact(
            rng, 0.30, modes, base_decay=24.0,
            noise_band=(700.0, 4200.0), noise_decay=62.0, noise_mix=0.58,
            low_band=(55.0, 150.0), low_decay=24.0, low_mix=0.78,
        )
        sig = norm_peak(early_reflections(sig, SR_SFX), 0.85)
        write_wav(OUT_DIR / f"iron_hit_{idx}.wav", sig, SR_SFX)


def gen_dull_thuds() -> None:
    base_modes = [62.0, 98.0, 146.0, 215.0]
    for idx in range(1, 3):
        rng = np.random.default_rng(6000 + idx * 43)
        sig = _modal_impact(
            rng, 0.28, base_modes, base_decay=22.0,
            noise_band=(180.0, 950.0), noise_decay=34.0, noise_mix=0.52,
            low_band=(36.0, 110.0), low_decay=19.0, low_mix=0.95,
        )
        sig = norm_peak(early_reflections(sig, SR_SFX), 0.86)
        write_wav(OUT_DIR / f"dull_thud_{idx}.wav", sig, SR_SFX)


def gen_shatter() -> None:
    dur = 0.72
    n = int(dur * SR_SFX)
    t = np.arange(n) / SR_SFX
    rng = np.random.default_rng(7070)
    # Initial heavy structural impact
    sig = _modal_impact(
        rng, dur, [74.0, 118.0, 188.0, 310.0], base_decay=16.0,
        noise_band=(300.0, 3800.0), noise_decay=24.0, noise_mix=0.85,
        low_band=(34.0, 115.0), low_decay=11.0, low_mix=1.05,
    )
    # 5 staggered snapping wooden planks
    snap_times = [0.008, 0.034, 0.068, 0.105, 0.145]
    for st_t in snap_times:
        dt = np.maximum(0.0, t - st_t)
        snap = fft_shape_noise(rng, n, SR_SFX, bandpass_curve(750.0, 4600.0, -0.25))
        snap_body = np.sin(2.0 * np.pi * rng.uniform(210.0, 420.0) * dt) * np.exp(-dt * 42.0) * 0.25
        sig += np.where(t >= st_t, snap * np.exp(-dt * 52.0) * 0.55 + snap_body, 0.0)

    # Cascading splinter debris hitting ground (160ms..620ms)
    for k in range(10):
        dt_0 = rng.uniform(0.16, 0.56)
        dt = np.maximum(0.0, t - dt_0)
        amp = rng.uniform(0.10, 0.24) * (1.0 - dt_0 * 0.9)
        clatter = fft_shape_noise(rng, n, SR_SFX, bandpass_curve(420.0, 2600.0, -0.3))
        sig += np.where(t >= dt_0, clatter * np.exp(-dt * 65.0) * amp, 0.0)

    sig = early_reflections(sig, SR_SFX)
    sig = norm_peak(np.tanh(norm_peak(sig, 1.0) * 2.2), 0.85)
    write_wav(OUT_DIR / "shatter.wav", sig, SR_SFX)


def gen_splashes() -> None:
    dur = 0.58
    n = int(dur * SR_SFX)
    t = np.arange(n) / SR_SFX
    for idx in range(1, 3):
        rng = np.random.default_rng(8000 + idx * 101)
        # Low water displacement slap + high turbulent spray
        slap = fft_shape_noise(rng, n, SR_SFX, bandpass_curve(55.0, 240.0, -0.5))
        spray = fft_shape_noise(rng, n, SR_SFX, bandpass_curve(550.0, 4800.0, -0.35))
        mist = fft_shape_noise(rng, n, SR_SFX, bandpass_curve(1800.0, 6800.0, -0.25))

        env_slap = np.exp(-t * 16.0) * np.minimum(1.0, t / 0.004)
        env_spray = np.exp(-t * 8.5) * np.minimum(1.0, t / 0.010)
        env_mist = np.where(t > 0.02, np.exp(-(t - 0.02) * 5.8) * np.minimum(1.0, (t - 0.02) / 0.04), 0.0)

        sig = slap * env_slap * 0.65 + spray * env_spray * 0.58 + mist * env_mist * 0.25

        # 12 organic Minnaert rising-pitch underwater bubbles
        for _ in range(12):
            b_t0 = rng.uniform(0.05, 0.44)
            f0 = rng.uniform(260.0, 760.0)
            b_dur = rng.uniform(0.028, 0.055)
            dt = np.maximum(0.0, t - b_t0)
            mask = (t >= b_t0) & (dt < b_dur)
            # Pitch chirps upward as bubble rises toward lower pressure
            inst_f = f0 + 1800.0 * (dt ** 1.1)
            phase = 2.0 * np.pi * (f0 * dt + 1800.0 / 2.1 * (dt ** 2.1))
            b_env = np.sin(np.pi * np.clip(dt / b_dur, 0.0, 1.0)) * np.exp(-dt * 24.0)
            sig += np.where(mask, np.sin(phase) * b_env * rng.uniform(0.06, 0.14), 0.0)

        sig = norm_peak(early_reflections(sig, SR_SFX), 0.86)
        write_wav(OUT_DIR / f"splash_{idx}.wav", sig, SR_SFX)


def gen_switch_lock() -> None:
    dur = 0.40
    n = int(dur * SR_SFX)
    t = np.arange(n) / SR_SFX
    rng = np.random.default_rng(9100)
    # 1. Heavy stone pressure-plate thud at t=0
    sig = _modal_impact(
        rng, dur, [85.0, 142.0, 238.0, 390.0], base_decay=26.0,
        noise_band=(300.0, 2200.0), noise_decay=42.0, noise_mix=0.55,
        low_band=(40.0, 130.0), low_decay=22.0, low_mix=0.85,
    )
    # 2. Recessed stone latch click at t=68ms
    dt = np.maximum(0.0, t - 0.068)
    latch_stone = fft_shape_noise(rng, n, SR_SFX, bandpass_curve(750.0, 3400.0, -0.3))
    latch_tone = np.sin(2.0 * np.pi * 410.0 * dt) * np.exp(-dt * 38.0) * 0.22
    sig += np.where(t >= 0.068, latch_stone * np.exp(-dt * 54.0) * 0.55 + latch_tone, 0.0)
    sig = norm_peak(early_reflections(sig, SR_SFX), 0.85)
    write_wav(OUT_DIR / "switch_lock.wav", sig, SR_SFX)


def gen_checkpoint_ignite() -> None:
    """Warm stone cairn lantern ignition: gentle flint spark + soft glowing chime."""
    dur = 0.72
    n = int(dur * SR_SFX)
    t = np.arange(n) / SR_SFX
    rng = np.random.default_rng(9250)

    spark = fft_shape_noise(rng, n, SR_SFX, bandpass_curve(1600.0, 5800.0, -0.25)) * np.exp(-t * 48.0) * np.minimum(1.0, t / 0.002) * 0.35
    stone_tap = fft_shape_noise(rng, n, SR_SFX, bandpass_curve(180.0, 900.0, -0.5)) * np.exp(-t * 36.0) * 0.28
    dt = np.maximum(0.0, t - 0.035)
    env = np.where(t >= 0.035, np.minimum(1.0, dt / 0.020) * np.exp(-dt * 3.6), 0.0)
    chime = (
        np.sin(2.0 * np.pi * 440.0 * dt) * 0.55
        + np.sin(2.0 * np.pi * 659.25 * dt) * 0.42
        + np.sin(2.0 * np.pi * 880.0 * dt) * np.exp(-dt * 6.0) * 0.16
    ) * env * 0.55
    sig = norm_peak(early_reflections(spark + stone_tap + chime, SR_SFX, (14.0, 28.0, 44.0), (0.14, 0.08, 0.04)), 0.78)
    write_wav(OUT_DIR / "checkpoint_ignite.wav", sig, SR_SFX)


def gen_bird_chirps() -> None:
    dur = 0.44
    n = int(dur * SR_SFX)
    t = np.arange(n) / SR_SFX
    for idx in range(1, 3):
        rng = np.random.default_rng(9300 + idx * 47)
        sig = np.zeros(n, dtype=np.float64)
        syllables = [(0.02, 0.095, 2250.0, 2850.0), (0.14, 0.085, 2650.0, 3150.0), (0.26, 0.11, 2400.0, 2950.0)]
        if idx == 2:
            syllables = [(0.02, 0.08, 2550.0, 2150.0), (0.13, 0.13, 2350.0, 3100.0)]
        for s_t, s_dur, f_a, f_b in syllables:
            dt = np.maximum(0.0, t - s_t)
            u = np.clip(dt / s_dur, 0.0, 1.0)
            mask = (t >= s_t) & (dt < s_dur)
            vib = np.sin(2.0 * np.pi * 26.0 * dt) * 140.0
            f_inst = f_a + (f_b - f_a) * (u ** 0.85) + vib
            ph = np.cumsum(2.0 * np.pi * f_inst / SR_SFX)
            env = (np.sin(np.pi * u) ** 1.1) * np.exp(-dt * 4.5)
            # Syringeal bird tone: fundamental + quiet 2nd harmonic + gentle breath air
            air = fft_shape_noise(rng, n, SR_SFX, bandpass_curve(1800.0, 5000.0, -0.2)) * 0.04
            sig += np.where(mask, (np.sin(ph) * 0.85 + np.sin(2.0 * ph) * 0.12 + air) * env, 0.0)
        # Tiny wing-flutter puff at end
        w_t = np.maximum(0.0, t - 0.30)
        wing = fft_shape_noise(rng, n, SR_SFX, bandpass_curve(220.0, 1100.0, -0.4))
        sig += np.where(t > 0.30, wing * np.exp(-w_t * 18.0) * (0.5 + 0.5 * np.sin(2.0 * np.pi * 22.0 * w_t)) * 0.16, 0.0)
        sig = norm_peak(early_reflections(sig, SR_SFX, (14.0, 29.0, 46.0), (0.14, 0.08, 0.04)), 0.72)
        write_wav(OUT_DIR / f"bird_chirp_{idx}.wav", sig, SR_SFX)


def gen_win_chime() -> None:
    dur = 1.9
    n = int(dur * SR_SFX)
    t = np.arange(n) / SR_SFX
    rng = np.random.default_rng(9600)
    notes = [(0.00, 261.63), (0.13, 329.63), (0.26, 392.00), (0.39, 493.88), (0.52, 587.33)]
    sig = np.zeros(n, dtype=np.float64)
    for start_t, f in notes:
        dt = np.maximum(0.0, t - start_t)
        mask = t >= start_t
        # Felt mallet attack thud + warm wooden marimba/harp fundamental & mellow 2nd/3rd partial
        mallet = fft_shape_noise(rng, n, SR_SFX, bandpass_curve(180.0, 950.0, -0.5)) * np.exp(-dt * 95.0) * 0.08
        env = np.minimum(1.0, dt / 0.014) * np.exp(-dt * 2.4)
        tone = (
            np.sin(2.0 * np.pi * f * dt) * 0.78
            + np.sin(2.0 * np.pi * f * 2.0 * dt) * np.exp(-dt * 5.0) * 0.16
            + np.sin(2.0 * np.pi * f * 3.0 * dt) * np.exp(-dt * 9.0) * 0.05
        )
        sig += np.where(mask, (tone * env * 0.34) + mallet, 0.0)
    sig = norm_peak(early_reflections(sig, SR_SFX, (18.0, 35.0, 58.0, 84.0), (0.16, 0.11, 0.07, 0.04)), 0.78)
    write_wav(OUT_DIR / "win_chime.wav", sig, SR_SFX)


def gen_flashback_stingers() -> None:
    """Warm organic kalimba/harp memory shimmer stingers for flashback entrance & exit."""
    # 1. flashback_in.wav: ascending D4-F#4-A4-D5 dreamy shimmer (~0.56s)
    dur_in = 0.56
    n_in = int(dur_in * SR_SFX)
    t_in = np.arange(n_in) / SR_SFX
    rng_in = np.random.default_rng(9710)
    notes_in = [(0.02, 293.66), (0.09, 369.99), (0.16, 440.00), (0.24, 587.33)]
    sig_in = fft_shape_noise(rng_in, n_in, SR_SFX, bandpass_curve(320.0, 1800.0, -0.35))
    air_env_in = np.sin(np.pi * np.clip(t_in / 0.36, 0.0, 1.0)) * np.exp(-t_in * 4.5) * 0.10
    sig_in = sig_in * air_env_in
    for start_t, f in notes_in:
        dt = np.maximum(0.0, t_in - start_t)
        mask = t_in >= start_t
        env = np.minimum(1.0, dt / 0.012) * np.exp(-dt * 4.8)
        harp = (
            np.sin(2.0 * np.pi * f * dt) * 0.80
            + np.sin(2.0 * np.pi * f * 2.0 * dt) * np.exp(-dt * 9.0) * 0.18
            + np.sin(2.0 * np.pi * f * 3.0 * dt) * np.exp(-dt * 15.0) * 0.04
        )
        sig_in += np.where(mask, harp * env * 0.24, 0.0)
    sig_in = norm_peak(early_reflections(sig_in, SR_SFX, (16.0, 32.0, 54.0), (0.16, 0.10, 0.05)), 0.72)
    write_wav(OUT_DIR / "flashback_in.wav", sig_in, SR_SFX)

    # 2. flashback_out.wav: gentle descending A4-F#4-D4 shimmer (~0.42s)
    dur_out = 0.42
    n_out = int(dur_out * SR_SFX)
    t_out = np.arange(n_out) / SR_SFX
    rng_out = np.random.default_rng(9720)
    notes_out = [(0.01, 440.00), (0.08, 369.99), (0.16, 293.66)]
    sig_out = fft_shape_noise(rng_out, n_out, SR_SFX, bandpass_curve(260.0, 1400.0, -0.4))
    air_env_out = np.exp(-t_out * 6.5) * 0.08
    sig_out = sig_out * air_env_out
    for start_t, f in notes_out:
        dt = np.maximum(0.0, t_out - start_t)
        mask = t_out >= start_t
        env = np.minimum(1.0, dt / 0.010) * np.exp(-dt * 6.2)
        harp = (
            np.sin(2.0 * np.pi * f * dt) * 0.82
            + np.sin(2.0 * np.pi * f * 2.0 * dt) * np.exp(-dt * 11.0) * 0.14
        )
        sig_out += np.where(mask, harp * env * 0.22, 0.0)
    sig_out = norm_peak(early_reflections(sig_out, SR_SFX, (14.0, 28.0), (0.14, 0.08)), 0.68)
    write_wav(OUT_DIR / "flashback_out.wav", sig_out, SR_SFX)


def gen_physics_loops() -> None:
    fade_n = int(0.32 * SR_SFX)

    # 1. scrape_wood_loop.wav: broadband wood-on-grass/soil sliding friction, zero sine hum
    rng = np.random.default_rng(1101)
    n_raw = int(2.92 * SR_SFX)
    grain_mid = fft_shape_noise(rng, n_raw, SR_SFX, bandpass_curve(180.0, 2100.0, -0.45))
    grain_fine = fft_shape_noise(rng, n_raw, SR_SFX, bandpass_curve(900.0, 3600.0, -0.3))
    mod_raw = fft_shape_noise(rng, n_raw, SR_SFX, bandpass_curve(3.0, 24.0, -0.3))
    mod = 0.72 + 0.28 * np.tanh(mod_raw * 0.9)
    wood_scrape = make_loop_crossfade(grain_mid * mod * 0.65 + grain_fine * mod * 0.28, fade_n)
    write_wav(OUT_DIR / "scrape_wood_loop.wav", norm_peak(wood_scrape, 0.72), SR_SFX, loop=True)

    # 2. scrape_iron_loop.wav: heavy coarse iron/stone dragging friction
    rng = np.random.default_rng(1102)
    iron_low = fft_shape_noise(rng, n_raw, SR_SFX, bandpass_curve(75.0, 520.0, -0.55))
    iron_grit = fft_shape_noise(rng, n_raw, SR_SFX, bandpass_curve(450.0, 1950.0, -0.35))
    mod_i = 0.70 + 0.30 * np.tanh(fft_shape_noise(rng, n_raw, SR_SFX, bandpass_curve(4.0, 28.0, -0.25)))
    iron_scrape = make_loop_crossfade((iron_low * 0.62 + iron_grit * 0.42) * mod_i, fade_n)
    write_wav(OUT_DIR / "scrape_iron_loop.wav", norm_peak(iron_scrape, 0.74), SR_SFX, loop=True)

    # 3. roll_loop.wav: heavy boulder rolling rumble with irregular stone bumps
    rng = np.random.default_rng(1103)
    n_roll = int(3.12 * SR_SFX)
    rumble = fft_shape_noise(rng, n_roll, SR_SFX, bandpass_curve(48.0, 290.0, -0.7))
    gravel = fft_shape_noise(rng, n_roll, SR_SFX, bandpass_curve(380.0, 1750.0, -0.45))
    bump_mod = fft_shape_noise(rng, n_roll, SR_SFX, bandpass_curve(5.0, 19.0, -0.2))
    bump_env = 0.65 + 0.35 * np.tanh(bump_mod * 1.1)
    roll_sig = make_loop_crossfade((rumble * 0.78 + gravel * 0.32) * bump_env, fade_n)
    write_wav(OUT_DIR / "roll_loop.wav", norm_peak(roll_sig, 0.78), SR_SFX, loop=True)

    # 4. creak_loop.wav: authentic stick-slip oak wood creak (micro-impulse train through wood formants)
    rng = np.random.default_rng(1104)
    n_creak = int(3.12 * SR_SFX)
    t_c = np.arange(n_creak) / SR_SFX
    # Stick-slip rate slowly wanders between 28 Hz and 78 Hz
    rate_curve = 46.0 + 18.0 * np.sin(2.0 * np.pi * t_c * 0.8) + 9.0 * fft_shape_noise(rng, n_creak, SR_SFX, bandpass_curve(1.5, 8.0, -0.4))
    rate_curve = np.clip(rate_curve, 24.0, 88.0)
    phase = np.cumsum(rate_curve / SR_SFX)
    wraps = np.floor(phase)
    clicks = np.zeros(n_creak, dtype=np.float64)
    idx_clicks = np.where(np.diff(wraps, prepend=wraps[0]) > 0)[0]
    clicks[idx_clicks] = rng.uniform(0.55, 1.0, size=len(idx_clicks))

    # Build finite oak-wood resonant impulse response (~45ms) and convolve
    ir_len = int(0.045 * SR_SFX)
    ir_t = np.arange(ir_len) / SR_SFX
    ir = (
        np.sin(2.0 * np.pi * 178.0 * ir_t) * np.exp(-ir_t * 68.0) * 0.55
        + np.sin(2.0 * np.pi * 386.0 * ir_t) * np.exp(-ir_t * 95.0) * 0.45
        + np.sin(2.0 * np.pi * 762.0 * ir_t) * np.exp(-ir_t * 140.0) * 0.28
        + np.sin(2.0 * np.pi * 1380.0 * ir_t) * np.exp(-ir_t * 210.0) * 0.14
        + fft_shape_noise(rng, ir_len, SR_SFX, bandpass_curve(300.0, 2200.0, -0.3)) * np.exp(-ir_t * 180.0) * 0.22
    )
    groan = np.convolve(clicks, ir, mode="full")[:n_creak]
    swell = 0.55 + 0.45 * (0.5 + 0.5 * np.tanh(fft_shape_noise(rng, n_creak, SR_SFX, bandpass_curve(0.8, 5.0, -0.2)) * 1.2))
    creak_sig = make_loop_crossfade(groan * swell, fade_n)
    write_wav(OUT_DIR / "creak_loop.wav", norm_peak(creak_sig, 0.72), SR_SFX, loop=True)

    # 5. gate_grind_loop.wav: heavy stone slab sliding
    rng = np.random.default_rng(1105)
    g_low = fft_shape_noise(rng, n_raw, SR_SFX, bandpass_curve(45.0, 240.0, -0.6))
    g_stone = fft_shape_noise(rng, n_raw, SR_SFX, bandpass_curve(350.0, 1850.0, -0.4))
    g_mod = 0.75 + 0.25 * np.tanh(fft_shape_noise(rng, n_raw, SR_SFX, bandpass_curve(3.0, 16.0, -0.3)))
    gate_sig = make_loop_crossfade((g_low * 0.72 + g_stone * 0.36) * g_mod, fade_n)
    write_wav(OUT_DIR / "gate_grind_loop.wav", norm_peak(gate_sig, 0.74), SR_SFX, loop=True)


def gen_ambient_meadow() -> None:
    dur_raw = 12.8
    fade_n = int(0.8 * SR_AMB)
    n = int(dur_raw * SR_AMB)
    t = np.arange(n) / SR_AMB
    rng = np.random.default_rng(1200)

    # Decorrelated stereo grass/leaf breeze
    wind_l = fft_shape_noise(rng, n, SR_AMB, bandpass_curve(160.0, 1350.0, -0.75))
    wind_r = fft_shape_noise(rng, n, SR_AMB, bandpass_curve(160.0, 1350.0, -0.75))
    leaf_l = fft_shape_noise(rng, n, SR_AMB, bandpass_curve(900.0, 3400.0, -0.5)) * 0.24
    leaf_r = fft_shape_noise(rng, n, SR_AMB, bandpass_curve(900.0, 3400.0, -0.5)) * 0.24

    gust = 0.52 + 0.48 * (0.5 + 0.5 * np.sin(2.0 * np.pi * t / 6.0) * 0.65 + 0.35 * np.cos(2.0 * np.pi * t / 4.0))
    l_ch = (wind_l + leaf_l) * gust * 0.45
    r_ch = (wind_r + leaf_r) * gust * 0.45

    # Soft distant meadow birds (sparse, gentle, panned slightly)
    for b_t, pan_l, pan_r, f0 in [(2.1, 0.65, 0.35, 2350.0), (2.38, 0.65, 0.35, 2720.0), (6.9, 0.32, 0.68, 2500.0), (10.2, 0.58, 0.42, 2220.0)]:
        dt = np.maximum(0.0, t - b_t)
        b_dur = 0.14
        mask = (t >= b_t) & (dt < b_dur)
        f_b = f0 + 480.0 * (dt / b_dur) + np.sin(2.0 * np.pi * 24.0 * dt) * 110.0
        ph = np.cumsum(2.0 * np.pi * f_b / SR_AMB)
        env = np.sin(np.pi * np.clip(dt / b_dur, 0.0, 1.0)) * 0.045
        bird = np.where(mask, np.sin(ph) * env, 0.0)
        l_ch += bird * pan_l
        r_ch += bird * pan_r

    stereo = make_loop_crossfade(np.column_stack([l_ch, r_ch]), fade_n)
    write_wav(OUT_DIR / "ambient_meadow.wav", norm_peak(stereo, 0.52), SR_AMB, loop=True)


def gen_ambient_music() -> None:
    dur_raw = 21.0
    fade_n = int(1.0 * SR_AMB)
    n = int(dur_raw * SR_AMB)
    t = np.arange(n) / SR_AMB
    rng = np.random.default_rng(1300)

    l_ch = np.zeros(n, dtype=np.float64)
    r_ch = np.zeros(n, dtype=np.float64)

    # 4 bars x 5s = 20s gentle Planet-of-Lana-style progression: Fmaj7 -> Cmaj7 -> Am9 -> G6
    chords = [
        (0.0, [174.61, 220.00, 261.63, 329.63]),
        (5.0, [130.81, 196.00, 246.94, 329.63]),
        (10.0, [110.00, 196.00, 246.94, 329.63]),
        (15.0, [98.00, 196.00, 246.94, 329.63]),
    ]

    # Warm bowed-string pad (slightly detuned dual oscillators + lowpass warmth)
    for idx_bar, (bar_t, freqs) in enumerate(chords):
        dt = np.maximum(0.0, t - bar_t)
        bar_dur = 6.2
        mask = (t >= bar_t) & (dt < bar_dur)
        env = np.minimum(1.0, dt / 1.1) * np.exp(-dt * 0.34)
        for k, f in enumerate(freqs):
            pad_l = (
                np.sin(2.0 * np.pi * f * 0.9985 * dt) * 0.55
                + np.sin(2.0 * np.pi * f * 1.0015 * dt + 0.4) * 0.45
                + np.sin(2.0 * np.pi * f * 0.5 * dt) * 0.25
            )
            pad_r = (
                np.sin(2.0 * np.pi * f * 1.0018 * dt + 0.7) * 0.55
                + np.sin(2.0 * np.pi * f * 0.9982 * dt + 1.1) * 0.45
                + np.sin(2.0 * np.pi * f * 0.5 * dt + 0.5) * 0.25
            )
            pan = 0.42 + 0.16 * (k / max(1, len(freqs) - 1))
            l_ch += np.where(mask, pad_l * env * 0.048 * (1.0 - pan * 0.3), 0.0)
            r_ch += np.where(mask, pad_r * env * 0.048 * (0.7 + pan * 0.3), 0.0)

    # Sparse intimate felt piano melody
    melody = [
        (0.6, 523.25), (2.2, 440.00), (3.7, 392.00),
        (5.7, 523.25), (7.5, 659.25), (8.9, 587.33),
        (10.7, 493.88), (12.4, 440.00), (13.8, 392.00),
        (15.7, 440.00), (17.4, 392.00), (18.9, 329.63),
    ]
    felt_noise_all = fft_shape_noise(rng, n, SR_AMB, bandpass_curve(90.0, 620.0, -0.7))
    for note_idx, (n_t, f) in enumerate(melody):
        dt = np.maximum(0.0, t - n_t)
        mask = (t >= n_t) & (dt < 3.4)
        # Soft felt hammer thump + warm piano decay
        env_p = np.minimum(1.0, dt / 0.025) * np.exp(-dt * 1.18)
        piano = (
            np.sin(2.0 * np.pi * f * dt) * 0.72
            + np.sin(2.0 * np.pi * f * 1.001 * dt + 0.3) * 0.25
            + np.sin(2.0 * np.pi * f * 2.0 * dt) * np.exp(-dt * 2.8) * 0.14
            + np.sin(2.0 * np.pi * f * 3.0 * dt) * np.exp(-dt * 5.2) * 0.04
        )
        hammer = felt_noise_all * np.exp(-dt * 55.0) * 0.035
        note_sig = np.where(mask, piano * env_p * 0.13 + hammer, 0.0)
        pan_l = 0.56 if note_idx % 2 == 0 else 0.44
        pan_r = 1.0 - pan_l
        l_ch += note_sig * pan_l
        r_ch += note_sig * pan_r

    # Subtle stereo room delay
    d1 = int(0.072 * SR_AMB)
    d2 = int(0.118 * SR_AMB)
    l_room = l_ch.copy()
    r_room = r_ch.copy()
    l_room[d1:] += r_ch[:-d1] * 0.18
    r_room[d2:] += l_ch[:-d2] * 0.16

    stereo = make_loop_crossfade(np.column_stack([l_room, r_room]), fade_n)
    write_wav(OUT_DIR / "ambient_music.wav", norm_peak(stereo, 0.55), SR_AMB, loop=True)


def gen_series_coil() -> None:
    """Two 450 ms pulses per loop, matching the cable highlights."""
    sr = SR_AMB
    t = np.arange(round(0.9 * sr)) / sr
    phase = 2 * np.pi * 120 * t
    hum = np.tanh(1.8 * np.sin(phase)) + 0.3 * np.sin(phase * 2)
    pulse = (0.5 + 0.5 * np.cos(2 * np.pi * (t - 0.075) / 0.45)) ** 6
    noise = np.random.default_rng(729).normal(size=len(t))
    air = np.mean([np.roll(noise, k) for k in range(12)], axis=0)
    buzz = np.sin(phase * 5 + 2.5 * np.sin(phase))
    signal = 0.20 * hum + pulse * (0.11 * buzz + 0.20 * air + 0.12 * hum)
    write_wav(OUT_DIR / "series_coil.wav", signal, sr, loop=True)


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    gen_steps()
    gen_wood_steps()
    gen_jumps()
    gen_climb_sounds()
    gen_crouch_sounds()
    gen_lands()
    gen_wood_hits()
    gen_trunk_thuds()
    gen_stone_hits()
    gen_iron_hits()
    gen_dull_thuds()
    gen_shatter()
    gen_splashes()
    gen_switch_lock()
    gen_series_coil()
    gen_checkpoint_ignite()
    gen_bird_chirps()
    gen_win_chime()
    gen_flashback_stingers()
    gen_physics_loops()
    gen_ambient_meadow()
    gen_ambient_music()
    files = sorted(p.name for p in OUT_DIR.glob("*.wav"))
    print(f"GENERATED {len(files)} WAV files in {OUT_DIR}")


if __name__ == "__main__":
    main()
