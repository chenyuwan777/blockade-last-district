"""Build the two smaller Lu head meshes from our fitted scan, in Blender background mode.

Blender --background --factory-startup -noaudio --python scripts/sentinel/field_lod.py
All four facial poses travel through the same edge collapses as the base.
"""
from pathlib import Path
import bpy
import numpy as np

folder = Path(__file__).resolve().parents[2] / "native" / "sentinel"
with (folder / "head.bin").open("rb") as f:
    n, count, shapes, skinned = np.fromfile(f, "<i4", 4)
    assert shapes == 4 and not skinned

    def values(width=3):
        return np.fromfile(f, "<f4", n * width).reshape(-1, width)

    rest, normals, uv, colors = values(), values(), values(2), values(4)
    faces = np.fromfile(f, "<i4", count).reshape(-1, 3)[:, ::-1]
    poses = [(values() - rest, values()) for _ in range(shapes)]

mesh = bpy.data.meshes.new("LuScan")
mesh.from_pydata(rest.tolist(), [], faces.tolist())
mesh.update()
obj = bpy.data.objects.new("Lu", mesh)
bpy.context.collection.objects.link(obj)
channels = [normals, np.pad(uv, ((0, 0), (0, 1))), colors] + [v for pose in poses for v in pose]
for i, arr in enumerate(channels):
    layer = mesh.attributes.new(f"source_{i}", "FLOAT_COLOR" if i == 2 else "FLOAT_VECTOR", "POINT")
    layer.data.foreach_set("color" if i == 2 else "vector", arr.ravel())

# Prioritize retaining the silhouette of the lip and the eyelid margins.
x, y, z = rest.T
sensitive = (z > .033) & (((abs(abs(x)-.032) < .019) & (abs(y-1.698) < .009)) |
                          ((abs(x) < .022) & (abs(y-1.631) < .006)))
group = obj.vertex_groups.new(name="Collapse")
group.add(np.where(~sensitive)[0].tolist(), 1., "REPLACE")
group.add(np.where(sensitive)[0].tolist(), .13, "REPLACE")
mod = obj.modifiers.new("Field", "DECIMATE")
mod.vertex_group = group.name
mod.vertex_group_factor = 4.
mod.use_collapse_triangulate = True
for label, ratio in [("mid", .24), ("far", .061)]:
    mod.ratio = ratio
    bpy.context.view_layer.update()
    evaluated = obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
    result = evaluated.to_mesh()
    size = len(result.vertices)
    xyz = np.empty((size, 3), dtype="<f4")
    result.vertices.foreach_get("co", xyz.ravel())
    out = []
    for i, src in enumerate(channels):
        field = np.empty((size, src.shape[1]), dtype="<f4")
        result.attributes[f"source_{i}"].data.foreach_get("color" if i == 2 else "vector", field.ravel())
        if i == 1:
            field = field[:, :2]
        elif i == 0 or (i >= 4 and i % 2 == 0):
            field /= np.maximum(np.linalg.norm(field, axis=1)[:, None], 1.e-8)
        elif i >= 3:
            field += xyz
        assert np.isfinite(field).all()
        out.append(field)
    indices = np.empty((len(result.loop_triangles), 3), dtype="<i4")
    result.loop_triangles.foreach_get("vertices", indices.ravel())
    assert indices.size and indices.max() < size and len(indices) < count / 3 * (ratio+.02)
    with (folder / f"head_{label}.bin").open("wb") as f:
        np.array([size, indices.size, shapes, 0], "<i4").tofile(f)
        for field in [xyz, *out[:3], indices[:, ::-1], *out[3:]]:
            field.tofile(f)
    print("LOD", label, size, len(indices), "bounds", xyz.min(0), xyz.max(0))
    evaluated.to_mesh_clear()
