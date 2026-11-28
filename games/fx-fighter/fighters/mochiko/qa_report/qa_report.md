# 3D NPR Fighting Character QA Report — `mochiko`

- **Overall Verdict**: **FAIL** (`PASS=19`, `WARN=2`, `FAIL=1`, `INFO=0`)
- **Timestamp**: `2026-11-29T04:25:18`
- **GLB**: `/Users/panzheng/Documents/vibe-games/games/fx-fighter/fighters/mochiko/model.glb` (8.24 MB, 36,000 tris, 78 joints, 26 clips)

## QA Gate Checklist

| Status | Category | Check | Message |
| :--- | :--- | :--- | :--- |
| **PASS** | `geometry` | `file_size` | GLB file size 8.24 MB within budget |
| **PASS** | `geometry` | `triangle_budget` | Triangle count 36,000 within NPR 60FPS budget |
| **PASS** | `geometry` | `material_budget` | Material count 1 within draw-call budget |
| **PASS** | `npr` | `vertex_normals` | NORMAL attribute present |
| **PASS** | `npr` | `uv0` | TEXCOORD_0 UV channel present |
| **PASS** | `npr` | `smooth_outline_channel` | NPR smooth outline / tangent channel detected: ['COLOR_1', 'TANGENT'] |
| **PASS** | `skeleton` | `bone_count` | 78 skin joints within budget |
| **FAIL** | `skeleton` | `humanoid_mapping` | Missing required humanoid bone groups: ['spine', 'chest', 'left_arm', 'left_forearm', 'left_hand', 'right_arm', 'right_forearm', 'right_hand', 'left_upleg', 'left_leg', 'left_foot', 'right_upleg', 'right_leg', 'right_foot'] |
| **WARN** | `skeleton` | `combat_sockets` | Missing 5 standardized combat sockets (falling back to bone names): ['socket_hit_handl', 'socket_hit_handr', 'socket_hit_footl', 'socket_hit_footr', 'socket_projectile'] |
| **PASS** | `npr` | `facial_blendshapes` | 6 facial morph targets found |
| **PASS** | `animation` | `clip_count` | 26 animation clips embedded |
| **PASS** | `animation` | `recommended_coverage` | All core fighting animation categories covered |
| **PASS** | `animation` | `npr_stepped_keys` | 26 clips use STEP (GGST limited-animation) interpolation |
| **PASS** | `frame_data` | `logic_fps` | moves.json locked to 60Hz deterministic logic frames |
| **PASS** | `frame_data` | `frame_math` | All 4 moves pass 60Hz frame-window checks |
| **PASS** | `frame_data` | `bone_bindings` | All hitbox/hurtbox bone bindings exist in GLB skeleton |
| **PASS** | `frame_data` | `anim_clip_bindings` | All move anim_clips matched GLB animations |
| **PASS** | `blender_audit` | `grounding` | Feet grounded cleanly at Y=-0.0088m |
| **PASS** | `blender_audit` | `height_scale` | Evaluated height 1.5566m matches spec 1.575m |
| **PASS** | `blender_audit` | `skinning_weights` | Skinning integrity clean (unskinned=0) |
| **PASS** | `blender_audit` | `max_4_influences` | All vertices within <=4 bone influences |
| **WARN** | `blender_audit` | `topology_manifold` | 12888 non-manifold edges detected (can cause Inverted Hull outline artifacts) |
