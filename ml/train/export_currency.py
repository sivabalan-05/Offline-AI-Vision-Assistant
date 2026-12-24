"""Convert the rupee-note classifier to ONNX for the phone app and check that the answers stay the same.

Usage: python ml/train/export_currency.py    ->  models/currency_mobilenet.onnx
Input: 1x3x224x224 photo (normalised like TEST_VIEW). Output: 8 probabilities, in the order of CLASSES.
"""

import onnxruntime
import torch
from torch import nn
from torchvision import models

from currency_classifier import CLASSES, ROOT, TEST_VIEW, read_split

OUT = ROOT / "models" / "currency_mobilenet.onnx"


def main():
    net = models.mobilenet_v3_small()
    net.classifier[3] = nn.Linear(1024, len(CLASSES))
    net.load_state_dict(torch.load(OUT.with_suffix(".pt"))["weights"])
    net = nn.Sequential(net, nn.Softmax(1)).eval()
    torch.onnx.export(net, (torch.zeros(1, 3, 224, 224),), OUT, input_names=["photo"], output_names=["probabilities"],
                      external_data=False)

    phone = onnxruntime.InferenceSession(OUT, providers=["CPUExecutionProvider"])
    biggest = 0.0
    photos = [TEST_VIEW(im)[None] for im, _ in read_split("val")]
    for x in photos:
        with torch.no_grad():
            before = net(x)
        after = torch.from_numpy(phone.run(None, {"photo": x.numpy()})[0])
        biggest = max(biggest, float((before - after).abs().max()))
    assert biggest < 0.001, f"answers changed by {biggest}"
    print(f"{OUT.name}: {OUT.stat().st_size / 1e6:.1f} MB, same answers on {len(photos)} photos (largest change {biggest:.6f})")


if __name__ == "__main__":
    main()
