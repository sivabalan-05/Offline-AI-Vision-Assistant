"""Make the app's own voice clips, for phones and computers that have no Tamil or Malayalam voice.

Usage: python app/tool/make_clips.py ml ml_IN-google-medium.onnx mlf_06469
Needs:  pip install piper-tts lameenc, and the voice file with its .json from huggingface.co/rhasspy/piper-voices

It reads every sentence from assets/speech/sentences.json and writes one small MP3 for each sentence that has none yet.
Nothing is trained here: a finished voice only reads the sentences aloud.
"""

import json
import re
import sys
from pathlib import Path

import lameenc
import numpy as np
from piper_tts import PiperVoice, SynthesisConfig

SPEECH = Path(__file__).resolve().parents[1] / "assets/speech"


def file_name(english):
    """The same rule as `clipName` in lib/speech.dart."""
    return re.sub(r"[^a-z0-9]+", "_", english.lower()).strip("_") + ".mp3"


def tidy(sound, rate):
    """Cut the silence at both ends, soften the cuts and make every clip equally loud."""
    window = rate // 100
    level = np.sqrt(np.convolve(sound**2, np.ones(window) / window, "same"))
    loud = np.flatnonzero(level > level.max() * 0.02)
    start, end = max(0, loud[0] - rate // 40), min(len(sound), loud[-1] + rate // 12)
    sound = sound[start:end].copy()
    fade = np.linspace(0, 1, rate // 100)
    sound[: len(fade)] *= fade
    sound[-len(fade) :] *= fade[::-1]
    voiced = level[start:end] > level.max() * 0.1
    sound *= 0.14 / np.sqrt(np.mean(sound[voiced] ** 2))
    return sound / max(1, np.abs(sound).max() / 0.95)


def mp3(sound, rate):
    encoder = lameenc.Encoder()
    encoder.set_bit_rate(48)
    encoder.set_in_sample_rate(rate)
    encoder.set_channels(1)
    encoder.set_quality(2)
    encoder.silence()
    return bytes(encoder.encode((sound * 32767).astype("<i2").tobytes()) + encoder.flush())


def main(lang, model, speaker=None):
    sentences = json.loads((SPEECH / "sentences.json").read_text(encoding="utf-8"))
    voice = PiperVoice.load(model)
    who = json.loads(Path(model + ".json").read_text(encoding="utf-8")).get("speaker_id_map", {}).get(speaker)
    settings = SynthesisConfig(speaker_id=who, length_scale=1.05)
    folder = SPEECH / lang
    folder.mkdir(exist_ok=True)
    seconds = size = 0
    for english, spoken in sentences.items():
        if (folder / file_name(english)).exists():
            continue  # delete a recording to make it again
        text = spoken[lang].replace("{x}", "").strip()  # a name is spoken separately
        sound = np.concatenate([part.audio_float_array for part in voice.synthesize(text, settings)])
        sound = tidy(sound, voice.config.sample_rate)
        data = mp3(sound, voice.config.sample_rate)
        (folder / file_name(english)).write_bytes(data)
        seconds += len(sound) / voice.config.sample_rate
        size += len(data)
    print(f"{lang}: {len(sentences)} sentences, new recordings: {seconds:.0f} seconds, {size // 1024} KB")


if __name__ == "__main__":
    main(*sys.argv[1:])
