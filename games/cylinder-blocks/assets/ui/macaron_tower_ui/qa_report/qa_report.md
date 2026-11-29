# Game UI QA Gate Report — `macaron_tower_ui`

- **Verdict**: **PASS** (`PASS=19`, `WARN=0`, `FAIL=0`)
- **Contact Sheet**: `qa_contact_sheet.png`

| Status | Category | Code | Message | Detail |
| :---: | :--- | :--- | :--- | :--- |
| **PASS** | Contract | `SPEC_OK` | ui_spec.json valid (casual_puzzle, 2 screens) |  |
| **PASS** | Contract | `MANIFEST_IDS_OK` | 11 unique planned UI asset(s) |  |
| **PASS** | Plan | `STYLE_ANCHOR_OK` | Style anchor planned: ['style_anchor_main'] |  |
| **PASS** | Contract | `SCREEN_REFS_OK` | All screen layout slots map to planned assets |  |
| **PASS** | Prompts | `PROMPTS_OK` | All 11 UTF-8 prompt files compiled |  |
| **PASS** | Readability | `BODY_CONTRAST` | text_primary vs surface_panel WCAG contrast = 14.68:1 |  |
| **PASS** | Readability | `CTA_CONTRAST` | text_on_accent vs accent_primary WCAG contrast = 7.50:1 |  |
| **PASS** | Readability | `HUD_HP_CONTRAST` | hp_high vs bg_canvas WCAG contrast = 10.89:1 |  |
| **PASS** | Ergonomics | `HUD_COV_hud` | Gameplay HUD 'hud' coverage = 5.9% (<= 22.0%) |  |
| **PASS** | Assets | `ALL_ASSETS_PRESENT` | All 11 processed UI asset PNGs present |  |
| **PASS** | Performance | `TEXTURE_SIZES_OK` | All texture dimensions <= 2048px |  |
| **PASS** | Performance | `VRAM_OK` | Estimated uncompressed UI VRAM = 8.95MB |  |
| **PASS** | Alpha | `ALPHA_MATTING_OK` | All transparent UI assets have valid foreground/transparent alpha masks |  |
| **PASS** | Alpha | `CHROMA_DESPILL_OK` | Zero objectionable chroma fringe spill on silhouette edges |  |
| **PASS** | NineSlice | `NINE_SLICE_OK` | All 9-slice panels/buttons have safe stretchable center corridors |  |
| **PASS** | Exports | `OK_ui_theme.css` | Verified exports/ui_theme.css |  |
| **PASS** | Exports | `OK_ui_manifest_runtime.json` | Verified exports/ui_manifest_runtime.json |  |
| **PASS** | Exports | `OK_godot_theme_spec.json` | Verified exports/godot_theme_spec.json |  |
| **PASS** | Exports | `OK_index.html` | Verified preview/index.html |  |
