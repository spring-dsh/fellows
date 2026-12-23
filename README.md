# Fellows

多人协作开发项目。由 super agent（二春）承接开发，飞书群内多人分派任务。

## 查看最新版本

当前最新版本为 **v0.1.7-build1**（场景与人物终极打磨：远景群山 / 云海薄雾 / 流动瀑布 / 完整石坛 / 竹林巨树 / 行者精修）。美术实现、色板、性能数据与 Before / After 验证截图见 [docs/art.md](docs/art.md)；玩法、物品与资源点清单见 [docs/gathering.md](docs/gathering.md)。

- 群成员：按下方「运行方式」启动体验；版本交付说明由调度台在合并后补充。
- 调度台：每次合并后按 [版本交付说明模板](docs/releases/README.md) 新增当前版本说明、更新本入口与版本索引，即可直接转群。

## 协作方式

- 在飞书群里 **各自发新消息** @二春 派活，不要互相回复（回复会并进同一个话题 = 同一个任务）
- 一个任务 = 一个话题 = 一张工单 = 一个独立 worktree
- 分工按**文件/模块**切分，避免两人改同一批文件

## 版本号

`v<大>.<小>.<零星>-build<N>`，规则同至管家 Android 项目。

## 运行方式（Godot 4）

工程使用 Godot 4（GL Compatibility 渲染器，地形程序化生成，无需额外资源包）。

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
- `1`–`6`：切换快捷栏选中格
- `Esc`：释放鼠标；鼠标左键：重新捕获鼠标

### 当前场景

`scenes/main.tscn` 为唯一主场景：程序化生成的**青丘原低模地形**（512m × 512m、4m 网格、32768 三角、平面着色 + 降饱和青绿山水顶点色、固定种子 `20261223` 可配置），包含五个地标区：

- **石滩**（东南低处，出生点所在，浅赭 / 亮沙三角面 + 低模岩块 + 卵石 + 漂木）
- **青丘草甸**（中部平缓石绿草地，浅绿 / 黄绿 / 赭黄色带 + 7250 簇草丛与 480 株小花）
- **招摇林**（西北起伏 + 190 棵 4 种树形低模树 + 168 丛竹海 + 2 棵巨树 + 620 丛蕨类 / 310 丛灌木，另有 50 棵金黄可砍桂树）
- **飞瀑潭**（西侧低洼水潭 + 流动水色水面 + 低模瀑布崖体 / 双层滚动水帘 / 动态白沫 / 水雾 + 190 丛芦苇与潭边岩石）
- **青丘山**（西北高地，多峰青蓝山体 + 岩层条带赭石崖壁 + 雪线雪顶 + 平台石坛：三层台基、四向石阶、八根石柱、玉璧、发光符文与火盆）

地图边界外另有 3 圈低模远山剪影，山腰 / 林间 / 水潭上方铺 8 层半透明流动雾面与 58 个低模云团；天空为程序化青蓝渐变 + 卷云，清晨暖阳配冷色环境光与淡雾。地形带 `ConcavePolygonShape3D` 碰撞与地图边界，出生点保证站在地面上；保留 1 个参照柱与 1 个参照箱、可移动角色（`scenes/player.tscn`，第三人称相机沿用原位置与手感）。角色为程序化低模**行者**：更修长的比例、编织斗笠、分层皮甲、护腕绑腿、背竹篓、手持木矛、朱砂披风与腰带垂布，带待机呼吸、走路膝盖弯曲与重心起伏、跑步节奏、采集俯身、布条 / 披风 / 矛缨摆动的程序化动画（无骨骼蒙皮）。渲染器仍为 GL Compatibility。

青丘原上保留 240 个可采集资源点（招摇林：50 棵可砍桂树 + 10 处铜矿露头；草甸 / 石滩：40 个石块、80 丛葛麻草丛、40 株祝余、20 处燧石），出生点附近有石块、葛麻与祝余可见可采；采集产出直接进入 12 格背包 + 6 格快捷栏，采空后资源点消失且不重生。合成 / 工具 / 建造后续单独开单，详见 [docs/gathering.md](docs/gathering.md)；美术实现、色板、性能与占位见 [docs/art.md](docs/art.md)。

![出生点视角（青丘原低模水墨）](docs/screenshots/art-after-spawn-v0.1.7.png)

![青丘草甸与招摇林（青丘原低模水墨）](docs/screenshots/art-after-meadow-v0.1.7.png)

![招摇林（竹海 + 巨树 + 金黄可砍桂树）](docs/screenshots/art-after-forest-v0.1.7.png)

![飞瀑潭（流动瀑布 + 水雾 + 芦苇）](docs/screenshots/art-after-pond-v0.1.7.png)

![青丘山祭坛（石阶 / 石柱 / 玉璧 / 发光符文）](docs/screenshots/art-after-altar-v0.1.7.png)

![行者近景（背面：斗笠 / 竹篓 / 披风 / 木矛）](docs/screenshots/art-after-character-back-v0.1.7.png)

### 目录

- `project.godot`：Godot 工程配置与输入映射
- `scenes/main.tscn`：主场景（青丘原地形、水面与地标、参照物、行者、程序化天空 / 光照与雾、界面提示）
- `scenes/player.tscn`：行者与第三人称相机（碰撞胶囊位置不变）
- `scripts/player.gd`：角色移动与视角控制，外加最小动画驱动（速度 / 采集状态传给 `Visual`）
- `scripts/visuals/`：行者程序化低模形象与节点动画（`player_visual.gd`）、4 种树 / 竹 / 巨树 / 蕨 / 灌木 / 芦苇 / 卵石 / 云团 / 草 / 花网格与材质（`foliage_visuals.gd`、`foliage.gdshader`、`grass_wind.gdshader`），以及天空 / 雾 / 瀑布 / 白沫 / 水面 Shader（`sky.gdshader`、`mist.gdshader`、`waterfall.gdshader`、`water_foam.gdshader`、`water.gdshader`）
- `scripts/terrain/terrain_generator.gd`：青丘原高度函数、噪声、低模地形网格与碰撞面生成、多峰 / 雪线 / 草甸色带 / 青绿山水色板
- `scripts/terrain/qingqiu_terrain.gd`：地形节点（碰撞、水面、瀑布、山顶祭坛、远山与云海 / 雾、4 种树形 / 竹海 / 巨树 / 林下植被、草丛 / 野花、岸边岩石 / 芦苇 / 卵石 / 漂木、边界与出生点）
- `scripts/items/item_database.gd`：7 种物品定义（id、中文名、缩写、堆叠上限、占位色块）
- `scripts/inventory/inventory.gd`：18 格背包 / 快捷栏数据与自动堆叠
- `scripts/inventory/inventory_ui.gd`：快捷栏、背包、交互提示与入包飘字 HUD
- `scripts/gathering/gathering_system.gd`、`gatherable.gd`、`resource_types.gd`、`resource_visuals.gd`、`low_poly_builder.gd`：资源点生成、采集交互、产出配置与低模占位模型
- `docs/terrain.md`：地形生成参数、种子、五地标坐标与验证说明
- `docs/art.md`：低模水墨美术完善说明（氛围 / 远景 / 地形 / 瀑布 / 祭坛 / 植被 / 行者、色板、性能数据、占位与验证）
- `docs/gathering.md`：物品 / 资源点清单、坐标、数量、每次产出与验证截图
- `export_presets.cfg`：Windows 桌面导出预设（单文件内嵌 PCK）
- `scripts/export-windows.sh`：按当前 `VERSION` 导出 Windows 构建包的可复现脚本
- `docs/releases/`：版本交付说明模板与各版本交付说明

### 当前范围

垂直切片当前包含程序化青丘原低模地形（五地标区、碰撞、水面）、低模水墨美术（行者、青绿山水配色、多峰雪顶、远山云海与云雾、流动瀑布、完整石坛、4 种树形 / 竹海 / 巨树 / 林下植被、天空与清晨光照）、可操作角色，以及徒手采集 7 种物资 + 12 格背包 / 6 格快捷栏基础；合成、工具、装备、建造、战斗、怪物、Boss、存档、联机、生存数值与多 biome 后续单独开单，本阶段不使用外部美术/音频资源包。

![采集动作（按 E 采集时行者俯身伸手）](docs/screenshots/art-after-gather-v0.1.7.png)
