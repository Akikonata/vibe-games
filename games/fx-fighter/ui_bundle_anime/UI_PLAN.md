# UI 设计规划蓝图 — FX Fighter Kurumi

- **Kit ID**: `ui_bundle_anime`
- **游戏类型**: `fighting` · **画幅方向**: `landscape` (1920×1080)
- **美术风格**: Cute vibrant 2026 Japanese TV anime fighting game UI inspired by FX Senshi Kurumi-chan, Granblue Fantasy Versus and Idolmaster pop anime style, glossy rounded pastel sakura pink (#FF7BC8), creamy white (#FFF7FD), mint sky cyan (#5CE1E6) and warm yen-gold (#FFD15C) cel-shaded frames, cute subtle anime sparkles, soft plum-violet outlines (#351E4D), clean playful anime arcade UI plating (NOT dark sci-fi cyberpunk metal)
- **自动抠图色度底色**: `#0000FF`（已按色板欧氏距离最大化自动选择）
- **预计生图任务数**: **13 张**（风格锚点 1 张 + 独立组件 12 张）

## 1. 界面规划（Screens）

| Screen ID | 名称 | 类型 | 包含槽位数 | 核心职责 |
| :--- | :--- | :---: | :---: | :--- |
| `hud` | Combat HUD | Gameplay HUD | 8 | 60fps top/bottom combat overlay (HP bars, timer, super gauge, portrait frames) leaving >=80% arena unobstructed |
| `title_menu` | Title & Main Menu | Menu / Modal | 5 | Game title screen with atmospheric backdrop, logo banner, and primary navigation buttons |
| `character_select` | Fighter Roster Select | Menu / Modal | 4 | Character roster card grid, P1/P2 stat preview panel, and confirm button |
| `result_screen` | Victory / Match Result | Menu / Modal | 5 | Post-match rank summary, stats panel, combat icons, and rematch actions |

## 2. UI 元素生成清单（Asset Manifest）

| 序号 | Asset ID | 类别 | 生图规格 | 目标像素 | 透明抠图 | 9-Slice | 派生四态 | 提示词文件 |
| :---: | :--- | :--- | :---: | :---: | :---: | :---: | :---: | :--- |
| 1 | `style_anchor_main` | `style_anchor` | `1536x1024` | `1536×1024` | 否 | 否 | 否 | `prompts/style_anchor_main.prompt.txt` |
| 2 | `hud_hp_bar_frame` | `progress_bar` | `1536x1024` | `680×96` | 是 | 是 | 否 | `prompts/hud_hp_bar_frame.prompt.txt` |
| 3 | `hud_hp_fill` | `gauge_fill` | `1536x1024` | `640×56` | 是 | 否 | 否 | `prompts/hud_hp_fill.prompt.txt` |
| 4 | `hud_super_bar_frame` | `progress_bar` | `1536x1024` | `520×84` | 是 | 是 | 否 | `prompts/hud_super_bar_frame.prompt.txt` |
| 5 | `hud_timer_frame` | `icon` | `1024x1024` | `180×180` | 是 | 否 | 否 | `prompts/hud_timer_frame.prompt.txt` |
| 6 | `hud_portrait_frame` | `nine_slice_panel` | `1024x1024` | `256×256` | 是 | 是 | 否 | `prompts/hud_portrait_frame.prompt.txt` |
| 7 | `panel_main_frame` | `nine_slice_panel` | `1536x1024` | `640×420` | 是 | 是 | 否 | `prompts/panel_main_frame.prompt.txt` |
| 8 | `btn_primary` | `button` | `1536x1024` | `420×104` | 是 | 是 | 是 | `prompts/btn_primary.prompt.txt` |
| 9 | `btn_secondary` | `button` | `1536x1024` | `420×96` | 是 | 是 | 是 | `prompts/btn_secondary.prompt.txt` |
| 10 | `banner_ko_title` | `banner` | `1536x1024` | `720×180` | 是 | 否 | 否 | `prompts/banner_ko_title.prompt.txt` |
| 11 | `icon_sheet_combat` | `icon_sheet` | `1024x1024` | `256×256` | 是 | 否 | 否 | `prompts/icon_sheet_combat.prompt.txt` |
| 12 | `menu_backdrop` | `backdrop` | `1536x1024` | `1920×1080` | 否 | 否 | 否 | `prompts/menu_backdrop.prompt.txt` |
| 13 | `panel_vn_dialogue` | `nine_slice_panel` | `1536x1024` | `1120×240` | 是 | 是 | 否 | `prompts/panel_vn_dialogue.prompt.txt` |

## 3. 核心色板令牌（Design Tokens）

| Token | Hex |
| :--- | :--- |
| `bg_canvas` | `#1F1630` |
| `surface_panel` | `#2B1F42` |
| `surface_elevated` | `#392A57` |
| `border_primary` | `#FF9CE3` |
| `accent_primary` | `#FF7BC8` |
| `accent_secondary` | `#5CE1E6` |
| `text_primary` | `#FFF9FD` |
| `text_secondary` | `#D7C5E8` |
| `text_on_accent` | `#26102A` |
| `hp_high` | `#5CE69A` |
| `hp_low` | `#FF5E7E` |
| `meter_energy` | `#FFD15C` |
| `danger` | `#FF5E7E` |
| `success` | `#5CE69A` |
| `warning` | `#FFD15C` |

## 4. 下一步执行命令

```bash
# 1. 零计费预检 RightAPI 参数与提示词
python3 pipeline/generate_ui.py --bundle /Users/panzheng/Documents/vibe-games/games/fx-fighter/ui_bundle_anime --phase all --dry-run

# 2. 先生成风格锚点图确认整体画风
python3 pipeline/generate_ui.py --bundle /Users/panzheng/Documents/vibe-games/games/fx-fighter/ui_bundle_anime --phase anchor

# 3. 基于风格锚点参考图批量生成所有 UI 组件
python3 pipeline/generate_ui.py --bundle /Users/panzheng/Documents/vibe-games/games/fx-fighter/ui_bundle_anime --phase components

# 4. 自动抠图、九宫格探测、导出 HTML5/Godot4 配置并过 QA 门禁
python3 pipeline/build_ui.py --bundle /Users/panzheng/Documents/vibe-games/games/fx-fighter/ui_bundle_anime --qa
```
