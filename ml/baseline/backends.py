"""Model backends for running a vision-language model on one image + prompt.

Backends:
  transformers  - Hugging Face Transformers (Mac MPS, Kaggle/Colab GPU, or CPU)
  mlx           - Apple MLX via mlx-vlm (fastest on Apple Silicon Macs)
  llamacpp      - GGUF files with llama.cpp, the same engine as on the phones
  dummy         - fake model that returns canned text; used to test the pipeline
"""

from __future__ import annotations

import atexit
import base64
import io
import json
import os
import socket
import subprocess
import time
import urllib.request


class Backend:
    name = "base"

    def answer(self, image_path: str, prompt: str, max_new_tokens: int = 96) -> str:
        raise NotImplementedError


class DummyBackend(Backend):
    """Returns a predictable answer so the whole pipeline can be tested offline."""

    name = "dummy"

    def __init__(self, model_id: str = "dummy", **_):
        self.model_id = model_id

    def answer(self, image_path, prompt, max_new_tokens=96):
        time.sleep(0.01)
        low = prompt.lower()
        if "rupee" in low:
            return "500 rupees"
        if "medicine" in low:
            return "Name: not visible; Strength: 650 mg; Expiry: not visible"
        if "bus" in low:
            return "Route: 23A; Destination: not visible"
        if "read all the text" in low:
            return "no text"
        return "A road ahead with a pole on the left."


class TransformersBackend(Backend):
    name = "transformers"

    def __init__(self, model_id: str, device: str = "auto", dtype: str = "auto", **_):
        import torch
        from transformers import AutoModelForImageTextToText, AutoProcessor

        if device == "auto":
            if torch.cuda.is_available():
                device = "cuda"
            elif getattr(torch.backends, "mps", None) and torch.backends.mps.is_available():
                device = "mps"
            else:
                device = "cpu"
        if dtype == "auto":
            # bfloat16 on NVIDIA GPUs; float32 elsewhere is the safest choice.
            dtype = "bfloat16" if device == "cuda" else "float32"
        torch_dtype = getattr(torch, dtype)

        self.torch = torch
        self.device = device
        self.dtype = torch_dtype
        self.processor = AutoProcessor.from_pretrained(model_id)
        self.model = AutoModelForImageTextToText.from_pretrained(
            model_id, torch_dtype=torch_dtype
        ).to(device)
        self.model.eval()

    def answer(self, image_path, prompt, max_new_tokens=96):
        messages = [
            {
                "role": "user",
                "content": [
                    {"type": "image", "path": image_path},
                    {"type": "text", "text": prompt},
                ],
            }
        ]
        inputs = self.processor.apply_chat_template(
            messages,
            add_generation_prompt=True,
            tokenize=True,
            return_dict=True,
            return_tensors="pt",
        )
        inputs = {
            k: (v.to(self.device, dtype=self.dtype) if v.is_floating_point() else v.to(self.device))
            for k, v in inputs.items()
        }
        with self.torch.no_grad():
            out = self.model.generate(**inputs, do_sample=False, max_new_tokens=max_new_tokens)
        new_tokens = out[:, inputs["input_ids"].shape[1]:]
        return self.processor.batch_decode(new_tokens, skip_special_tokens=True)[0].strip()


class MLXBackend(Backend):
    name = "mlx"

    def __init__(self, model_id: str, **_):
        from mlx_vlm import load
        from mlx_vlm.prompt_utils import apply_chat_template
        from mlx_vlm.utils import load_config

        self.model, self.processor = load(model_id)
        self.config = load_config(model_id)
        self._apply_chat_template = apply_chat_template

    def answer(self, image_path, prompt, max_new_tokens=96):
        from mlx_vlm import generate

        formatted = self._apply_chat_template(self.processor, self.config, prompt, num_images=1)
        out = generate(
            self.model,
            self.processor,
            formatted,
            image=[image_path],
            max_tokens=max_new_tokens,
            verbose=False,
        )
        # Newer mlx-vlm versions return an object with .text; older ones return a string.
        return (getattr(out, "text", out) or "").strip()


class LlamaCppBackend(Backend):
    """Starts llama-server on this computer only and asks it one photo at a time.

    model_id is the GGUF of the language part, mmproj the GGUF of the picture part.
    The program is found through the LLAMA_SERVER variable, or as "llama-server" on the PATH.
    """

    name = "llamacpp"

    def __init__(self, model_id: str, mmproj: str | None = None, device: str = "auto", **_):
        if not mmproj:
            raise ValueError("The llamacpp backend also needs --mmproj (the picture part of the model).")
        with socket.socket() as s:  # let the system choose a free port
            s.bind(("127.0.0.1", 0))
            port = s.getsockname()[1]
        self.url = f"http://127.0.0.1:{port}"
        command = [os.environ.get("LLAMA_SERVER", "llama-server"), "-m", model_id, "--mmproj", mmproj, "--jinja",
                   "--host", "127.0.0.1", "--port", str(port), "-c", "8192", "-np", "1"]
        if device == "cpu":
            command += ["-ngl", "0", "--no-mmproj-offload"]
        self.server = subprocess.Popen(command, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        atexit.register(self.server.terminate)
        for _ in range(240):
            if self.server.poll() is not None:
                raise RuntimeError("llama-server stopped while loading the model.")
            try:
                urllib.request.urlopen(self.url + "/health", timeout=2)
                return
            except OSError:
                time.sleep(0.25)
        raise RuntimeError("llama-server did not become ready within 60 seconds.")

    def answer(self, image_path, prompt, max_new_tokens=96):
        from PIL import Image, ImageOps

        data = io.BytesIO()
        ImageOps.exif_transpose(Image.open(image_path)).convert("RGB").save(data, "PNG")
        image = "data:image/png;base64," + base64.b64encode(data.getvalue()).decode()
        body = {
            "messages": [{"role": "user", "content": [
                {"type": "image_url", "image_url": {"url": image}},
                {"type": "text", "text": prompt},
            ]}],
            "temperature": 0,
            "max_tokens": max_new_tokens,
            "cache_prompt": False,  # every photo starts fresh, so that the times are honest
        }
        request = urllib.request.Request(self.url + "/v1/chat/completions", json.dumps(body).encode(),
                                         {"Content-Type": "application/json"})
        with urllib.request.urlopen(request, timeout=300) as reply:
            return json.load(reply)["choices"][0]["message"]["content"].strip()


BACKENDS = {
    "dummy": DummyBackend,
    "transformers": TransformersBackend,
    "mlx": MLXBackend,
    "llamacpp": LlamaCppBackend,
}


def make_backend(kind: str, model_id: str, **kwargs) -> Backend:
    if kind not in BACKENDS:
        raise ValueError(f"Unknown backend '{kind}'. Choose from: {', '.join(BACKENDS)}")
    return BACKENDS[kind](model_id=model_id, **kwargs)
