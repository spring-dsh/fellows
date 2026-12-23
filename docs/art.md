# 青丘原低模水墨美术：v0.1.8 质感优化（程序化贴图 / 描边 / 后处理）

本轮（v0.1.8）针对「地形 4m 大三角色块、草像尖刺、树是纯锥、瀑布面片、人物方块、无纸本水墨质感」做**质感与细节**专项：把 v0.1.7 的低模水墨从「顶点色白模感」推进到「成品感」。

仍然**不引入任何外部美术 / 音频资源包**；所有贴图在运行时由 GDScript 程序化生成（`ImageTexture`，尺寸均 ≤ 512×512），配合手写 Shader、屏幕空间后处理、重建网格 / 叶卡化植被。渲染器保持 **GL Compatibility**。

## 文件与入口

| 文件 | 作用 |
| --- | --- |
| `scripts/visuals/procedural_textures.gd`（新） | 运行时程序化贴图：512×256 植被图集（阔叶 / 松针 / 竹叶 / 草叶 / 蕨叶 / 高草 / 阔叶B / 草叶B，4×2 个 128×128 象限）、柔边云团 128×128、径向雾片 128×128、粒子柔边 64×64、纸纹 256×256；全部缓存复用 |
| `scripts/visuals/terrain.gdshader`（新） | 地形材质：顶点色 + 世界空间多尺度 fbm 水墨斑驳 / 青绿-黄绿-赭黄设色晕染 + 纸纹颗粒 + 顶点 AO |
| `scripts/visuals/foliage.gdshader`、`grass_wind.gdshader` | 植被材质：叶卡图集（alpha scissor）+ 顶点色 alpha 标记（实体 / 卡片）+ 实例明暗冷暖微差 + 轻风摆动 |
| `scripts/visuals/cloud.gdshader`（新） | 柔边云团卡片：径向云团贴图 + 顶点色顶亮底蓝灰渐变 + 半透明不写深度 |
| `scripts/visuals/distant_mountain.gdshader`（新） | 远山剪影：按距离 / 高度融入天际线雾色，压低切面明暗差（青蓝渐变 + 纸纹） |
| `scripts/visuals/water.gdshader` | 潭面：流动噪声法线 / 高光 + 菲涅尔色变 + 由地形高度烘焙的岸边泡沫 / 水深 mask + 浅青→深青 |
| `scripts/visuals/waterfall.gdshader` | 瀑布水帘：沿 Y 轴流动的成缕水束（三层差速）+ 曲线水帘几何 |
| `scripts/visuals/mist.gdshader` | 雾片：世界坐标 fbm 流动云絮 × 程序化径向柔边贴图 |
| `scripts/visuals/character.gdshader`（新） | 行者：布料 / 皮革细噪声 + 纸纹 + 掠射边缘墨线 + 暖色轮廓光 |
| `scripts/visuals/postfx.gdshader`、`postfx.gd`（新） | 屏幕空间后处理：青绿偏冷 / 高光偏暖调色、轻微纸纹、暗角、可选墨线边缘（放在 CanvasLayer(-1)，只作用于 3D 场景，不叠加 HUD） |
| `scripts/terrain/terrain_generator.gd` | 加密渲染 / 碰撞网格（2.048m、250×250 格、125000 三角）、平滑法线、逐顶点色与顶点 AO；旧 4m 高度网格仅用于布局判定，保证资源 / 树位置不变 |
| `scripts/terrain/qingqiu_terrain.gd` | 水潭 mask 烘焙、三层曲线瀑布 + 水花 / 水雾粒子、柔边云团（72 + 52）、8 层雾片径向柔边、远山雾化材质、物体贴地改用加密表面高度 |
| `scripts/visuals/foliage_visuals.gd` | 树冠 / 竹 / 巨树 / 蕨 / 灌木 / 草 / 芦苇全部改叶卡；云团改柔边卡片；树保留 4 种、桂树保持金黄 |
| `scripts/visuals/player_visual.gd` | 行者圆润化重建：椭球头 / 手 / 肩 / 靴、16 边编织斗笠、布料网格披风、缝线与铆钉 |
| `scripts/gathering/low_poly_builder.gd` | 增加 UV 数组、带 UV 的三角 / 四边面与拟光滑法线椭球构建 |
| `scripts/gathering/resource_visuals.gd`、`gatherable.gd`、`gathering_system.gd` | 可砍桂树复用叶卡 Shader 与叶卡网格；葛麻 / 祝余改草叶 / 阔叶卡片；资源点 Y 贴合加密地形表面（X/Z 不变） |
| `scenes/main.tscn` | 新增 `PostFX` 节点；天空地平线 / 雾色略偏青；其余灯光、相机、碰撞、玩家场景参数不变 |
| `VERSION` | `v0.1.8-build1` |

## 1. 程序化贴图（无外部资源包）

全部由 `ProceduralTextures` 在启动时生成并静态缓存，首次生成实测约 **529 ms**（含 mipmap），后续复用：

| 贴图 | 尺寸 | 内容 |
| --- | --- | --- |
| 植被图集 `atlas` | 512×256（4×2 象限，每格 128×128） | 阔叶簇、松针扇面、竹叶、细密草叶、蕨叶羽片、高草、阔叶 B、草叶 B；白色系叶面 + 叶脉 / 明暗，供顶点色染色 |
| 云团 `cloud` | 128×128 | 多高斯团 + fbm 不规则云絮，径向柔边 alpha |
| 雾片 `mist` | 128×128 | 径向渐变 + 轻微不规则边缘 alpha |
| 粒子 `particle` | 64×64 | 径向柔边水雾 / 水花点 |
| 纸纹 `paper` | 256×256 | 纸浆云斑 + 中尺度颗粒 + 细纤维，供地形 / 远山 / 行者 / 后处理采样 |

## 2. 地形质感

### 网格加密与平滑着色

- **渲染 / 碰撞网格**：2.048m 间距、250×250 格、251×251 共享顶点，**125,000 三角（≤ 13 万预算）**；`ConcavePolygonShape3D` 碰撞面与渲染网格一致（125,000 面）。
- **平滑法线 + 逐顶点色**：不再逐三角面独立顶点 / 逐面随机明暗，轮廓更顺滑，消除了 4m 大三角色块；海量顶点色按高度 / 坡度 / 区域混色。
- **顶点 AO**：按 4m 邻域平均高度计算凹地 / 沟壑遮蔽并叠加坡度遮蔽，存入顶点色 alpha（`0.52–1.06`），地形 Shader 写入 `AO` / `AO_LIGHT_AFFECT`，山脚、谷地、崖壁更暗更有体积。
- **布局确定性保留**：旧 4m 高度网格 `heights` / `ground_height()` 仍用于 240 资源点与 190 视觉树 / 50 桂树 / 草丛 / 花的落点判定，X/Z 位置与 v0.1.7 逐点一致；最终物体的 Y 改用 `surface_height()` 贴合新表面（最大贴地误差 < 0.01m）。出生点 Y 与碰撞均使用新表面。

### 地形 Shader（`terrain.gdshader`）

- 顶点色仍承载青绿山水色板：草甸石绿→黄绿→赭黄、林下深绿 / 透光绿、山体青蓝→雪白、崖壁赭石岩层条带、石滩浅赭 / 亮沙、水边浅沙→浅青→深青水底。
- Shader 叠三层世界空间噪声：大尺度 fbm 设色晕染（青绿 ↔ 黄绿）、中尺度黄绿 / 赭黄斑块与墨晕暗斑、高频纸纹颗粒（三种尺度采样 `paper_tex`）；避免出现纯色三角面。
- 粗糙度 0.98、高光关闭，去塑料感。

## 3. 植被质感

### 树（190 棵，位置 / 数量不变）

树冠全部改为**十字交叉叶卡 + 深色团簇核心**（叶卡使用程序化图集 + alpha scissor）：

| 节点 | 形态 | 数量 | 单棵三角（v0.1.8） |
| --- | --- | --- | --- |
| `ForestTrees` | 针叶树：6–7 层松针叶卡 + 深色小核心 | 76 | 154 |
| `ForestTreesClusters` | 阔叶团簇：7 个叶卡团簇 + 团簇核心 | 38 | 176 |
| `ForestTreesUmbrella` | 伞盖古木：高干 + 6 层平展 / 竖直叶卡 | 38 | 208 |
| `ForestTreesPines` | 虬枝老松：弯干 + 6 组平顶松针叶卡 | 38 | 234 |
| `GiantTreeA/B` | 巨树：板根 / 侧枝 + 11 组巨型叶卡团簇 | 2 | — |
| 可砍桂树 | 金黄叶卡 + 深色核心 + 橙红桂果（椭球果） | 50 | 740 |

- 树叶色板保持降饱和青绿 / 墨绿，叶卡在 Shader 中叠实例明暗 / 冷暖微差与轻微风摆。
- 保留 4 种树形分配（`idx % 5`）与 190 个实例 X/Z 位置；50 棵桂树仍一眼金黄可区分。

### 草（叶卡化 + 加密）

- 草丛改为 **3 张交叉草叶卡片**（程序化草叶贴图，18–26 根细叶一簇，更细 / 更矮 / 更密），替代原几何尖刺：
  - `MeadowGrass` 15,500 簇（草甸）
  - `MeadowGrassNear` 8,500 簇（出生点 38m 半径内近景黄绿草）
  - `ForestGrass` 5,500 簇（林下深绿草）
  - 合计 **29,500 簇**，每簇 6 三角（草地三角 177,000），单簇宽 0.74–0.86m、高 0.36–0.43m。
- 草色提高明度并保持根深梢浅渐变；`grass_wind.gdshader` 按世界位置摆风、实例冷暖微差与随高度偏暖。
- 保留 480 株小花（4 色各 120，`WildflowersWhite/Yellow/Blue/Cinnabar`），几何花朵保持实体（顶点色 alpha=0）。

### 竹 / 蕨 / 灌木 / 水边

- `BambooGrove` 168 丛：竹竿 5 边 + 竹节 + 顶部 / 中段竹叶卡片（278 三角 / 丛）。
- `ForestFerns` 620 丛：7 片蕨叶羽片卡片围成莲座（18 三角 / 丛），替代几何条片。
- `ForestShrubs` 310 丛：低矮团簇核心 + 阔叶卡片 + 秋叶点缀（86 三角 / 丛）。
- `PondReeds` 190 丛：细茎 + 蒲棒 + 3 张高草卡片（74 三角 / 丛）。
- 资源点：葛麻改高挑草叶卡片（52 三角）、祝余改低矮叶卡草丛 + 淡金花穗（230 三角），不再出现荧光尖锥；石块 / 燧石 / 铜矿仍为低模石块模型。

## 4. 水与瀑布

### 水潭（`water.gdshader`）

- 128×128 水面 mask（`_build_water_mask`，按地形表面高度烘焙）：R = 紧贴水线的岸边泡沫带，G = 水深；由水面 Shader 采样。
- 流动噪声法线（三层 fbm 高度场差分生成法线并写回 `NORMAL`）+ 亮纹 / 方向高光 + 菲涅尔色变（掠射角偏向天空色并提高不透明度）。
- 浅青 `(0.22,0.47,0.46)` → 深青 `(0.05,0.22,0.29)`；岸边淡白泡沫随流动噪声出现；不做镜面反射 / 折射；水面高度仍为 `WATER_LEVEL = 3.0`。

### 瀑布

- 水帘改为**三层曲线水帘**：`WaterfallBack`（半宽 2.35m、12 段、慢速暗色）、`Waterfall` 主帘（3.05m、12 段）、`WaterfallFront` 前层亮帘（1.75m、12 段、差速），X 方向中段按 `sin(t·π)` 鼓出，不再是大三角透明面片。
- `waterfall.gdshader` 叠三组不同尺度流动条纹 + 正弦水束 + 底部白化 + 顶部入水口提亮；白沫平面 `WaterfallFoam` 继续环形扩散。
- 新增 **CPUParticles3D**：`WaterfallSpray`（96 粒水花，向上喷溅 + 重力回落，程序化柔边贴图）、`WaterfallMistParticles`（38 粒缓慢升腾水雾）；保留 `WaterfallMist` 雾面。

## 5. 云与雾

- **柔边云团卡片**（`cloud.gdshader` + 程序化云团 alpha 贴图）：每个云团 3 张竖直交叉卡 + 1 张水平卡（8 三角），不再是低模双锥团块：
  - `CloudSea` 72 个：外围云海（半径 300–560m，双层，y 4–35m，尺寸 16–28 倍）；
  - `MountainClouds` 52 个：青丘山腰 4 层云带（半径 28–86m，y 31–53m，尺寸 13–23 倍）。
- **8 层半透明雾面**：`MountainMistLow/Mid/High`、`ForestMistLow/High`、`PondMistLow/High`、`WaterfallMist`；Shader 用 3 层 fbm 流动云絮 × 程序化径向柔边贴图，山腰雾密度提升到 0.40–0.56，边缘柔和不糊屏。
- **远山剪影**（`distant_mountain.gdshader`）：3 圈低模远山（约 3,336 三角）保持 3 层纵深与雪顶，切面明暗差压低 62% 并转成青蓝剪影，按相机距离 + 山脚高度混入天际线雾色（`haze_low` 青灰 → `haze_high` 青蓝），不再像一排灰色晶体。
- 天空 / 环境雾色略偏青绿：地平线 `(0.70,0.82,0.84)`、雾色 `(0.66,0.79,0.84)`。

## 6. 人物质感（行者）

- **几何重建**：17 个 `MeshInstance3D`、**4,265 三角**（v0.1.7 约 1,591）：
  - 头部 / 下颌 / 鼻 / 耳 / 手 / 肩 / 靴面 / 果实用 `LowPolyBuilder.add_ellipsoid` 平滑椭球，圆润不再方块；
  - 躯干与四肢改 8 边左右收分圆柱；胸甲前片压扁椭球圆角 + 浅色甲片边缘 + 缝线短线 + 竹色铆钉；肩甲圆润肩头 + 双层叠片 + 缝线；
  - 斗笠改 **16 边宽檐 + 三段编织锥面**（竹青 / 竹黄逐段交错，形成编织格纹）+ 三道竹箍 + 16 条放射帽骨 + 顶结朱砂饰；
  - 披风 / 腰带垂布改带布褶起伏的细分布料网格（逐顶点渐变 + 波浪褶皱）；竹篓 / 葫芦 / 矛杆等提边数。
- **风格化 Shader**（`character.gdshader`）：局部空间布料 / 皮革细噪声 + 编织细纹、纸纹颗粒、掠射边缘墨线（暗化轮廓）、暖色轮廓光（`RIM` + 菲涅尔微自发光）。
- 节点层级与动画枢轴不变，原有动作全部保留：待机呼吸、走路膝盖弯曲 / 重心起伏、跑步、采集俯身、披风 / 腰带 / 矛缨 / 帽缨摆动。

## 7. 后处理（`PostFX`）

`scenes/main.tscn` 新增 `PostFX`（`CanvasLayer layer = -1`，位于 3D 场景之上、HUD 之下；`ColorRect` 全屏 + `postfx.gdshader`）：

- **调色**：阴影偏冷青、高光偏暖，轻微降饱和、对比 +2%、亮度 +3.5%；
- **纸纹**：两层 `paper_tex` 叠乘（强度 ±5.5%），并带极轻高光暖色；
- **暗角**：柔和径向压暗 14%；
- **墨线边缘**：屏幕空间亮度梯度（±1.4 texel），中高亮轮廓适度压暗 14%，只压亮部轮廓；
- 屏幕读取通过 `hint_screen_texture`，GL Compatibility 可用；不叠加到 HUD（HUD 仍清晰）。

## 8. 性能数据

测试环境：Linux，Godot 4.8-stable 标准版，GL Compatibility，Xvfb + Mesa llvmpipe 软件 OpenGL（`--disable-vsync`），1280×720；**非真实显卡**。

### 生成耗时与贴图

| 项目 | 实测 |
| --- | --- |
| 地形生成器初始化（4m 布局网格 129×129 + 2.048m 渲染网格 251×251，纯高度） | ≈ 138 ms |
| 地形渲染网格构建（63,001 顶点平滑法线 / 顶点色 / AO + 索引） | ≈ 318 ms |
| 地形碰撞面构建（125,000 面） | ≈ 31 ms |
| 程序化贴图首次生成（图集 + 云 + 雾 + 纸纹，含 mipmap，一次缓存） | ≈ 529 ms |
| 主场景构建（`add_child(main)`，含地形 / 碰撞 / 远山 / 云雾 / 植被 / 祭坛 / 瀑布 / 角色 / 240 资源 / 后处理） | ≈ 1,178 ms（软件渲染环境，含贴图首次生成） |

### 场景三角与实例

| 项目 | 实例数 | 单实例三角 | 合计三角 |
| --- | --- | --- | --- |
| 地形 `TerrainMesh`（2.048m 平滑网格） | 1 | 125,000 | 125,000 |
| 针叶树 `ForestTrees` | 76 | 154 | 11,704 |
| 阔叶树 `ForestTreesClusters` | 38 | 176 | 6,688 |
| 伞盖古木 `ForestTreesUmbrella` | 38 | 208 | 7,904 |
| 虬枝老松 `ForestTreesPines` | 38 | 234 | 8,892 |
| 可砍桂树（50 棵，含叶卡 / 果实） | 50 | 740 | 37,000 |
| 竹海 `BambooGrove`（叶卡） | 168 | 278 | 46,704 |
| 林下蕨类 `ForestFerns`（蕨叶卡） | 620 | 18 | 11,160 |
| 灌木 `ForestShrubs`（团簇 + 阔叶卡） | 310 | 86 | 26,660 |
| 草甸草丛 `MeadowGrass`（草叶卡） | 15,500 | 6 | 93,000 |
| 近景草丛 `MeadowGrassNear`（草叶卡） | 8,500 | 6 | 51,000 |
| 林下草丛 `ForestGrass`（草叶卡） | 5,500 | 6 | 33,000 |
| 小花 4 个 MultiMesh | 480 | 28 | 13,440 |
| 芦苇 `PondReeds`（含草卡） | 190 | 74 | 14,060 |
| 柔边云团 `CloudSea` / `MountainClouds` | 72 / 52 | 8 | 576 / 416 |
| 远山 `DistantMountains` | 1 | 3,336 | 3,336 |
| 行者（17 个网格部件） | 17 | — | 4,265 |
| 其余资源点 / 岩石 / 漂木 / 祭坛 / 雾面等 | — | — | 其余 |

主要可计数内容合计约 **51.5 万三角**（`metrics.gd` 遍历全部 MeshInstance3D 与 MultiMesh 估算 **519,851 三角 / 301 个网格实例**，含 240 资源点、祭坛、岩石、参照物等）。地形本身 **125,000 三角**（≤ 13 万预算）。MultiMesh 节点共 18 个（树 4、竹 1、蕨 1、灌木 1、草 3、花 4、芦苇 1、卵石 1、云 2）。

运行时渲染统计（1280×720）：**draw calls 411、primitives 1,153,436（含阴影通道与全部场景物体）、objects 517**。相比 v0.1.7（407 / 576,036 / 513）：draw calls 基本持平，primitive 增加主要来自加密地形（+9.2 万）、草叶卡加密（+约 9 万）与叶卡树冠 / 桂树。

### 帧率

| 项目 | 实测 |
| --- | --- |
| 1280×720 llvmpipe 软件渲染平均帧率 | ≈ 4.9 fps（约 204 ms/帧） |
| 1080p 真实中端显卡 60fps | **未在本环境实测**（本机无硬件 GPU，见已知限制） |

结论：GL Compatibility、贴图 ≤512、单一地形网格 12.5 万三角（≤13 万），场景约 52 万三角、411 draw calls，草 / 树 / 竹 / 蕨 / 灌木 / 花 / 芦苇 / 卵石 / 云全部 MultiMesh 实例化。软件渲染帧率低于 v0.1.7（约 6.3fps），主要来自加密地形与更密的草叶卡；中端显卡 1080p 目标 60fps 需验收方在真实 GPU 上确认。

## 9. 不变项与兼容性验证

已通过自动化校验 **110 项全部通过**（`verify.gd`，Xvfb + GL Compatibility 渲染运行）：

- **场景 / 手感不变**：碰撞胶囊半径 0.4 / 高 1.8 / 偏移 (0,0.9,0)，第三人称相机 `CameraPivot (0,1.4,0)`、`Camera3D (0,0.6,5)` / 旋转 `(-0.20944,0,0)` / FOV 70 全部保持；WASD 位移 > 2m；走路腿摆 / 膝盖弯曲 / 摆臂 / 待机呼吸 / 采集俯身 / 披风摆动均正常；鼠标 `apply_look` 正常。
- **地形不变量**：seed `20261223`、水面高度 3.0、五地标中心 X/Z、出生点 X/Z (100,110)、青丘山平台 80.0m 不变；地形 125,000 三角（平滑法线、63,001 顶点、375,000 索引、顶点 AO alpha 0.52–1.06）；碰撞面 125,000。
- **布局逐点不变**：240 个资源点（桂树 50 / 铜矿 10 / 石块 40 / 葛麻 80 / 祝余 40 / 燧石 20）、190 个视觉树点与 v0.1.7 基准布局（`v017_layout.json`）**X/Z 逐点一致**；全部资源按 `surface_height` 贴地（最大误差 < 0.01m）、无低于水面；190 棵树 Y 贴合加密表面（最大误差 < 0.02m）。
- **功能**：`E` 键采集石块入包 ×3；1–6 快捷栏切换全部正常；瀑布相隔 14 帧截图平均像素差 > 0.004（水帘 / 粒子持续流动）。
- **新美术节点**：植被 / 草 / 花 / 树 / 竹 / 蕨 / 灌木 / 芦苇 / 2 巨树计数正确；程序化图集 512×256、云 / 雾 / 纸纹均 ≤512；水潭 Shader 持有 mask 贴图；瀑布 Back / 主帘 / Front / 白沫 / 雾面 + 2 个 CPUParticles3D 齐全；云团 72 / 52 使用云 Shader；8 层雾片均持径向柔边贴图；远山使用雾化 Shader；PostFX 与纸纹贴图生效；行者使用风格化 Shader 且 4,265 三角；渲染器保持 `gl_compatibility`。
- **导入 / 运行**：`godot --headless --path . --import` 退出码 0、无脚本 / 资源 / Shader 错误；`godot --headless --path . --quit-after 30` 退出码 0。

### 验证命令

```bash
godot --headless --path . --import
godot --headless --path . --quit-after 30
godot --path .        # 窗口运行主场景
```

带渲染校验（本环境）：`Xvfb :99 -screen 0 1280x720x24` + `DISPLAY=:99 LIBGL_ALWAYS_SOFTWARE=1 godot --path . --rendering-driver opengl3 --audio-driver Dummy -s <verify.gd>`。

## 10. Before / After 同机位截图

Before 为 **v0.1.7（`ff734f3`，独立 worktree）**，After 为 **v0.1.8-build1 当前分支**，同一捕获脚本（`capture.gd`）在相同场景、相同机位 / 同一相机参数、相同 HUD 初始状态（空背包、隐藏交互提示）下捕获，1280×720，GL Compatibility + Mesa llvmpipe。玩家位置由 `ground_height`（Before）/ `surface_height`（After）落地，X/Z 与朝向完全相同；自由相机位置 / 视角为绝对相同值。

| 场景 | Before（v0.1.7） | After（v0.1.8-build1） |
| --- | --- | --- |
| 出生点视角 | `screenshots/art-before-spawn-v0.1.7.png` | `screenshots/art-after-spawn-v0.1.8.png` |
| 人物近景（正面） | `screenshots/art-before-character-front-v0.1.7.png` | `screenshots/art-after-character-front-v0.1.8.png` |
| 人物近景（背面） | `screenshots/art-before-character-back-v0.1.7.png` | `screenshots/art-after-character-back-v0.1.8.png` |
| 草甸近景（看草） | `screenshots/art-before-meadow-v0.1.7.png` | `screenshots/art-after-meadow-v0.1.8.png` |
| 招摇林（树 / 竹 / 桂树） | `screenshots/art-before-forest-v0.1.7.png` | `screenshots/art-after-forest-v0.1.8.png` |
| 飞瀑潭（远眺瀑布 / 水色 / 芦苇） | `screenshots/art-before-pond-v0.1.7.png` | `screenshots/art-after-pond-v0.1.8.png` |
| 瀑布近景帧 A | `screenshots/art-before-waterfall-a-v0.1.7.png` | `screenshots/art-after-waterfall-a-v0.1.8.png` |
| 瀑布近景帧 B（与 A 相隔 20 帧） | `screenshots/art-before-waterfall-b-v0.1.7.png` | `screenshots/art-after-waterfall-b-v0.1.8.png` |
| 青丘山远景（山体 / 雪线 / 远山） | `screenshots/art-before-mountain-v0.1.7.png` | `screenshots/art-after-mountain-v0.1.8.png` |
| 云海视角（山腰云带 / 远山雾化） | `screenshots/art-before-cloud-sea-v0.1.7.png` | `screenshots/art-after-cloud-sea-v0.1.8.png` |
| 高空俯瞰 | `screenshots/art-before-aerial-v0.1.7.png` | `screenshots/art-after-aerial-v0.1.8.png` |
| 行走摆臂（姿态回归） | `screenshots/art-before-walk-v0.1.7.png` | `screenshots/art-after-walk-v0.1.8.png` |
| 采集动作（姿态回归） | `screenshots/art-before-gather-v0.1.7.png` | `screenshots/art-after-gather-v0.1.8.png` |

![After 出生点视角（v0.1.8）](screenshots/art-after-spawn-v0.1.8.png)

![After 草甸近景（草叶卡）](screenshots/art-after-meadow-v0.1.8.png)

![After 招摇林（叶卡树冠 / 竹 / 桂树）](screenshots/art-after-forest-v0.1.8.png)

![After 飞瀑潭（流动水色）](screenshots/art-after-pond-v0.1.8.png)

![After 瀑布近景（三层曲线水帘 + 粒子）](screenshots/art-after-waterfall-a-v0.1.8.png)

![After 青丘山远景（云带 / 远山雾化）](screenshots/art-after-mountain-v0.1.8.png)

![After 行者近景（正面：编织斗笠 / 皮甲缝线 / 圆润轮廓）](screenshots/art-after-character-front-v0.1.8.png)

![After 行者近景（背面：竹篓 / 披风布料）](screenshots/art-after-character-back-v0.1.8.png)

![After 高空俯瞰](screenshots/art-after-aerial-v0.1.8.png)

## 11. 已知限制

- **真实显卡 1080p 60fps 未实测**：本环境仅 llvmpipe 软件渲染（约 4.9fps），不能代表真实 GPU；场景约 52 万三角 / 411 draw calls，需验收方在中端显卡上确认 60fps。
- 场景三角相比 v0.1.7 增加约 44%（地形 3.8 倍、草叶卡更密、桂树 740 三角 / 棵），无 LOD / 无分块；后续若性能吃紧可优先降草密度 / 桂树团簇。
- 树 / 草 / 蕨 / 灌木为交叉叶卡 + alpha scissor，近看能看出卡片平面感；叶卡未做法线贴图或体积光。
- 水面为流动噪声法线 + 菲涅尔色变 + 烘焙岸边泡沫 mask 的平面（无真实反射 / 折射）；瀑布为三层曲线滚动 Shader 面片 + 白沫平面 + CPUParticles3D 粒子，不是流体模拟；粒子在极低帧率下会跳帧。
- 远山仍是低模剪影（切面已被雾化材质压低明暗差），未重建为更平滑的多段山脊。
- 角色仍为节点式程序化动画（无骨骼蒙皮 / 布料物理）；轮廓墨线为 Shader 掠射暗化与屏幕空间边缘压暗，不是真正的描边几何 / 后处理描线管线。
- 资源点石块 / 燧石 / 铜矿仍为简单低模石块（未做裂缝 / 矿脉贴图）；葛麻 / 祝余已叶卡化。
- 雾面为水平半透明面片（`depth_draw_never`），极低视角或穿入时仍可能排序异常；云团为 2D 柔边交叉卡片，不是体积云。
- 后处理屏幕纹理读取在 GL Compatibility 下可用，但会禁用部分渲染批处理；低端设备若帧率不足可单独关闭 `PostFX` 节点。
- 240 个资源点仍各自是独立 `MeshInstance3D`（draw calls 主要来源之一）。
