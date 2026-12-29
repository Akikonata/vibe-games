# 逐风遗迹 · Windfall

第三人称动作冒险 Demo。用两名剑士探索风眠原，在任意顺序下清除三处遗迹的守卫，最后到北方日轮圣殿挑战焚日巨像。通关后可以留在地图上清怪、寻找剩余宝箱。

![风眠原实机画面](assets/cover.jpg)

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
| 按住 J、连续单击画面或按住剑按钮 | 三段连击，末段为旋转斩 |
| E | 风暴斩，冷却 5 秒。岚的伤害更高，澪能减速普通敌人 |
| Shift 或 K、空格 | 消耗体力翻滚、跳跃 |
| F 或右键 | 锁定附近的敌人，再按一次或拖动镜头解除 |
| Tab、Q | 切换剑士、喝药恢复 65 生命 |
| M、Esc | 全图、暂停 |
| C | 打开或关闭双人动作对照，拖动可旋转模型 |

触屏用左侧摇杆移动，拖动画面转向，右侧按键战斗。点头像切人、点小地图展开全图。动作对照也可从暂停菜单进入。首次交互后开启声音。

地图上红点是敌人，方形是宝箱。每处遗迹有一名树灵和两名地精，清除后风印从金色变成青色。注意红色地面预警，在重击落下前翻滚。阵亡重试保留本局等级、已击败的敌人、宝箱和风印。当前版本为单局体验，刷新页面和重新开始会清空进度。

## OpenGame GCD 实测

取材于[原帖](https://x.com/0xrishi/status/2137546230096134358)介绍的 [OpenGame Game Character Database](https://opengame.io/gcd)。通过[公开 API](https://characters.opengame.io/v1)获取 5 个角色的普通 GLB 和 18 个独立动作。下表是实际选用的样本，体积按十进制 MB 计，未含共享动作。

| 游戏角色 | GCD 来源 | 原始三角面 | 游戏三角面 | 原始 MB | 游戏 MB |
| --- | --- | ---: | ---: | ---: | ---: |
| 岚 | [Tarik Yalcin](https://opengame.io/gcd/tarik-yalcin) | 197,061 | 66,517 | 12.53 | 2.02 |
| 澪 | [Weronika Szymanska](https://opengame.io/gcd/weronika-szymanska) | 196,600 | 72,947 | 13.96 | 2.46 |
| 荒原地精 | [Vexx Oilgrease](https://opengame.io/gcd/vexx-oilgrease) | 152,686 | 52,227 | 10.85 | 1.40 |
| 枯枝树灵 | [Alderbark Ancient](https://opengame.io/gcd/alderbark-ancient) | 187,939 | 68,532 | 13.87 | 2.14 |
| 焚日巨像 | [Magmor Slagcore](https://opengame.io/gcd/magmor-slagcore) | 170,884 | 57,932 | 11.61 | 1.66 |
| 合计 | 5 个模型 | 905,170 | 318,155 | 62.82 | 9.68 |

五个模型都有 52 个蒙皮关节，Three.js 可按同一套 Mixamo 骨骼名称绑定动作。角色的骨骼由 SkeletonUtils 独立克隆，每个实体有自己的 AnimationMixer，18 个动作合并为约 1.11 MB 的共享 GLB。按 C 可以从五个角色中任选两个，同步看待机、奔跑、翻滚、出拳、重击和施法。为了比较动作，对照场景统一使用原始模型比例，战斗中有额外的体型缩放。

**省下的工作**是建模、贴图、蒙皮和大量基础动作制作。本次抽样没有手工重绑骨骼。复用最顺利的是两名剑士之间的切换。高大怪物能播放同一动作，翻滚时头部会穿进台面，部分动作也能看到脚滑和装备穿插。正式项目还要按体型校准脚底、握持点与攻击距离。本次只测了这组人形骨骼样本。

**游戏侧的工作**包括地形、风动树草、日晷遗迹、武器与围巾、相机遮挡、技能判定、怪物行为、血量、碰撞、特效和触控。翻滚与旋转斩原动作带前移，代码移除了相应根骨水平位移，改由碰撞模拟推进。跳跃高度由游戏控制。原始模型经 glTF Transform 减面、移除部分材质贴图、压缩 WebP 和 meshoptimizer 编码。保留 UV 接缝能显著减少脸部碎纹。

## 验证与维护

打开 [浏览器回归测试](http://127.0.0.1:4188/tests/) 即可使用真实地图、角色和战斗逻辑按每秒 60 步模拟。覆盖阵亡重试、喝药、连击接技能、切人、跳跃、翻滚、三处风印、首领战、通关后继续开宝箱。

本机 Apple M2 Max、Chromium 无头模式、Metal 后端、1440 × 900 视口下，出生点和第一组地精战各采样约 3.3 秒，requestAnimationFrame 回调约 120 次/秒，95 分位帧间隔约 9.2 毫秒。此数据仅描述本机短时采样，游戏逻辑为固定 60 Hz。触控使用 Chromium 模拟，未测手机真机。

- `src/actors.js` 负责动作绑定、根骨处理、武器挂点，`src/codex.js` 负责动作对照。
- `src/game.js` 负责角色数值、技能、敌人行为和任务，`src/fx.js` 负责战斗表现。
- `src/land.js`、`grove.js`、`path.js`、`ruins.js` 生成场景，`render.js` 负责光照与相机。
- `src/main.js` 负责输入与主循环，`hud.js`、`icons.js` 和 `map.js` 负责界面。
- `src/audio.js` 在 Web Audio 中播放 48 秒原创循环配乐和 13 种合成音效。器乐配乐由 Sound 生成并处理循环接缝。

## 资源使用范围

角色、头像和动作随本游戏使用。按 [OpenGame GCD 许可](https://github.com/opengamehq/game-character-database/blob/main/LICENSE.md)，可以将其用于自己的游戏并随成品发行，不能单独分发模型、动画或将它们打成素材包。若要获取源素材，请前往上表的官方角色页。

本地渲染依赖为 [Three.js r180](vendor/THREE-LICENSE.txt) 和 [meshoptimizer 解码器](vendor/MESHOPT-LICENSE.md)。
