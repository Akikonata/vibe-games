# UI 设计规划蓝图 — Macaron Cylinder Tower

- **Kit ID**: `macaron_tower_ui`
- **游戏类型**: `casual_puzzle` · **画幅方向**: `portrait` (1080×1920)
- **美术风格**: cozy handcrafted maple wood and pastel macaron lacquered toy UI, soft cream white inner fill, rounded warm oak wood bevel trim, glossy mint green peach pink honey gold pastel jelly buttons, Pixar toy studio lighting, ultra clean crisp edges, zero text
- **自动抠图色度底色**: `#0000FF`（已按色板欧氏距离最大化自动选择）
- **预计生图任务数**: **11 张**（风格锚点 1 张 + 独立组件 10 张）

## 1. 界面规划（Screens）

| Screen ID | 名称 | 类型 | 包含槽位数 | 核心职责 |
| :--- | :--- | :---: | :---: | :--- |
| `hud` | Gameplay Top HUD | Gameplay HUD | 3 | Score pill, move/time counter, pause button, booster bar |
| `level_clear` | Level Clear & Stars Modal | Menu / Modal | 3 | Celebratory ribbon, 3-star rating showcase, next/retry buttons |

## 2. UI 元素生成清单（Asset Manifest）

| 序号 | Asset ID | 类别 | 生图规格 | 目标像素 | 透明抠图 | 9-Slice | 派生四态 | 提示词文件 |
| :---: | :--- | :--- | :---: | :---: | :---: | :---: | :---: | :--- |
| 1 | `style_anchor_main` | `style_anchor` | `1024x1536` | `1024×1536` | 否 | 否 | 否 | `prompts/style_anchor_main.prompt.txt` |
| 2 | `hud_score_pill` | `nine_slice_panel` | `1536x1024` | `380×96` | 是 | 是 | 否 | `prompts/hud_score_pill.prompt.txt` |
| 3 | `hud_progress_frame` | `progress_bar` | `1536x1024` | `480×80` | 是 | 是 | 否 | `prompts/hud_progress_frame.prompt.txt` |
| 4 | `panel_main_frame` | `nine_slice_panel` | `1024x1024` | `560×520` | 是 | 是 | 否 | `prompts/panel_main_frame.prompt.txt` |
| 5 | `btn_primary` | `button` | `1536x1024` | `380×112` | 是 | 是 | 是 | `prompts/btn_primary.prompt.txt` |
| 6 | `btn_icon_round` | `button` | `1024x1024` | `128×128` | 是 | 否 | 是 | `prompts/btn_icon_round.prompt.txt` |
| 7 | `banner_header` | `banner` | `1536x1024` | `640×168` | 是 | 否 | 否 | `prompts/banner_header.prompt.txt` |
| 8 | `icon_sheet_casual` | `icon_sheet` | `1024x1024` | `256×256` | 是 | 否 | 否 | `prompts/icon_sheet_casual.prompt.txt` |
| 9 | `btn_secondary` | `button` | `1536x1024` | `340×100` | 是 | 是 | 是 | `prompts/btn_secondary.prompt.txt` |
| 10 | `btn_gold` | `button` | `1536x1024` | `380×112` | 是 | 是 | 是 | `prompts/btn_gold.prompt.txt` |
| 11 | `icon_sheet_props` | `icon_sheet` | `1536x1024` | `384×256` | 是 | 否 | 否 | `prompts/icon_sheet_props.prompt.txt` |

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
python3 pipeline/generate_ui.py --bundle /Users/panzheng/Documents/vibe-games/games/cylinder-blocks/assets/ui/macaron_tower_ui --phase all --dry-run

# 2. 先生成风格锚点图确认整体画风
python3 pipeline/generate_ui.py --bundle /Users/panzheng/Documents/vibe-games/games/cylinder-blocks/assets/ui/macaron_tower_ui --phase anchor

# 3. 基于风格锚点参考图批量生成所有 UI 组件
python3 pipeline/generate_ui.py --bundle /Users/panzheng/Documents/vibe-games/games/cylinder-blocks/assets/ui/macaron_tower_ui --phase components

# 4. 自动抠图、九宫格探测、导出 HTML5/Godot4 配置并过 QA 门禁
python3 pipeline/build_ui.py --bundle /Users/panzheng/Documents/vibe-games/games/cylinder-blocks/assets/ui/macaron_tower_ui --qa
```
