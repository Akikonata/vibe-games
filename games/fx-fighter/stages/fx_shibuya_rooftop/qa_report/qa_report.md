# 3D Fighting Stage QA Report — `fx_shibuya_rooftop`

**Verdict**: **PASS** (`PASS=17`, `WARN=0`, `FAIL=0`)

| Status | Category | Code | Message | Details |
| :--- | :--- | :--- | :--- | :--- |
| **PASS** | Contract | `OK_stage_spec.json` | stage_spec.json contract valid |  |
| **PASS** | Contract | `OK_arena_bounds.json` | arena_bounds.json contract valid |  |
| **PASS** | Contract | `OK_cameras.json` | cameras.json contract valid |  |
| **PASS** | Contract | `OK_lighting_env.json` | lighting_env.json contract valid |  |
| **PASS** | Contract | `SPAWN_SEPARATION` | P1/P2 spawn separation = 4.00m |  |
| **PASS** | Geometry | `TRIS_OK` | Render triangles 5,022 within 60fps budget |  |
| **PASS** | Performance | `MATS_OK` | Material slots 17 within budget |  |
| **PASS** | Performance | `DRAWCALL_OK` | Render primitives 46 within 60fps draw-call budget |  |
| **PASS** | Zoning | `ZONES_COMPLETE` | All 5 spatial zones present | Zone0_Arena:356t, Zone1_Boundary:636t, Zone2_Midground:2,930t, Zone3_Foreground:60t, Zone4_Vista:1,164t |
| **PASS** | Anchors | `ANCHORS_OK` | Found 7 stage anchors |  |
| **PASS** | Collision | `COLLISION_OK` | Found 9 collision meshes (floor + boundaries) |  |
| **PASS** | Lightmap | `UV2_OK` | Static Lightmap UV2 coverage = 100.0% |  |
| **PASS** | Floor | `FLOOR_PRECISION_OK` | Playable floor 100% covered (683/683), max deviation 2.00mm |  |
| **PASS** | Enclosure360 | `ENCLOSURE_360_OK` | True 3D 360-deg enclosure verified (100.0% ray coverage) |  |
| **PASS** | Topology | `SCALE_OK` | Zero negative-scale transforms |  |
| **PASS** | Alignment | `ALIGN_Anchor_Spawn_P1` | Anchor_Spawn_P1 world-space aligned (drift 0.0mm) |  |
| **PASS** | Alignment | `ALIGN_Anchor_Spawn_P2` | Anchor_Spawn_P2 world-space aligned (drift 0.0mm) |  |

## Spatial Zone Budget Breakdown

| Zone | Mesh Nodes | Primitives | Triangles |
| :--- | ---: | ---: | ---: |
| `Zone0_Arena` | 3 | 5 | 356 |
| `Zone1_Boundary` | 11 | 17 | 636 |
| `Zone2_Midground` | 10 | 28 | 2,930 |
| `Zone3_Foreground` | 1 | 2 | 60 |
| `Zone4_Vista` | 1 | 3 | 1,164 |
