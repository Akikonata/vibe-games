# 3D NPR Fighting Character QA Report — `yasuko`

- **Overall Verdict**: **WARN** (`PASS=21`, `WARN=1`, `FAIL=0`, `INFO=0`)
- **Timestamp**: `2026-11-28T04:00:03`
- **GLB**: `/Users/panzheng/Documents/vibe-games/games/fx-fighter/fighters/yasuko/model.glb` (10.52 MB, 36,000 tris, 78 joints, 11 clips)

## QA Gate Checklist

| Status | Category | Check | Message |
| :--- | :--- | :--- | :--- |
| **PASS** | `geometry` | `file_size` | GLB file size 10.52 MB within budget |
| **PASS** | `geometry` | `triangle_budget` | Triangle count 36,000 within NPR 60FPS budget |
| **PASS** | `geometry` | `material_budget` | Material count 1 within draw-call budget |
| **PASS** | `npr` | `vertex_normals` | NORMAL attribute present |
| **PASS** | `npr` | `uv0` | TEXCOORD_0 UV channel present |
| **PASS** | `npr` | `smooth_outline_channel` | NPR smooth outline / tangent channel detected: ['COLOR_1', 'TANGENT'] |
| **PASS** | `skeleton` | `bone_count` | 78 skin joints within budget |
| **PASS** | `skeleton` | `humanoid_mapping` | All 16 core humanoid fighting bone groups matched |
| **PASS** | `skeleton` | `combat_sockets` | All standardized combat sockets present |
| **PASS** | `npr` | `facial_blendshapes` | 6 facial morph targets found |
| **PASS** | `animation` | `clip_count` | 11 animation clips embedded |
| **PASS** | `animation` | `recommended_coverage` | All core fighting animation categories covered |
| **PASS** | `animation` | `npr_stepped_keys` | 11 clips use STEP (GGST limited-animation) interpolation |
| **PASS** | `frame_data` | `logic_fps` | moves.json locked to 60Hz deterministic logic frames |
| **PASS** | `frame_data` | `frame_math` | All 4 moves pass 60Hz frame-window checks |
| **PASS** | `frame_data` | `bone_bindings` | All hitbox/hurtbox bone bindings exist in GLB skeleton |
| **PASS** | `frame_data` | `anim_clip_bindings` | All move anim_clips matched GLB animations |
| **PASS** | `blender_audit` | `grounding` | Feet grounded cleanly at Y=-0.0256m |
| **PASS** | `blender_audit` | `height_scale` | Evaluated height 1.4744m matches spec 1.475m |
| **PASS** | `blender_audit` | `skinning_weights` | Skinning integrity clean (unskinned=0) |
| **PASS** | `blender_audit` | `max_4_influences` | All vertices within <=4 bone influences |
| **WARN** | `blender_audit` | `topology_manifold` | 12234 non-manifold edges detected (can cause Inverted Hull outline artifacts) |
