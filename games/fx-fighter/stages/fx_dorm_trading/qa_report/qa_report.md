# 3D Fighting Stage QA Report — `fx_dorm_trading`

**Verdict**: **WARN** (`PASS=16`, `WARN=1`, `FAIL=0`)

| Status | Category | Code | Message | Details |
| :--- | :--- | :--- | :--- | :--- |
| **PASS** | Contract | `OK_stage_spec.json` | stage_spec.json contract valid |  |
| **PASS** | Contract | `OK_arena_bounds.json` | arena_bounds.json contract valid |  |
| **PASS** | Contract | `OK_cameras.json` | cameras.json contract valid |  |
| **PASS** | Contract | `OK_lighting_env.json` | lighting_env.json contract valid |  |
| **PASS** | Contract | `SPAWN_SEPARATION` | P1/P2 spawn separation = 3.65m |  |
| **PASS** | Geometry | `TRIS_OK` | Render triangles 4,464 within 60fps budget |  |
| **WARN** | Performance | `MATS_WARN` | Materials 20 > soft cap 18 |  |
| **PASS** | Performance | `DRAWCALL_OK` | Render primitives 49 within 60fps draw-call budget |  |
| **PASS** | Zoning | `ZONES_COMPLETE` | All 5 spatial zones present | Zone0_Arena:84t, Zone1_Boundary:1,408t, Zone2_Midground:1,676t, Zone3_Foreground:60t, Zone4_Vista:1,296t |
| **PASS** | Anchors | `ANCHORS_OK` | Found 6 stage anchors |  |
| **PASS** | Collision | `COLLISION_OK` | Found 5 collision meshes (floor + boundaries) |  |
| **PASS** | Lightmap | `UV2_OK` | Static Lightmap UV2 coverage = 100.0% |  |
| **PASS** | Floor | `FLOOR_PRECISION_OK` | Playable floor 100% covered (285/285), max deviation 2.40mm |  |
| **PASS** | Enclosure360 | `ENCLOSURE_360_OK` | True 3D 360-deg enclosure verified (100.0% ray coverage) |  |
| **PASS** | Topology | `SCALE_OK` | Zero negative-scale transforms |  |
| **PASS** | Alignment | `ALIGN_Anchor_Spawn_P1` | Anchor_Spawn_P1 world-space aligned (drift 0.0mm) |  |
| **PASS** | Alignment | `ALIGN_Anchor_Spawn_P2` | Anchor_Spawn_P2 world-space aligned (drift 0.0mm) |  |

## Spatial Zone Budget Breakdown

| Zone | Mesh Nodes | Primitives | Triangles |
| :--- | ---: | ---: | ---: |
| `Zone0_Arena` | 3 | 4 | 84 |
| `Zone1_Boundary` | 8 | 24 | 1,408 |
| `Zone2_Midground` | 5 | 20 | 1,676 |
| `Zone3_Foreground` | 1 | 4 | 60 |
| `Zone4_Vista` | 1 | 2 | 1,296 |
