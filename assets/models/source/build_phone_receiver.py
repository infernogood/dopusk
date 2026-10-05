"""Separate the existing Phone.glb into body and handset, preserving its texture."""
import copy
import json
import struct
from pathlib import Path

models = Path(__file__).resolve().parents[1]
raw = (models / "Phone.glb").read_bytes()
length = struct.unpack_from("<I", raw, 12)[0]
doc = json.loads(raw[20:20 + length])
data = bytearray(raw[28 + length:])


def values(index):
    accessor = doc["accessors"][index]
    view = doc["bufferViews"][accessor["bufferView"]]
    width = {"SCALAR": 1, "VEC3": 3}[accessor["type"]]
    fmt = {5123: "H", 5126: "f"}[accessor["componentType"]] * width
    offset = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
    stride = view.get("byteStride", struct.calcsize("<" + fmt))
    return [struct.unpack_from("<" + fmt, data, offset + i * stride)
            for i in range(accessor["count"])]


positions = values(0)
indices = [v[0] for v in values(3)]
parents = list(range(len(positions)))


def root(i):
    while parents[i] != i:
        parents[i] = parents[parents[i]]
        i = parents[i]
    return i


# Join UV seams before finding connected pieces.
coincident = {}
for i, vertex in enumerate(positions):
    key = tuple(round(value, 5) for value in vertex)
    if key in coincident:
        parents[root(i)] = root(coincident[key])
    else:
        coincident[key] = i
for a, b, c in zip(indices[::3], indices[1::3], indices[2::3]):
    parents[root(b)] = root(a)
    parents[root(c)] = root(a)
groups = {}
for i in range(len(positions)):
    groups.setdefault(root(i), []).append(i)
assert len(groups) == 2, "Phone model changed: inspect its pieces before separating"
handset = max(groups.values(), key=lambda group: max(positions[i][1] for i in group))
handset_ids = set(handset)
center = [(min(positions[i][axis] for i in handset) +
           max(positions[i][axis] for i in handset)) / 2 for axis in range(3)]


def add_accessor(payload, kind, count, component, target, bounds=None):
    data.extend(b"\0" * (-len(data) % 4))
    view = len(doc["bufferViews"])
    doc["bufferViews"].append({"buffer": 0, "byteOffset": len(data),
                              "byteLength": len(payload), "target": target})
    data.extend(payload)
    accessor = {"bufferView": view, "type": kind, "count": count,
                "componentType": component}
    if bounds:
        accessor.update(min=bounds[0], max=bounds[1])
    doc["accessors"].append(accessor)
    return len(doc["accessors"]) - 1


relative = [tuple(v[a] - center[a] for a in range(3)) for v in positions]
handset_position = add_accessor(
    b"".join(struct.pack("<3f", *v) for v in relative), "VEC3", len(relative),
    5126, 34962, ([min(v[a] for v in relative) for a in range(3)],
                 [max(v[a] for v in relative) for a in range(3)]))
original = doc["meshes"][0]["primitives"][0]
doc["meshes"] = []
for is_handset, name in [(False, "Body"), (True, "Handset")]:
    triangles = [indices[i:i + 3] for i in range(0, len(indices), 3)
                 if (indices[i] in handset_ids) == is_handset]
    flat = [v for triangle in triangles for v in triangle]
    primitive = copy.deepcopy(original)
    primitive["indices"] = add_accessor(struct.pack("<" + "H" * len(flat), *flat),
                                        "SCALAR", len(flat), 5123, 34963)
    if is_handset:
        primitive["attributes"]["POSITION"] = handset_position
    doc["meshes"].append({"name": name, "primitives": [primitive]})
doc["nodes"] = [{"name": "Body", "mesh": 0},
                {"name": "Handset", "mesh": 1, "translation": center}]
doc["scenes"] = [{"name": "PhoneInteractive", "nodes": [0, 1]}]
doc["buffers"][0]["byteLength"] = len(data)
encoded = json.dumps(doc, separators=(",", ":")).encode()
encoded += b" " * (-len(encoded) % 4)
data.extend(b"\0" * (-len(data) % 4))
result = (struct.pack("<III", 0x46546C67, 2, 28 + len(encoded) + len(data)) +
          struct.pack("<II", len(encoded), 0x4E4F534A) + encoded +
          struct.pack("<II", len(data), 0x004E4942) + data)
(models / "PhoneInteractive.glb").write_bytes(result)
print("PhoneInteractive.glb: original 108 triangles, separate handset, embedded original texture")
