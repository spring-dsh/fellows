# Fellows

多人协作开发项目。由 super agent（二春）承接开发，飞书群内多人分派任务。

## 查看最新版本

当前最新版本为 **v0.1.10-build1**（画面细节打磨：在 v0.1.9 风格验证版基础上精修行者比例与配色、缩小叶卡并加密叶簇 / 草丛、重写地表混合与微凹凸 / 湿感、岩石与矿露头改圆润多块组合、水面加入深度 / 折射 / 太阳高光与瀑布涟漪、远山改四圈层叠山脊与层状云带、压淡光柱与暗角、重绘完整 HUD；并加入植被透光 BACKLIGHT、远景 DOF 与局部雾体积）。美术实现、贴图来源、HUD、性能数据与 Before / After 同机位截图见 [docs/art.md](docs/art.md)；玩法、物品与资源点清单见 [docs/gathering.md](docs/gathering.md)。

- 群成员：按下方「运行方式」启动体验；版本交付说明由调度台在合并后补充。
- 调度台：每次合并后按 [版本交付说明模板](docs/releases/README.md) 新增当前版本说明、更新本入口与版本索引，即可直接转群。

## 协作方式

- 在飞书群里 **各自发新消息** @二春 派活，不要互相回复（回复会并进同一个话题 = 同一个任务）
- 一个任务 = 一个话题 = 一张工单 = 一个独立 worktree
- 分工按**文件/模块**切分，避免两人改同一批文件

## 版本号

`v<大>.<小>.<零星>-build<N>`，规则同至管家 Android 项目。

## 运行方式（Godot 4 · Forward+ / Vulkan）

工程使用 Godot 4.4+（开发与验证使用 **Godot 4.8-stable**），自 v0.1.9 起渲染器切换为 **Forward+（Vulkan）**。请确保显卡驱动支持 Vulkan（Windows 10/11 需支持 Vulkan 的显卡驱动；远程桌面 / 纯核显旧驱动可能不支持，可改用带 Vulkan 的独立显卡或更新驱动）。地形程序化生成，除 `assets/textures/` 下 6 张甲方提供的 AI 贴图外无需额外资源包。

1. 安装 Godot 4.4 或更高版本（标准版即可，无需 .NET；开发与验证使用 Godot 4.8-stable）。
2. 用 Godot 编辑器打开仓库根目录的 `project.godot`，按 `F5` 运行主场景。
3. 也可以用命令行运行：

   ```bash
   godot --path .
   ```

   首次打开或运行前可先执行 `godot --headless --path . --import` 生成导入缓存。

### 操作

- `W` / `A` / `S` / `D`：相对相机朝向移动角色
- 鼠标移动：转动第三人称视角
- `E`：靠近资源点 2.5m 内采集（屏幕显示「按 E 采集 桂树」等提示，徒手可采全部 7 种物资）
- `1`–`8`：切换快捷栏选中格（保留 `1`–`6` 键位习惯，新增 7/8 格）
- `Tab`：开关 12 格背包
- `Esc`：释放鼠标；鼠标左键：重新捕获鼠标

### 当前场景

`scenes/main.tscn` 为唯一主场景：程序化生成的**青丘原**（512m × 512m，渲染 / 碰撞网格 2.048m、250×250 格、**125,000 三角**（≤ 13 万预算），平滑法线 + 逐顶点色 + 顶点 AO；固定种子 `20261223` 可配置），包含五个地标区：

- **石滩**（东南低处，出生点所在，沙地贴图 + 苔石岩块 + 卵石 + 漂木）
- **青丘草甸**（中部平缓草甸，`grass_meadow` 草甸贴图 + 草叶卡草丛与小花）
- **招摇林**（西北起伏：190 棵视觉树中 76 棵为 **15–25m 高大针叶树**（`bark_conifer` 树皮 + 苔藓 + 12 层轮生松针小卡，叶卡更小更多、外亮内暗并混少量赭黄秋色），另有阔叶 / 伞盖 / 老松 3 种树形同步拉高，叶色 5 阶墨绿 + 少量秋色实例；**1,750 丛蕨类 / 570 丛灌木 / 9,000 丛林下草 / 300 丛蘑菇 / 227 条垂挂藤蔓** + 1,700 处落叶层 / 440 丛枯枝 / 300 处苔藓斑块 / 340 丛路边小蕨 + 168 丛竹海 + 2 棵巨树 + 50 棵金黄可砍桂树；一条踩出来的**林间土路**（`ground_forest` 贴图）穿过林子，路缘混入落叶 / 碎土过渡，路边散布圆润多块苔石，路旁有**青蓝发光矿脉的铜矿露头**（更细的矿脉 / 晶簇 + 减弱点光 + glow））
- **飞瀑潭**（西侧低洼水潭：深度纹理吸收 / 屏幕空间轻微折射 / 菲涅尔天空色 / 太阳高光 / 双层岸边细泡沫 / 瀑布落水口同心涟漪；瀑布崖体 + 圆润苔石群 + 三层细密水丝滚动水帘 / 动态白沫 / 水雾 + 粒子 + 芦苇 + 苔石）
- **青丘山**（西北高地，多峰青蓝山体 + 岩层条带赭石崖壁 + 雪线雪顶 + 平台石坛：三层台基、四向石阶、八根石柱、玉璧、发光符文与火盆）

渲染：**Forward+（Vulkan）**；Environment 开启 **ACES tonemap / SSAO / glow / 体积雾 / 距离雾 / 色彩调整**（v0.1.10 提高环境光与曝光、降低对比 / 暗角 / glow，暗部不再死黑），太阳投影 4 级 PSSM 4096 阴影（shadow opacity 0.70），并叠加 3 盏压淡体积光 SpotLight、4 张柔化断续光柱卡片与 3 处暖色落点补光；4x MSAA + FXAA + Debanding；相机附加低强度远景 DOF（`CameraAttributesPractical`，不改位置 / FOV）；招摇林与瀑布潭各加 1 个低密度 `FogVolume`。地形（草甸 / 林下 / 沙地 / 苔石）按世界空间权重 5 点柔化 + 边界噪声抖动混合 4 张 AI 地表贴图，每张双 / 三尺度采样，解析噪声梯度生成微凹凸法线，土路 / 近水处降低粗糙度做湿感；招摇林土路混入 `ground_forest` 并在路缘混入落叶 / 碎土 / 小石粒。树皮 `bark_conifer`、苔石 `rock_moss`（新增凹凸 / 苔藓 / 近水湿岩）、行者皮革 / 布料 `leather_cloth` 均使用给定 AI 贴图；其余植被图集、层状云带、雾、纸纹、水、瀑布、HUD 图标仍为运行时程序化生成。屏幕空间 `PostFX` 保留在 3D 画面与 HUD 之间（轻纸纹 / 轻微暗角 / 调色 / 轻墨线 / 暗部轻提）。

角色为程序化**行者**（约 8 千三角）：深靛 / 墨绿连帽斗篷 + 赭石 / 棕皮甲 + 朱砂领巾 / 腰带 / 缨穗点缀，头部比例与肩宽 / 腿长更自然，兜帽内脸部有明暗层次；斗篷、皮甲边缘 / 缝线 / 铆钉、胸背绑带、腰带皮囊、护腕、绑腿、皮靴逐层建模；背后长剑含剑鞘金属口、护手、缠皮柄与剑首，右后腰竹篓 / 葫芦保留；木矛保留。`leather_cloth` 贴图局部三平面采样，Shader 含暗部轻提与低强度暖色 Fresnel 边缘光；保留待机呼吸、走路 / 跑步、采集俯身、披风 / 布条 / 矛缨摆动。**HUD**（`InventoryUI` 单一 CanvasLayer）：暖金细双框面板；左上 `行者 Lv.1` + 实时坐标；右上圆形小地图（手绘感地形俯视烘焙：林冠 / 草甸 / 石滩 / 水 / 路色块 + 山体明暗 + 等高线 + 树点，双层金环 + 四向刻度 + 指针，顶部标牌 `青丘原 · HH:MM` 实时时间）；左下生命 / 体力 / 饥饿 / 水分四条（渐变填充 + 细描边 + 底座高光 + 图标徽章；生命读取 `Player.health`，其余静态占位）；底部居中 8 格快捷栏（7 种物资图标重绘 + 数量胶囊 + 数字键 + 标题栏，`HudIcon` 另备斧 / 镐 / 矛 / 剑字形接口，未作为已拥有物品显示）；右下目标文字；`Tab` 开关 12 格背包（图标裁剪在格内）；交互提示与采集飘字保留。

青丘原上保留 240 个可采集资源点（招摇林：50 棵金黄可砍桂树 + 10 处铜矿露头；草甸 / 石滩：40 个石块、80 丛葛麻草丛、40 株祝余、20 处燧石），位置、数量与采集数值逐点不变；出生点附近有石块、葛麻与祝余可见可采；采集产出直接进入 8 格快捷栏 + 12 格背包，采空后资源点消失且不重生。合成 / 工具 / 建造后续单独开单，详见 [docs/gathering.md](docs/gathering.md)；美术实现、性能与限制见 [docs/art.md](docs/art.md)。

![招摇林英雄区（更小的层叠叶卡 + 落叶土路 + 圆润苔石 / 铜矿露头 + 柔化晨光 + 新行者 + 新 HUD · v0.1.10）](docs/screenshots/art-after-forest-hero-v0.1.10.png)

![出生点视角（压暗沙色 + 更密的细草 + 层叠远山 + 新 HUD · v0.1.10）](docs/screenshots/art-after-spawn-v0.1.10.png)

![青丘草甸（细密草叶 + 黄绿 / 金黄草带 + 双尺度地表 + 新 HUD · v0.1.10）](docs/screenshots/art-after-meadow-v0.1.10.png)

![飞瀑潭（深度 / 折射 / 太阳高光水色 + 圆润苔石 + 新 HUD · v0.1.10）](docs/screenshots/art-after-pond-v0.1.10.png)

![飞瀑近景（细密水丝 + 落水水雾 + 圆润苔石崖肩 · v0.1.10）](docs/screenshots/art-after-waterfall-v0.1.10.png)

![青丘山远景（四圈层叠远山 + 层状云带 + 雾体积 + 青丘林冠 · v0.1.10）](docs/screenshots/art-after-mountain-v0.1.10.png)

![行者近景（正面：深靛兜帽斗篷 / 赭石皮甲 / 朱砂点缀 / 缝线与绑带）](docs/screenshots/art-after-character-front-v0.1.10.png)

![行者近景（背面：斗篷 / 长剑与金属鞘口 / 竹篓 / 木矛）](docs/screenshots/art-after-character-back-v0.1.10.png)

![HUD 全图（金框面板 / 渐变状态条 / 重绘图标 / 罗盘小地图 + 青丘原时间标牌 / 目标 / 交互提示 · v0.1.10）](docs/screenshots/art-after-hud-v0.1.10.png)

### 目录

- `project.godot`：Godot 工程配置、Forward+ / Vulkan / MSAA 设置与输入映射（含 `toggle_backpack`）
- `scenes/main.tscn`：主场景（Forward+ Environment、晨光太阳、Terrain、Player、参照物、PostFX、HUD、Gathering）
- `scenes/player.tscn`：行者与第三人称相机（碰撞胶囊位置不变）
- `scripts/player.gd`：角色移动与视角控制，外加最小动画驱动与满值 `health/max_health`
- `scripts/visuals/`：程序化贴图（`procedural_textures.gd`）、AI 贴图加载（`ai_textures.gd`）、行者形象与节点动画（`player_visual.gd`、`character.gdshader`）、苔石材质（`rock_material.gd`、`rock.gdshader`）、发光矿脉材质（`glow_material.gd`、`glow.gdshader`）、晨光光柱（`sunbeam.gdshader`）、叶卡植被与树皮 / 苔藓（`foliage_visuals.gd`、`foliage.gdshader`、`grass_wind.gdshader`、`cloud.gdshader`），地形 / 远山 / 天空 / 雾 / 瀑布 / 白沫 / 水面 Shader，后处理（`postfx.gd`、`postfx.gdshader`）
- `scripts/terrain/terrain_generator.gd`：青丘原高度函数、噪声、加密平滑地形网格（125,000 三角）与碰撞面、顶点 AO、色带
- `scripts/terrain/terrain_splat.gd`：地形贴图混合权重与招摇林土路遮罩烘焙（512×512 俯视）
- `scripts/terrain/qingqiu_terrain.gd`：地形节点（碰撞、水面 / 三层瀑布 + 粒子、山顶祭坛、远山雾化与柔边云海 / 雾、高针叶林 / 竹海 / 巨树 / 蕨 / 灌木 / 蘑菇 / 藤蔓、草叶卡 / 野花、土路苔石 / 铜矿露头、晨光光柱与落点补光、岸边岩石 / 芦苇 / 卵石 / 漂木、边界与出生点）
- `scripts/items/item_database.gd`：7 种物品定义（id、中文名、缩写、堆叠上限、颜色）
- `scripts/inventory/inventory.gd`：20 格背包 / 快捷栏数据（8 快捷栏 + 12 背包）与自动堆叠
- `scripts/inventory/inventory_ui.gd`：新 HUD（等级 / 坐标 / 小地图 / 四条状态 / 8 格快捷栏 / 目标 / Tab 背包 / 交互提示 / 飘字），见 `scripts/ui/`
- `scripts/ui/`：小地图 Shader 与地形俯视烘焙（`minimap.gdshader`、`minimap_baker.gd`）、HUD 条（`hud_bars.gd`）、程序化物资图标（`hud_icon.gd`）
- `scripts/gathering/gathering_system.gd`、`gatherable.gd`、`resource_types.gd`、`resource_visuals.gd`、`low_poly_builder.gd`：资源点生成、采集交互、产出配置、低模模型与铜矿发光矿脉 / 点光
- `assets/textures/`：本轮唯一外部素材——甲方提供的 6 张 AI 生成贴图（`bark_conifer` / `ground_forest` / `rock_moss` / `leather_cloth` / `grass_meadow` / `ground_sand`，1024×1024，无版权问题）
- `docs/terrain.md`：地形生成参数、种子、五地标坐标与验证说明
- `docs/art.md`：v0.1.10 画面细节打磨说明（渲染增强 / 贴图与材质 / 植被 / 地形 / 水瀑 / 云山 / 行者 / HUD / 性能 / 限制 / Before & After）
- `docs/gathering.md`：物品 / 资源点清单、坐标、数量、每次产出与验证截图
- `export_presets.cfg`：Windows 桌面导出预设（单文件内嵌 PCK；导出沿用工程的 Forward+ / Vulkan 渲染器）
- `scripts/export-windows.sh`：按当前 `VERSION` 导出 Windows 构建包的可复现脚本
- `docs/releases/`：版本交付说明模板与各版本交付说明

### 当前范围

风格验证版当前包含程序化青丘原地形（五地标区、碰撞、水面）、Forward+ 晨光 / 体积雾 / 光柱 / SSAO / glow / ACES 的新美术体系（地表 / 树皮 / 苔石 / 皮革贴图 + 程序化细节、15–25m 高大针叶密林、林下蕨 / 灌木 / 草 / 蘑菇 / 藤蔓、招摇林土路与发光铜矿露头、苔石崖壁 / 石滩 / 潭边、行者连帽斗篷 + 皮甲 + 背后长剑、完整 HUD 与小地图）、可操作角色，以及徒手采集 7 种物资 + 8 格快捷栏 / 12 格背包基础；合成、工具、装备、建造、战斗、怪物、Boss、存档、联机、完整生存数值与多 biome 后续单独开单。除给定 6 张 AI 贴图外，本阶段不使用外部美术 / 音频资源包；Windows 导出需支持 Vulkan 的显卡。

![HUD 背包面板（Tab 开关，12 格，v0.1.10）](docs/screenshots/art-after-hud-backpack-v0.1.10.png)
