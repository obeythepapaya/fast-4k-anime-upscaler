# Rebuilds Real-ESRGAN realesr-animevideov3-x2 (the ncnn model esrgan_fast.sh uses) as an ONNX model, so VideoJaNai can
# run it on TensorRT (much faster than realesrgan-ncnn-vulkan + PNG frames). Same weights, same layers:
#   conv3x3(3->64)+PReLU, 16 x [conv3x3(64->64)+PReLU], conv3x3(64->48), PixelShuffle(4),
#   + nearest x4 of the input, then bicubic 0.5 (= the x2 model).
# ncnn .bin layout (checked: byte count matches exactly): per Convolution a 4-byte tag (fp16 = 0x01306B47), fp16
# weights [out][in][3][3], fp32 bias; per PReLU fp32 slopes. Input/output fp16 NCHW RGB 0..1, like the AnimeJaNai models.
# Usage: python ncnn_to_onnx_animevideov3.py <x2.param> <x2.bin> <out.onnx>
import sys, struct
import numpy as np
import onnx
from onnx import helper, TensorProto, numpy_helper

param, binf, out = sys.argv[1:4]
layers = []
for line in open(param).read().split("\n")[2:]:
    p = line.split()
    if not p: continue
    kind = p[0]; opts = dict(o.split("=") for o in p[4 + int(p[2]) + int(p[3]):])
    layers.append((kind, opts))

raw = open(binf, "rb").read(); pos = 0
def take(n, dt):
    global pos
    a = np.frombuffer(raw, dtype=dt, count=n, offset=pos); pos += n * np.dtype(dt).itemsize; return a

inits, nodes = [], []
x = "input"; conv_i = prelu_i = 0; in_ch = 3
for kind, o in layers:
    if kind == "Convolution":
        oc = int(o["0"]); k = int(o["1"]); n = int(o["6"])
        tag = struct.unpack_from("<I", raw, pos)[0]; pos += 4
        assert tag == 0x01306B47, f"unexpected weight tag {tag:#x}"
        w = take(n, np.float16).reshape(oc, n // (oc * k * k), k, k)
        b = take(oc, np.float32).astype(np.float16)
        wn, bn, y = f"conv{conv_i}.w", f"conv{conv_i}.b", f"conv{conv_i}"
        inits += [numpy_helper.from_array(w.copy(), wn), numpy_helper.from_array(b.copy(), bn)]
        nodes.append(helper.make_node("Conv", [x, wn, bn], [y], kernel_shape=[k, k], pads=[k // 2] * 4))
        x = y; conv_i += 1
    elif kind == "PReLU":
        c = int(o["0"]); s = take(c, np.float32).astype(np.float16).reshape(c, 1, 1)
        sn, y = f"prelu{prelu_i}.s", f"prelu{prelu_i}"
        inits.append(numpy_helper.from_array(s.copy(), sn))
        nodes.append(helper.make_node("PRelu", [x, sn], [y])); x = y; prelu_i += 1
assert pos == len(raw), f"read {pos} of {len(raw)} bytes"
assert conv_i == 18 and prelu_i == 17

# tail: PixelShuffle(4) + nearest x4 of the input, add, bicubic 0.5
inits.append(numpy_helper.from_array(np.array([1, 1, 4, 4], np.float32), "s4"))
inits.append(numpy_helper.from_array(np.array([1, 1, 0.5, 0.5], np.float32), "s05"))
nodes += [
    helper.make_node("DepthToSpace", [x], ["ps"], blocksize=4, mode="CRD"),
    helper.make_node("Resize", ["input", "", "s4"], ["base"], mode="nearest", coordinate_transformation_mode="asymmetric", nearest_mode="floor"),
    helper.make_node("Add", ["ps", "base"], ["x4"]),
    helper.make_node("Resize", ["x4", "", "s05"], ["output"], mode="cubic", cubic_coeff_a=-0.75, coordinate_transformation_mode="half_pixel"),
]
io = lambda n: helper.make_tensor_value_info(n, TensorProto.FLOAT16, [1, 3, "height", "width"])
g = helper.make_graph(nodes, "realesr-animevideov3-x2", [io("input")], [io("output")], inits)
m = helper.make_model(g, opset_imports=[helper.make_opsetid("", 17)], producer_name="papaya ncnn_to_onnx")
m.ir_version = 8
onnx.checker.check_model(m)
onnx.save(m, out)
print("wrote", out, "-", conv_i, "convs,", prelu_i, "prelus")
