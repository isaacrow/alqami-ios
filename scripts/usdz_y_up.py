"""Makes Blender's USDZ files Y-up, as RealityKit and AR Quick Look expect.

Blender writes upAxis = Z. This rotates every top-level prim by -90 degrees around X (undoing the rotation Blender's
glTF importer added), marks the stage Y-up, and repackages it as an ARKit USDZ.
Usage: python scripts/usdz_y_up.py file.usdz [more.usdz ...]   (needs: pip install usd-core)
"""
import os
import shutil
import sys
import tempfile
import zipfile

from pxr import Usd, UsdGeom, UsdUtils


def fix(path: str) -> str:
    with zipfile.ZipFile(path) as package:
        names = package.namelist()
        work = tempfile.mkdtemp()
        package.extractall(work)
    layer = next((n for n in names if n.endswith((".usdc", ".usda", ".usd"))), None)
    if layer is None:
        return "no layer"
    root = os.path.join(work, layer)
    stage = Usd.Stage.Open(root)
    if UsdGeom.GetStageUpAxis(stage) == UsdGeom.Tokens.y:
        shutil.rmtree(work)
        return "already Y-up"
    for prim in stage.GetPseudoRoot().GetChildren():
        xformable = UsdGeom.Xformable(prim)
        if not xformable:
            continue
        op = xformable.AddRotateXOp(opSuffix="yUp")
        op.Set(-90.0)
        others = [o for o in xformable.GetOrderedXformOps() if o.GetOpName() != op.GetOpName()]
        xformable.SetXformOpOrder([op] + others)
    UsdGeom.SetStageUpAxis(stage, UsdGeom.Tokens.y)
    stage.GetRootLayer().Save()
    out = path + ".tmp.usdz"
    if not UsdUtils.CreateNewARKitUsdzPackage(root, out):
        shutil.rmtree(work)
        return "packaging failed"
    os.replace(out, path)
    shutil.rmtree(work)
    return "fixed"


if __name__ == "__main__":
    results = {}
    for file in sys.argv[1:]:
        result = fix(file)
        results[result] = results.get(result, 0) + 1
        if result not in ("fixed", "already Y-up"):
            print(file, result)
    print(results)
