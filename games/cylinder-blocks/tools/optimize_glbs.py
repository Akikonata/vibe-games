#!/usr/bin/env python3
"""
Headless Blender WebGL optimizer for Tripo3D GLB assets.
Decimates ultra-high Tripo meshes (~200k+ tris, 42MB) to crisp toy-grade WebGL meshes
(~3,500 tris + 512px JPEG PBR textures, ~300-600KB each) so all 9 models load in <1s on mobile.

Run:
  /Applications/Blender.app/Contents/MacOS/Blender --background --python games/cylinder-blocks/tools/optimize_glbs.py
"""
import os
import shutil
from pathlib import Path
import bpy

ROOT = Path("/Users/panzheng/Documents/vibe-games")
MODELS_DIR = ROOT / "games/cylinder-blocks/assets/models"
RAW_BACKUP_DIR = ROOT / "tmp/cylinder-blocks/tripo_raw"
RAW_BACKUP_DIR.mkdir(parents=True, exist_ok=True)

TARGET_FACES = {
    "tower_base": 4500,
    "tower_crown": 4500,
    "mascot_bear": 5000,
    "treasure_chest": 4500,
    "obstacle_crate": 2200,
    "obstacle_starpod": 2400,
    "obstacle_stone": 2400,
    "prop_mallet": 3000,
    "prop_bomb": 3000,
}

MAX_TEX = 512


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def optimize_one(name: str, target_faces: int):
    glb_path = MODELS_DIR / f"{name}.glb"
    raw_path = RAW_BACKUP_DIR / f"{name}.raw.glb"
    if not glb_path.exists():
        print(f"[opt] SKIP missing {glb_path}")
        return

    # 仅当源文件较大 (> 2MB) 时备份原始高模并压缩；如果已压缩则从 raw_path 重新处理或跳过
    size_mb = glb_path.stat().st_size / (1024 * 1024)
    if size_mb <= 2.0 and raw_path.exists():
        print(f"[opt] ALREADY OPTIMIZED {name}.glb ({size_mb:.2f} MB)")
        return

    if size_mb > 2.0 and not raw_path.exists():
        shutil.copy2(glb_path, raw_path)

    src = raw_path if raw_path.exists() else glb_path
    clear_scene()
    bpy.ops.import_scene.gltf(filepath=str(src))

    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    total_polys = sum(len(o.data.polygons) for o in meshes)

    if total_polys > target_faces:
        ratio = max(0.015, min(1.0, target_faces / max(1, total_polys)))
        for o in meshes:
            if len(o.data.polygons) < 400:
                continue
            bpy.context.view_layer.objects.active = o
            mod = o.modifiers.new(name="WebGLDecimate", type="DECIMATE")
            mod.decimate_type = "COLLAPSE"
            mod.ratio = ratio
            mod.use_collapse_triangulate = True
            bpy.ops.object.modifier_apply(modifier=mod.name)

    # 缩放贴图到 512x512 以显著降低体积并保持玩具 PBR 光泽清晰
    for img in bpy.data.images:
        try:
            if img.size[0] > MAX_TEX or img.size[1] > MAX_TEX:
                img.scale(MAX_TEX, MAX_TEX)
            img.pack()
        except Exception as e:
            print(f"[opt] warn image {img.name}: {e}")

    tmp_out = MODELS_DIR / f"{name}.opt.glb"
    bpy.ops.export_scene.gltf(
        filepath=str(tmp_out),
        export_format="GLB",
        export_image_format="JPEG",
        export_jpeg_quality=82,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_yup=True,
    )

    if tmp_out.exists() and tmp_out.stat().st_size > 1000:
        shutil.move(str(tmp_out), str(glb_path))
        new_kb = glb_path.stat().st_size / 1024
        new_polys = sum(len(o.data.polygons) for o in bpy.context.scene.objects if o.type == "MESH")
        print(f"[opt] OK {name}.glb: {size_mb:.1f} MB ({total_polys} polys) -> {new_kb:.0f} KB ({new_polys} polys)")
    else:
        print(f"[opt] FAIL {name}.glb export empty")


def main():
    for name, faces in TARGET_FACES.items():
        optimize_one(name, faces)


if __name__ == "__main__":
    main()
