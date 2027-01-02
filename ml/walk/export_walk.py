"""The two models of Walk, ready for the app. Nothing is trained here.

  walk_depth.onnx   how far away each point is: Depth Anything V2 Small, metric, the "indoor" version (Apache 2.0)
  walk_things.onnx  what stands there: YOLO26n with its 80 ready-made things (AGPL-3.0)

Usage: python ml/walk/export_walk.py [folder for the downloads]
The "outdoor" version of the depth model learned from car cameras. For a walking person it says 2.3 times too far
(results/walk_summary.md), so we never use it.
"""

import logging
import sys
import warnings
from pathlib import Path

import onnx
import torch
from huggingface_hub import hf_hub_download
from onnx import TensorProto, helper
from onnxruntime.quantization import QuantType, quantize_dynamic
from onnxruntime.quantization.shape_inference import quant_pre_process
from transformers import DepthAnythingForDepthEstimation

OUT = Path(__file__).resolve().parents[2] / "app" / "assets" / "models"
DEPTH = "depth-anything/Depth-Anything-V2-Metric-Indoor-Small-hf"
THINGS = ("onnx-community/yolo26n-ONNX", "onnx/model.onnx")
HIGH, WIDE = 448, 252  # a phone held upright


class Distances(torch.nn.Module):
    def __init__(self, folder):
        super().__init__()
        self.model = DepthAnythingForDepthEstimation.from_pretrained(folder, attn_implementation="eager").eval()

    def forward(self, picture):
        return self.model(picture).predicted_depth


def export_depth(work, high=HIGH, wide=WIDE, source=DEPTH):
    whole, tidy, small = (work / f"depth_{high}x{wide}{end}.onnx" for end in ("", "_tidy", "_8bit"))
    with torch.no_grad():
        torch.onnx.export(Distances(source), (torch.randn(1, 3, high, wide),), str(whole), input_names=["picture"],
                          output_names=["metres"], opset_version=17, dynamo=False)
    quant_pre_process(str(whole), str(tidy), skip_symbolic_shape=True)
    # 8 bits for the large tables of numbers: a third of the size, a quarter faster, and as accurate in our test
    quantize_dynamic(str(tidy), str(small), op_types_to_quantize=["MatMul"], weight_type=QuantType.QInt8, per_channel=True)
    return small


def export_things(work):
    """The app reads only one answer of a model, so the boxes and the scores are put side by side: 300 rows of 4 + 80 numbers."""
    model = onnx.load(hf_hub_download(*THINGS))
    graph = model.graph
    names = {output.name for output in graph.output}
    assert names == {"logits", "pred_boxes"}, names
    del graph.output[:]
    graph.node.extend([helper.make_node("Sigmoid", ["logits"], ["scores"]), helper.make_node("Concat", ["pred_boxes", "scores"], ["found"], axis=2)])
    graph.output.append(helper.make_tensor_value_info("found", TensorProto.FLOAT, [None, 300, 84]))
    onnx.checker.check_model(model)
    onnx.save(model, work / "things.onnx")
    return work / "things.onnx"


if __name__ == "__main__":
    warnings.filterwarnings("ignore")
    logging.disable(logging.WARNING)
    work = Path(sys.argv[1] if len(sys.argv) > 1 else "models/walk")
    work.mkdir(parents=True, exist_ok=True)
    for made, name in ((export_depth(work), "walk_depth"), (export_things(work), "walk_things")):
        (OUT / f"{name}.onnx").write_bytes(made.read_bytes())
        print(name, f"{made.stat().st_size / 1e6:.1f} MB")
