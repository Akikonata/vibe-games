# Vibe Games · 纯 HTML5 休闲游戏合集

一个独立构建的 **原生 HTML5 + CSS3 + ES Modules** 休闲游戏合集，零构建依赖，可直接部署至 GitHub Pages、Cloudflare Pages、Netlify、Vercel 或任意静态服务器，同时兼容移动端触控与桌面端键鼠操作。

## 收录游戏

| 游戏 | 目录 | 核心玩法 |
| --- | --- | --- |
| **旋木奇塔 3D (Macaron Cylinder Tower)** | `games/cylinder-blocks/` | 治愈原木马卡龙 3D 圆柱俄罗斯方块（Three.js ESM + Tripo3D 9 款模型 + RightAPI 2D UI 套件），非实时轻点直落、10 大章节 1000 关锯齿卡点曲线、6 大救场道具与“差一点通关”模拟付费工坊 |
| **糖心蛇蛇 (Sweet Snake)** | `games/sweet-snake/` | 50 关可爱贪吃蛇大冒险、6 款技能蛇蛇伙伴、糖果小屋商店、动态蛇蛇花园、道具与星级体系、完整 BGM 与音效（支持触控滑动 + 键盘方向键/WASD + 鼠标拖动） |
| **甜点屋物语 (Patisserie Story)** | `games/patisserie-story/` | 焦糖古典欧风甜点屋经营 × RPG 视觉小说、11 道手绘欧洲经典甜点、5 大独立小游戏引擎（红砖烤炉 / 物理堆叠 / 三轨节拍 / 三口铜锅 / 接盘收集）、S/A/B 分歧剧情与过场漫画、2.5D 三分区实景糖屋营业（双层 6 格玻璃展示柜 / 桌边用餐清台 / 成本赤字与风铃湾打工中心 / 实景装潢升级）与食谱文化手账 |
| **烈焰拳皇 '98 (King of Flames '98)** | `games/kof-fighter/` | SNK 街机风 2D 格斗游戏，支持 PVE（简单/普通/噩梦三档 AI）与 PVP 本地双人对战，含草薙京、八神庵、不知火舞、特瑞·博加德、夏尔米、布鲁·玛丽 6 位经典格斗家、手绘大场景、透明动作精灵与技能特效、搓招/连招取消/打康/超必杀及手机端 8 向虚拟摇杆 |
| **不知火舞 3D 物理实验室 (Mai 3D Soft-Body Lab)** | `games/mai-physics-demo/` | 基于 Godot 4 引擎导出的 WebGL 2 3D 柔体物理交互 Demo，内置「腾讯混元3D版」与「Tripo3D版」双引擎不知火舞模型一键切换、实时对比「骨骼弹簧 / 质心顶点场 GPU / DOA混合笼」3 大乳摇算法、跳跃二段跳/龙炎舞/花蝶扇/魅惑摇摆与实时棚拍灯光调节 |

## 目录结构

```text
vibe-games/
├── index.html                  # Vibe Games 首页入口大厅
├── styles/portal.css           # 大厅样式
├── shared/web-ui.js            # 公共 HTML5 基础工具（localStorage、Toast、弹窗、触觉反馈）
└── games/
    ├── sweet-snake/            # 《糖心蛇蛇》纯 HTML5 版本
    │   ├── index.html
    │   ├── styles/main.css
    │   ├── src/                # ES Modules 源码（engine, garden, levels, snakes, items, audio, app, view）
    │   └── assets/             # 图片、地图、音频资源
    └── patisserie-story/       # 《甜点屋物语》纯 HTML5 版本
        ├── index.html
        ├── styles/             # 清晰 px 单位模块化 CSS
        ├── src/                # ES Modules 源码（data/, engines/, utils/, pages/, main.js）
        └── assets/images/      # 141 份手绘 SVG 与实景立绘/场景资源
```

## GitHub Pages 发布

本站直接发布 `dev` 分支根目录，无需安装依赖或构建。根目录的 `.nojekyll` 用于跳过 Jekyll 处理。

1. 将本地提交推送到 GitHub：`git push -u origin dev`。
2. 在仓库 **Settings → Pages → Build and deployment** 中，选择 **Deploy from a branch**，分支选择 **dev**，目录选择 **/(root)**，点击 **Save**。
3. 等待 **Actions → pages build and deployment** 成功后访问：
   - 游戏大厅：https://akikonata.github.io/vibe-games/
   - 糖心蛇蛇：https://akikonata.github.io/vibe-games/games/sweet-snake/
   - 甜点屋物语：https://akikonata.github.io/vibe-games/games/patisserie-story/
   - 烈焰拳皇 '98：https://akikonata.github.io/vibe-games/games/kof-fighter/
   - 不知火舞 3D 物理实验室：https://akikonata.github.io/vibe-games/games/mai-physics-demo/

后续推送到 `dev` 会自动更新网站。仅创建 GitHub 仓库不会发布网站，必须完成代码推送和 Pages 发布源设置。

## 本地运行

由于使用了原生 ES Modules（`<script type="module">`），请通过任意本地静态服务器打开（避免 `file://` CORS 限制）：

```bash
# 方式 1：Python 内置服务器
python3 -m http.server 8080

# 方式 2：Node npx serve
npx serve . -l 8080
```

然后在浏览器访问：
- 游戏大厅：`http://localhost:8080/`
- 糖心蛇蛇：`http://localhost:8080/games/sweet-snake/`
- 甜点屋物语：`http://localhost:8080/games/patisserie-story/`
