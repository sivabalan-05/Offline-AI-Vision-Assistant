"""Runs the app's models for tool/bus_check_test.dart, tool/medicine_check_test.dart and tool/text_check_test.dart, which have no phone to run them on. Only for this computer (127.0.0.1).

Usage: python app/tool/serve_models.py     then, in another window:  cd app && flutter test tool/bus_check_test.dart
"""

import json
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

import numpy as np
import onnxruntime

MODELS = Path(__file__).resolve().parents[1] / "assets" / "models"
SESSIONS = {file.stem: onnxruntime.InferenceSession(str(file), providers=["CPUExecutionProvider"]) for file in MODELS.glob("*.onnx")}


class Handler(BaseHTTPRequestHandler):
    def do_POST(self):
        """/name of the model, the shape in a header, the numbers as 32-bit floats."""
        numbers = np.frombuffer(self.rfile.read(int(self.headers["Content-Length"])), dtype="<f4")
        session = SESSIONS[self.path[1:]]
        answer = session.run(None, {session.get_inputs()[0].name: numbers.reshape(json.loads(self.headers["shape"]))})[0]
        data = answer.astype("<f4").tobytes()
        self.send_response(200)
        self.send_header("shape", json.dumps(answer.shape))
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, *_):
        pass


if __name__ == "__main__":
    ThreadingHTTPServer(("127.0.0.1", 8787), Handler).serve_forever()
