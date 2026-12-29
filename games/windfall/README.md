# 逐风遗迹 · Windfall

第三人称动作冒险 Demo。在两名剑士、弓箭手、法师和刺客之间自由切换，探索风眠原，按任意顺序挑战三座遗迹的守卫和首领，最后到北方日轮圣殿挑战焚日巨像。通关后可以留在地图上清怪、寻找剩余宝箱。

[在线游玩](https://akikonata.github.io/vibe-games/games/windfall/) ｜ [三大首领实战](https://akikonata.github.io/vibe-games/games/windfall/assets/wardens.mp4) ｜ [三职业与守卫实战](https://akikonata.github.io/vibe-games/games/windfall/assets/party.mp4) ｜ [十种异兽实战](https://akikonata.github.io/vibe-games/games/windfall/assets/hunts.mp4) ｜ [初版通关视频](https://akikonata.github.io/vibe-games/games/windfall/assets/gameplay.mp4)

![翎对阵二阶段的霜羽女王](assets/wardens.jpg)

## 启动

macOS 上可双击本目录的 `启动游戏.command`。脚本使用 Python 3 在本机随机空闲端口启动静态服务，打开默认浏览器。关闭终端或按 Control+C 即停止。

也可在仓库根目录运行以下命令，然后访问 [本地游戏](http://127.0.0.1:4188/)。

```sh
python3 -m http.server 4188 --bind 127.0.0.1 --directory games/windfall
```

需要支持 WebGL 2、ES 模块与 WebP 的现代浏览器。Three.js、解码器、模型、动作和音频均在本地，无需 npm 构建或 API 密钥。直接通过 file 协议打开 HTML 时，浏览器可能拦截模块和模型。

## 操作

| 按键 | 动作 |
| --- | --- |
| WASD 或方向键 | 相对镜头移动 |
| 鼠标拖动、滚轮 | 转动视角、调整距离 |
| 按住 J、连续单击画面或按住攻击按钮 | 使用当前武器普攻 |
| E | 施放当前角色的技能，各自独立冷却 |
| Shift 或 K、空格 | 消耗体力翻滚、跳跃 |
| F 或右键 | 锁定附近的敌人，再按一次或拖动镜头解除 |
| 1–5 或点头像、Tab | 指定角色出战、依次切换角色 |
| Q | 喝药恢复 65 生命 |
| M、Esc | 全图与异兽追踪、暂停 |
| C | 打开或关闭图鉴。点名字换角色，拖动可旋转模型，点「招式」预览各自的攻击动作 |

触屏用左侧摇杆移动，拖动画面转向，右侧按键战斗。点小地图展开全图。动作对照也可从暂停菜单进入。首次交互后开启声音。

地图上红点是敌人，方形是宝箱。进入遗迹中心 12 米内、靠近守卫或从远处命中守卫，都会引来整队。出现「守卫迎战」时可直接攻击。击败一名树灵和两名地精后，遗迹首领自动现身。击败该首领，风印才会从金色变成青色。北方日轮圣殿需要点亮全部三枚风印。若巨像仍在封印中，靠近即可看到尚未清除的遗迹名。

注意红色地面预警，在重击落下前翻滚。阵亡重试保留本局等级、已击败的敌人、宝箱和风印。当前版本为单局体验，刷新页面和重新开始会清空进度。

## 三座遗迹与首领

按 **M** 打开地图，王冠标记表示已现身的首领。战斗中可以看血条下方的招式名、读条与躲避提示。首领登场时短暂无敌，生命首次降到 50% 时会中断旧招式，进入约 1.1 秒的无敌觉醒期。此时适合喝药、换人或调整站位。

| 遗迹 | 首领与 GCD 模型 | 第一阶段 | 半血后的变化 |
| --- | --- | --- | --- |
| 霜叶庭 | [霜羽女王 · Valkyra Froststride](https://opengame.io/gcd/valkyra-froststride) | 拉开距离，扇形射出五枚冰羽 | 展开冰翼，连续两次在脚下召唤冰锥，冰羽增加到九枚。离开蓝圈，再起跳避开齐射 |
| 苍苔回廊 | [苍苔树王 · Gnarlroot Sentinel](https://opengame.io/gcd/gnarlroot-sentinel) | 震地后向外扩散一道年轮冲击波 | 长出枝角，连续锁定三次藤刺，冲击波变成两道。保持移动，等波纹接近再分别起跳 |
| 逐风台 | [逐风龙将 · Draven Cobaltmaw](https://opengame.io/gcd/draven-cobaltmaw) | 直线冲锋，近身时回旋攻击 | 背后浮现紫色刃轮，冲锋后重新瞄准并折返，再放大范围旋涡。侧闪两次后离开紫圈 |

撤到距遗迹中心 26 米外，首领停止追击并归位，保留血量与阶段。阵亡重试时，仍存活的首领恢复满血并回到第一阶段，已清除的守卫不会复活。每击败一名遗迹首领，获得一瓶药剂并恢复 24 点生命。击败三位首领后再去北方圣殿。

[64 秒实机试玩](https://akikonata.github.io/vibe-games/games/windfall/assets/wardens.mp4)从 0 秒、约 19 秒、约 42 秒分别进入霜叶庭、苍苔回廊和逐风台。三段使用脚本安排战斗起点、操作和镜头，首领召唤、伤害、觉醒和风印均由游戏模拟。大厅保留三段历史视频，旧视频中的风印解锁规则适用于当时的版本。

这次从 OpenGame GCD 引入三个模型和六段动作。三个模型的骨骼均有 52 个关节，合计从 553,595 个三角面、37.79 MB 减至 200,015 个三角面、5.62 MB。加上动作约 5.95 MB。游戏共用到 21 个角色模型和 44 段动作。二阶段的冰翼、枝角、刃轮、出招预警和弹道由游戏绘制，战斗逻辑和解锁规则也由游戏实现。

## 五人小队

| 快捷键 | 角色与 GCD 来源 | 武器和普攻 | E 技能 | 冷却 |
| --- | --- | --- | --- | --- |
| 1 | [岚 · 剑士](https://opengame.io/gcd/tarik-yalcin) | 逐风剑，三段连斩 | 烈风斩，重创周围敌人 | 5 秒 |
| 2 | [澪 · 霜剑士](https://opengame.io/gcd/weronika-szymanska) | 霜华剑，三段连斩 | 霜刃，减速普通敌人 | 5 秒 |
| 3 | [翎 · 弓箭手](https://opengame.io/gcd/sorel-kite-of-orchard) | 青羽长弓，能边走边射，射程 18 米 | 穿云箭，贯穿直线上 22 米内的敌人 | 4 秒 |
| 4 | [露露 · 法师](https://opengame.io/gcd/magical-apprentice-lulu) | 星月法杖，火球命中后溅射 | 星陨阵，在半径 4.3 米的固定区域连续轰击三次 | 7 秒 |
| 5 | [夜朔 · 刺客](https://opengame.io/gcd/omid-bahrami) | 影牙双匕，快速连刺，背后命中伤害翻倍 | 瞬影袭，绕到 8 米内的目标身后突刺，无目标时向前突进 | 4.5 秒 |

可以让翎在远处用穿云箭引来守卫，等敌人聚到一起，切露露放星陨阵，再切夜朔绕背。切人后，已经射出的箭和火球会继续飞行，放下的星陨阵也会打完三次。柱子会挡住远程攻击和突进。

这一版从 OpenGame GCD 取用了三个角色的模型、头像和十段动作。三个模型合计从 37.55 MB 压到 5.30 MB，含头像和新增动作共增加约 6.56 MB 游戏资源。五人小队版本共有 18 个角色模型和 38 段动作。弓、杖和双匕用 Three.js 制作，装在对应手骨上。选敌、弹道、命中、背刺、换人、技能特效与守卫协作由游戏实现。部分动作中手指和武器可能有轻微穿插。

[32 秒试玩](https://akikonata.github.io/vibe-games/games/windfall/assets/party.mp4)的四段依次展示翎、露露、夜朔和逐风台切人战。每段八秒，使用脚本安排起点、输入和镜头，战斗由游戏实时逻辑演算。大厅里的四段视频均在点击后加载。

## 十种异兽

按 **M** 或点右上角的小地图，在名单里选中目标。收起地图后跟随方向和距离寻找异兽。再点同一名字可以取消追踪。按 **C** 可同时查看任意两个角色的动作和打法提示。手机上可从暂停菜单打开图鉴。

每种异兽各有一只，合计十只。它们生活在三处遗迹之外，可自由选择挑战顺序，每击败两只奖励一瓶药剂。狩猎不影响风印的解锁条件。阵亡后保留狩猎进度，刷新页面会重置本局。下表按地图编号排列。

| 编号 | 角色与 GCD 来源 | 行为与招式 | 应对方法 |
|---|---|---|---|
| 01 | [铜角蛮牛](https://opengame.io/gcd/gorath-brasshorn) | 退开蓄力，沿箭头方向直线冲锋，遇障碍急停 | 横移离开冲锋路线，趁它停住时攻击 |
| 02 | [暮翼石像鬼](https://opengame.io/gcd/vespera-spirewing) | 绕行并拉开距离，扇形射出五道飞弹 | 跳过飞弹或从间隙接近 |
| 03 | [霜脊巨人](https://opengame.io/gcd/thrym-glaciermaw) | 逼近后咆哮，冰环向外扩散 | 冰环到脚边时起跳 |
| 04 | [毒伞菇灵](https://opengame.io/gcd/boletus-cragcap) | 往脚下播撒持续四秒的毒雾，随后后退 | 离开绿圈，从侧面接近 |
| 05 | [铁甲蛙骑](https://opengame.io/gcd/sir-croakwell-bogplate) | 锁定落点，高高跃起并重压，落地后短暂僵直 | 跑出落点再折返攻击 |
| 06 | [沼牙拳魔](https://opengame.io/gcd/voktar-swampgrin) | 贴身追拳，前两次追踪，第三拳锁定方向 | 退开或绕背反击 |
| 07 | [缚魂巫医](https://opengame.io/gcd/morra-hexbone) | 优先治疗附近受伤同伴，独处时从玩家身上汲取生命 | 在施法时命中它，或用障碍物切断连线 |
| 08 | [赤焰灯魔](https://opengame.io/gcd/zahir-flamebrand) | 远处走位，分三次锁定当前位置召唤陨火 | 连续移动，不要折返踩进旧落点 |
| 09 | [幽幕刺客](https://opengame.io/gcd/keldrin-korrath) | 侧绕后闪现到身后，刺向原来的站位 | 见紫圈先走开再转身 |
| 10 | [棱光晶卫](https://opengame.io/gcd/aurelia-quartzguard) | 保持间距，左右交替扫射，光束受障碍阻挡 | 迎着光束翻滚或绕到背后 |

十个新模型从 186.82 万三角面、132.91 MB 优化到 60.90 万三角面、13.76 MB。另有十段共享动作约 0.96 MB，新增约 14.72 MB 游戏资源。十种异兽版本的 15 个角色与 28 段动画在浏览器做了 420 组骨骼驱动检查，验证姿态会变化且数值有限。图鉴和实战另做画面抽查。

## OpenGame GCD 初版实测

取材于[原帖](https://x.com/0xrishi/status/2137546230096134358)介绍的 [OpenGame Game Character Database](https://opengame.io/gcd)。通过[公开 API](https://characters.opengame.io/v1)获取 5 个角色的普通 GLB 和 18 个独立动作。下表是实际选用的样本，体积按十进制 MB 计，未含共享动作。

| 游戏角色 | GCD 来源 | 原始三角面 | 游戏三角面 | 原始 MB | 游戏 MB |
| --- | --- | ---: | ---: | ---: | ---: |
| 岚 | [Tarik Yalcin](https://opengame.io/gcd/tarik-yalcin) | 197,061 | 66,517 | 12.53 | 2.02 |
| 澪 | [Weronika Szymanska](https://opengame.io/gcd/weronika-szymanska) | 196,600 | 72,947 | 13.96 | 2.46 |
| 荒原地精 | [Vexx Oilgrease](https://opengame.io/gcd/vexx-oilgrease) | 152,686 | 52,227 | 10.85 | 1.40 |
| 枯枝树灵 | [Alderbark Ancient](https://opengame.io/gcd/alderbark-ancient) | 187,939 | 68,532 | 13.87 | 2.14 |
| 焚日巨像 | [Magmor Slagcore](https://opengame.io/gcd/magmor-slagcore) | 170,884 | 57,932 | 11.61 | 1.66 |
| 合计 | 5 个模型 | 905,170 | 318,155 | 62.82 | 9.68 |

五个模型都有 52 个蒙皮关节，Three.js 可按同一套 Mixamo 骨骼名称绑定动作。角色的骨骼由 SkeletonUtils 独立克隆，每个实体有自己的 AnimationMixer，18 个动作合并为约 1.11 MB 的共享 GLB。初版按 C 可以从五个角色中任选两个，同步看待机、奔跑、翻滚、出拳、重击和施法。为了比较动作，对照场景统一使用原始模型比例，战斗中有额外的体型缩放。

**省下的工作**是建模、贴图、蒙皮和大量基础动作制作。本次抽样没有手工重绑骨骼。复用最顺利的是两名剑士之间的切换。高大怪物能播放同一动作，翻滚时头部会穿进台面，部分动作也能看到脚滑和装备穿插。正式项目还要按体型校准脚底、握持点与攻击距离。本次只测了这组人形骨骼样本。

**游戏侧的工作**包括地形、风动树草、日晷遗迹、武器与围巾、相机遮挡、技能判定、怪物行为、血量、碰撞、特效和触控。翻滚与旋转斩原动作带前移，代码移除了相应根骨水平位移，改由碰撞模拟推进。跳跃高度由游戏控制。原始模型经 glTF Transform 减面、移除部分材质贴图、压缩 WebP 和 meshoptimizer 编码。保留 UV 接缝能显著减少脸部碎纹。

## 验证与维护

打开 [浏览器回归测试](http://127.0.0.1:4188/tests/) 即可使用真实地图、角色和战斗逻辑按每秒 60 步模拟。139 项检查覆盖首领登场、半血觉醒、各招式命中和躲避、脱战与首领重试、风印解锁顺序、三处遗迹的 71 个可达入场点、守卫绕障、巨像解封、各职业命中与切换、技能独立冷却、十种异兽的攻击命中与反制、治疗打断、击败和重试时清除残留技能、狩猎奖励、阵亡重试、喝药、连击接技能、切人、跳跃、翻滚、三处风印、首领战、通关后继续开宝箱。

十种异兽版本在本机 Apple M2 Max、Chromium 无头模式、Metal 后端、1440 × 900 视口下，出生点和第一组地精战各采样约 3.3 秒，requestAnimationFrame 回调约 120 次/秒，95 分位帧间隔约 9.1 毫秒。此数据仅描述本机短时采样，游戏逻辑为固定 60 Hz。触控使用 Chromium 模拟，未测手机真机。

- `src/actors.js` 负责动作绑定、根骨处理、武器挂点，`src/codex.js` 负责动作对照。
- `src/wardens.js` 定义遗迹首领，`src/duels.js` 控制阶段、出招和命中，`src/warden-fx.js` 绘制觉醒与招式特效。
- `src/party.js` 定义队员与技能，`src/weapons.js` 制作武器，`src/techniques.js` 与 `src/hero-fx.js` 处理三种新职业的战斗和特效，`src/guards.js` 控制守卫触发、寻路和遗迹提示。
- `src/bestiary.js` 定义异兽与位置，`src/hunt.js` 控制行为和判定，`src/hunt-fx.js` 绘制预警和技能，`src/space.js` 处理移动与遮挡。
- `src/game.js` 负责角色数值、技能、敌人行为和任务，`src/fx.js` 负责战斗表现。
- `src/land.js`、`grove.js`、`path.js`、`ruins.js` 生成场景，`render.js` 负责光照与相机。
- `src/main.js` 负责输入与主循环，`hud.js`、`icons.js` 和 `map.js` 负责界面。
- `src/audio.js` 在 Web Audio 中播放 48 秒原创循环配乐和 23 种合成音效。器乐配乐由 Sound 生成并处理循环接缝。

## 资源使用范围

角色、头像和动作随本游戏使用。按 [OpenGame GCD 许可](https://github.com/opengamehq/game-character-database/blob/main/LICENSE.md)，可以将其用于自己的游戏并随成品发行，不能单独分发模型、动画或将它们打成素材包。若要获取源素材，请前往相应表格中的官方角色页。

本地渲染依赖为 [Three.js r180](vendor/THREE-LICENSE.txt) 和 [meshoptimizer 解码器](vendor/MESHOPT-LICENSE.md)。
