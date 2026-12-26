#!/usr/bin/env python3
"""Rig original approved CC0 sedan GLBs with 4 spinning, steering wheels.

No geometry substitutes: retain every original triangle, position, UV,
normal, embedded PBR texture and material. Separate connected triangle islands
in each wheel cylinder into four independent meshes with named pivot nodes.
Pure Python, no pip requirements. Idempotent (original files remain intact).
"""
from __future__ import annotations
import json
import pathlib
import struct

ROOT = pathlib.Path(__file__).resolve().parents[1]
ASSETS = ROOT / "assets"


def read_chunks(data: bytes):
    if data[:4] != b"glTF" or struct.unpack_from("<I", data, 4)[0] != 2:
        raise ValueError("Expected glTF 2.0 GLB")
    if struct.unpack_from("<I", data, 8)[0] != len(data):
        raise ValueError("GLB length mismatch")
    p = 12
    chunks = []
    while p < len(data):
        length, kind = struct.unpack_from("<I4s", data, p)
        chunks.append((kind, data[p+8:p+8+length]))
        p += 8+length
    if p != len(data) or chunks[0][0] != b"JSON" or chunks[1][0] != b"BIN\x00":
        raise ValueError("Unsupported source GLB chunk layout")
    return json.loads(chunks[0][1]), bytearray(chunks[1][1])


def accessor_values(doc: dict, blob: bytes, index: int):
    acc = doc["accessors"][index]
    view = doc["bufferViews"][acc["bufferView"]]
    types = {5125: "I", 5123: "H", 5126: "f"}
    components = {"SCALAR": 1, "VEC3": 3, "VEC2": 2}
    fmt = struct.Struct("<" + types[acc["componentType"]] * components[acc["type"]])
    offset = view.get("byteOffset", 0) + acc.get("byteOffset", 0)
    stride = view.get("byteStride", fmt.size)
    return [fmt.unpack_from(blob, offset+i*stride) for i in range(acc["count"])]


def convert_file(source: pathlib.Path):
    doc, blob = read_chunks(source.read_bytes())
    assert len(doc["meshes"]) == 1 and len(doc["meshes"][0]["primitives"]) == 1
    primitive = doc["meshes"][0]["primitives"][0]
    pos = accessor_values(doc, blob, primitive["attributes"]["POSITION"])
    indices = [x[0] for x in accessor_values(doc, blob, primitive["indices"])]
    assert len(indices) % 3 == 0
    from wheel_geometry import partition
    groups, centers = partition(source.stem, pos, indices)
    selected = {name: (center, None) for name, center in centers.items()}
    assert len(groups["Body"])//3 >= 6000

    new_meshes = []
    for name, tris in groups.items():
        while len(blob) % 4:
            blob.append(0)
        offset = len(blob)
        for idx in tris:
            blob.extend(struct.pack("<I", idx))
        view_idx = len(doc["bufferViews"])
        doc["bufferViews"].append({
            "buffer": 0, "byteOffset": offset,
            "byteLength": 4*len(tris), "target": 34963
        })
        accessor_idx = len(doc["accessors"])
        doc["accessors"].append({
            "bufferView": view_idx, "componentType": 5125,
            "count": len(tris), "type": "SCALAR"
        })
        prim = dict(primitive)
        prim["indices"] = accessor_idx
        new_meshes.append({"name": name+"_OriginalPBR", "primitives": [prim]})

    doc["meshes"] = new_meshes
    doc["nodes"][0]["name"] = "CarBody"
    doc["nodes"][0]["mesh"] = 0
    scene = doc["scenes"][doc.get("scene", 0)]
    for number, (name, (center, _)) in enumerate(selected.items(), start=1):
        pivot = len(doc["nodes"])
        # Pivot yaw steers the front wheels; child 'Roll' spins about local X.
        doc["nodes"].append({
            "name": name,
            "translation": list(center),
            "children": [pivot+1]
        })
        doc["nodes"].append({
            "name": name+"_Roll",
            "children": [pivot+2]
        })
        doc["nodes"].append({
            "name": name+"_Geometry",
            "translation": [-x for x in center],
            "mesh": number
        })
        scene["nodes"].append(pivot)
    doc["buffers"][0]["byteLength"] = len(blob)
    doc["asset"]["generator"] = "Coastline City wheel-rig conversion (same original PBR mesh)"
    doc.setdefault("extras", {})["wheel_rig_credits"] = "Original CC0 sedan from mint.gg"
    doc["extras"]["animated_wheel_pivots"] = list(selected)
    js = json.dumps(doc, separators=(",", ":")).encode("utf8")
    while len(js) % 4:
        js += b" "
    while len(blob) % 4:
        blob.append(0)
    total = 12+8+len(js)+8+len(blob)
    output = struct.pack("<4sII", b"glTF", 2, total)
    output += struct.pack("<I4s", len(js), b"JSON") + js
    output += struct.pack("<I4s", len(blob), b"BIN\x00") + bytes(blob)
    dest = source.with_name(source.stem+"_wheels.glb")
    dest.write_bytes(output)
    loaded, _ = read_chunks(dest.read_bytes())
    if len(loaded["meshes"]) != 5 or len(loaded["nodes"]) != 13:
        raise AssertionError("Animated GLB node structure mismatch")
    print("Saved", dest.name, dest.stat().st_size, "bytes")


if __name__ == "__main__":
    for name in ("green_sedan.glb", "black_sedan.glb"):
        file = ASSETS / name
        if not file.is_file():
            raise FileNotFoundError(file)
        convert_file(file)
