"""Preview casting from the first electricity conversation. Dry run by default."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[2]
CAST = {
    "ali": dict.fromkeys(("ar", "en"), "ujcXHLWtGPYXnqBoMBgg"),  # Sheldon
    "salim": dict.fromkeys(("ar", "en"), "XjGYkUkzth8BPs29fmcV"),  # Teddy Twinkle
    "grandpa": {"ar": "yrPIy5b3iLnVLIBfUSw8", "en": "NOpBlnGInO9m6vDvFkFC"},
}
SAMPLES = {
    "ali_remember": {
        "ar": "استنى يا سليم… أنا فاكر جدو حكيم كان بيقول لي حاجة عن الكهرباء.",
        "en": "Wait, Salim. Grandpa Hakim told me something about electricity.",
    },
    "salim_confused": {
        "ar": "إيه ده! ما أنا وصلت الطرفين أهو!",
        "en": "What? I connected both ends!",
    },
}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--generate", action="store_true", help="Spend credits on four private auditions")
    args = parser.parse_args()
    if args.generate:
        cli = shutil.which("elevenlabs.cmd") or shutil.which("elevenlabs")
        if not cli:
            raise SystemExit("Install the ElevenLabs CLI first.")
        account = json.loads(subprocess.check_output(
            [cli, "user", "subscription", "get", "--format", "json"]))
        if account.get("tier") not in {"starter", "creator", "pro", "scale", "business"} or account.get("status") != "active":
            raise SystemExit("Active commercial subscription required.")
        if account["character_limit"] - account["character_count"] < sum(
                len(line) for lines in SAMPLES.values() for line in lines.values()):
            raise SystemExit("Insufficient included credits.")
    for cue, lines in SAMPLES.items():
        for lang, line in lines.items():
            voice = CAST[cue.split("_")[0]][lang]
            out = ROOT / "builds/studio/voice-review" / lang / f"{cue}-{voice}.mp3"
            print(lang, cue, voice, len(line), "characters")
            if not args.generate or out.exists():
                continue
            out.parent.mkdir(parents=True, exist_ok=True)
            temp = out.with_suffix(".partial.mp3")
            subprocess.run([cli, "-q", "text-to-speech", "convert", "--voice-id", voice,
                            "--model-id", "eleven_multilingual_v2", "--output-format", "mp3_44100_128",
                            "--text", line, "-o", str(temp)], check=True)
            if temp.stat().st_size < 1024:
                raise SystemExit("Empty audition file")
            temp.replace(out)


if __name__ == "__main__":
    main()
