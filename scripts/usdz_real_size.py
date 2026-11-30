"""Scales USDZ models to their real size in metres, for AR Quick Look (which shows a model at its own scale).

Usage: python scripts/usdz_real_size.py sizes.json in_folder out_folder
sizes.json: {"<file>.usdz": {"largest": 0.53} | {"height": 52.0}, ...}  (needs: pip install usd-core)
"""
import json
import os
import shutil
import sys
import tempfile
import zipfile

from pxr import Gf, Usd, UsdGeom, UsdUtils


def scale_to(path_in: str, path_out: str, size: dict) -> bool:
    work = tempfile.mkdtemp()
    with zipfile.ZipFile(path_in) as package:
        names = package.namelist()
        package.extractall(work)
    layer = next((n for n in names if n.endswith((".usdc", ".usda", ".usd"))), None)
    if layer is None:
        return False
    root = os.path.join(work, layer)
    stage = Usd.Stage.Open(root)
    UsdGeom.SetStageMetersPerUnit(stage, 1.0)
    extent = UsdGeom.BBoxCache(Usd.TimeCode.Default(), ["default", "render"]).ComputeWorldBound(stage.GetPseudoRoot()).ComputeAlignedRange()
    dims = extent.GetMax() - extent.GetMin()
    current = dims[1] if "height" in size else max(dims)
    if current <= 0:
        return False
    factor = (size.get("height") or size.get("largest")) / current
    for prim in stage.GetPseudoRoot().GetChildren():
        xformable = UsdGeom.Xformable(prim)
        if not xformable:
            continue
        op = xformable.AddScaleOp(opSuffix="realSize")
        op.Set(Gf.Vec3f(factor, factor, factor))
        others = [o for o in xformable.GetOrderedXformOps() if o.GetOpName() != op.GetOpName()]
        xformable.SetXformOpOrder([op] + others)
    stage.GetRootLayer().Save()
    ok = UsdUtils.CreateNewARKitUsdzPackage(root, path_out)
    shutil.rmtree(work)
    return bool(ok)


if __name__ == "__main__":
    sizes = json.load(open(sys.argv[1]))
    source, target = sys.argv[2], sys.argv[3]
    os.makedirs(target, exist_ok=True)
    done = 0
    for name, size in sizes.items():
        path = os.path.join(source, name)
        if not os.path.exists(path):
            continue
        if scale_to(path, os.path.join(target, name), size):
            done += 1
        else:
            shutil.copy(path, os.path.join(target, name))
    print("real-size models:", done, "of", len(sizes))
