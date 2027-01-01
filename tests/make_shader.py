import json
import struct
from pathlib import Path

grammar = json.loads(Path("spirv.core.grammar.json").read_text())
opcode = {instruction["opname"]: instruction["opcode"] for instruction in grammar["instructions"]}
modes = {enum["kind"]: {
    value["enumerant"]: int(value["value"], 0) if isinstance(value["value"], str) else value["value"]
    for value in enum.get("enumerants", [])
} for enum in grammar["operand_kinds"]}
words = [0x07230203, 0x00010600, 0, 17, 0]
def op(name, *args):
    words.extend([((len(args) + 1) << 16) | opcode[name], *args])

op("OpCapability", modes["Capability"]["Shader"])
op("OpMemoryModel", modes["AddressingModel"]["Logical"], modes["MemoryModel"]["GLSL450"])
op("OpEntryPoint", modes["ExecutionModel"]["GLCompute"], 1, 0x6e69616d, 0, 10)
op("OpExecutionModeId", 1, modes["ExecutionMode"]["LocalSizeId"], 5, 4, 4)
op("OpTypeVoid", 2)
op("OpTypeInt", 3, 32, 0)
op("OpConstant", 3, 4, 1)
op("OpConstant", 3, 5, 2)
op("OpConstant", 3, 6, 4)
op("OpTypeArray", 7, 3, 6)
op("OpTypePointer", 8, modes["StorageClass"]["Workgroup"], 7)
op("OpTypePointer", 9, modes["StorageClass"]["Workgroup"], 3)
op("OpConstantNull", 7, 11)
op("OpConstant", 3, 12, 0)
op("OpTypeFunction", 13, 2)
prefix = words.copy()

for label in ("zero-init", "control"):
    words = prefix.copy()
    initializer = (11,) if label == "zero-init" else ()
    op("OpVariable", 8, 10, modes["StorageClass"]["Workgroup"], *initializer)
    op("OpFunction", 2, 1, 0, 13)
    op("OpLabel", 14)
    op("OpAccessChain", 9, 15, 10, 12)
    op("OpStore", 15, 4, modes["MemoryAccess"]["Volatile"])
    op("OpReturn")
    op("OpFunctionEnd")
    Path(label + ".spv").write_bytes(struct.pack("<" + "I" * len(words), *words))

words = list(struct.unpack("<" + "I" * (Path("control.spv").stat().st_size // 4), Path("control.spv").read_bytes()))
words[1] = 0x00010500
for cursor in range(5, len(words)):
    if words[cursor] == (6 << 16) | opcode["OpExecutionModeId"]:
        words[cursor:cursor+6] = [(6 << 16) | opcode["OpExecutionMode"], 1, modes["ExecutionMode"]["LocalSize"], 2, 1, 1]
        break
Path("control-vulkan-1.2.spv").write_bytes(struct.pack("<" + "I" * len(words), *words))

words = list(struct.unpack("<" + "I" * (Path("zero-init.spv").stat().st_size // 4), Path("zero-init.spv").read_bytes()))
words[3] = 19
cursor = 5
while cursor < len(words):
    operation = words[cursor] & 0xffff
    if operation == opcode["OpTypeVoid"]:
        words[cursor:cursor] = [(4 << 16) | opcode["OpDecorate"], 18, modes["Decoration"]["BuiltIn"], modes["BuiltIn"]["WorkgroupSize"]]
        break
    cursor += words[cursor] >> 16
while cursor < len(words):
    operation = words[cursor] & 0xffff
    if operation == opcode["OpTypeArray"]:
        words[cursor:cursor] = [(4 << 16) | opcode["OpTypeVector"], 17, 3, 3, (6 << 16) | opcode["OpConstantComposite"], 17, 18, 5, 4, 4]
        break
    cursor += words[cursor] >> 16
Path("zero-init-builtin.spv").write_bytes(struct.pack("<" + "I" * len(words), *words))
