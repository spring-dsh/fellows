# 画面细节打磨美术说明：v0.1.10（行者 / 植被 / 材质 / 水瀑 / 云山 / 光照 / HUD）

本轮（v0.1.10-build1）在 v0.1.9 风格验证版基础上做**画面细节打磨**：不改方向、不加新玩法，把行者、植被、地形材质、岩石 / 矿露头、水面 / 瀑布、云与远山、光照后处理、HUD 的粗糙之处修细。同时采纳了 issue 评论中的渲染补充建议 1–4（植被透光 `BACKLIGHT`、地形微凹凸法线与湿感、水面深度 / 折射 / 太阳高光、远景 DOF 与配色 / 暗部 / 局部 `FogVolume`），并压淡了光柱卡片。

- **唯一外部素材**：仍是甲方提供的 6 张 AI 生成贴图（`assets/textures/`，1024×1024）：`bark_conifer` / `ground_forest` / `rock_moss` / `leather_cloth` / `grass_meadow` / `ground_sand`；其余植被图集、层状云带、雾、纸纹、水、瀑布、HUD 图标均为运行时程序化生成或 `_draw()` 绘制，未引入其它资源包。
- **渲染器**：Forward+（Vulkan）不变。
- **不变项**：seed `20261223`、五地标中心、出生点 X/Z、水面高度 3.0、240 资源点位置与采集数值、190 视觉树 + 50 桂树位置与数量、碰撞胶囊（0.4 / 1.8）与第三人称相机（0.4 / 1.8 / FOV 70）全部逐点保持；相机仅附加 `CameraAttributesPractical` 远景 DOF（不改变位置 / 旋转 / FOV）。

## 文件与入口

| 文件 | 作用 |
| --- | --- |
| `VERSION` | `v0.1.10-build1` |
| `scenes/main.tscn` | Environment 调光：环境光 0.62→0.78、曝光 0.90→0.95、对比 1.10→1.06、饱和 1.03→1.06、glow 0.55→0.40 / 阈值 1.3、体积雾 0.005→0.0042、太阳体积光 1.4→1.0、shadow opacity 0.82→0.70；天空色板微调 |
| `scenes/player.tscn` | 相机附加 `CameraAttributesPractical`（far DOF distance 46 / transition 36 / amount 0.012）；碰撞胶囊、相机位置 / 旋转 / FOV 70 不变 |
| `scripts/visuals/character.gdshader`、`player_visual.gd` | 行者精修：深靛 / 墨绿斗篷 + 赭石 / 棕皮甲 + 朱砂点缀；头身比 / 肩宽 / 腿长重做；斗篷、皮甲边缘 / 缝线 / 铆钉、绑带、腰带皮囊、护腕、绑腿、皮靴分层；长剑 / 剑鞘更利落；竹篓保留；顶点 alpha 作皮革掩码，`leather_cloth` 只取明度纹理不改成迷彩；新增暗部轻提 + 暖色 Fresnel 边缘光（`rim_strength 0.16`，`abs(dot)` 修正 `cull_disabled` 背面法线） |
| `scripts/visuals/foliage_visuals.gd`、`foliage.gdshader`、`grass_wind.gdshader` | 叶卡缩小 / 张数增加（针叶 12 层 × 5 卡、阔叶 9 簇 × 5 卡、伞盖 7 层 × 6 卡、老松 6 垫 × 7 卡）；5 阶叶色 + 少量秋色（固定叶簇 + 实例哈希 12% 秋色）；草叶重绘为细短密 + 根部短草；灌木秋色改叶卡；新增落叶层 / 枯枝 / 苔藓斑块网格；两种材质加 `BACKLIGHT` 叶背透光 |
| `scripts/visuals/procedural_textures.gd` | 草叶图集重绘（34/28 根细叶 + 16 根根叶，1.5–2.8px 宽、弯曲渐变）；松针更细更密（6 扇面 × 17 针）；阔叶 12/10 片；层状云带贴图（扁椭圆云团叠合 + fbm 侵蚀） |
| `scripts/visuals/terrain.gdshader` | 5 点柔化 splat + 边界噪声抖动；4 张贴图双 / 三尺度混合；沙地 / 草甸色板校正；土路路缘混入落叶 / 碎土 / 小石粒；解析噪声梯度微凹凸法线；土路 / 近水湿感（低粗糙度 + 镜面）；暗部 / 色温变化 |
| `scripts/visuals/rock.gdshader` | 三平面苔石 + 解析噪声凹凸法线 + 朝上表面苔藓斑块 + 近水湿岩压暗 / 降低粗糙度 |
| `scripts/visuals/water.gdshader`、`waterfall.gdshader`、`water_foam.gdshader` | 水面：Forward+ 深度纹理按真实水深做吸收 / 岸线软过渡，屏幕纹理轻折射，双层岸边细泡沫，瀑布落水口同心涟漪，低粗糙度环境反射 + 柔和太阳高光；瀑布：更细密的交织水丝（三组高频流纹）+ 顶部 / 底部渐变，降低自发光；白沫保留 |
| `scripts/visuals/distant_mountain.gdshader`、`cloud.gdshader`、`sunbeam.gdshader`、`sky.gdshader`、`postfx.gdshader` | 远山：距离 + 高度雾色渐变（青灰 → 淡青）+ 受光层次；云：层状云带 + 侧对相机淡出 + 远处混入雾色；光柱：摇曳边缘 + 多条断续光丝；天空云更柔；后处理：暗角 0.14→0.05、纸纹 0.055→0.035、墨线 0.14→0.08、暗部轻提、对比调柔 |
| `scripts/visuals/cloud.gdshader`、`glow_material.gd`、`glow.gdshader` | 矿脉 / 晶簇自发光能量降低（2.5→1.55、1.6→1.05，pulse 0.14→0.10）；铜矿点光 0.55→0.26 / range 5→4.4 |
| `scripts/terrain/qingqiu_terrain.gd` | 远山重写为 4 圈 × 2 重连续山脊（逐顶点墨色渐变）；云海 56 + 山腰云带 36（更扁更淡）；`ForestFogVolume` / `WaterfallFogVolume` 两个局部雾体积；3 盏体积光 SpotLight 与 4 张光柱卡压淡（vol energy 1.7/1.3/1.2，alpha 0.115/0.085/0.09/0.08）；草甸 20,000（15,800 绿 + 4,200 金黄草带）、近景 18,000；新增 `_build_path_edge_details()`（落叶 1,700 / 枯枝 440 / 苔藓斑块 300 / 路边小蕨 340）；路边岩 / 石滩岩 / 潭边岩 / 新增 `WaterfallBoulders` 崖肩苔石全部改 `_add_boulder` 圆润多块组合；铜矿露头 8 组苔石 + 裂纹 + 更细矿脉 / 晶簇 + 点光降到 0.22 / 0.10；水潭 mask 128→256、泡沫带收窄到 0.18m |
| `scripts/gathering/resource_visuals.gd`、`gatherable.gd` | 可采铜矿改圆润多块苔石 + 苔盖 + 碎石；葛麻改宽叶蓬松丛（不再像芦苇尖刺）；可采铜矿点光 0.55→0.26 |
| `scripts/inventory/inventory_ui.gd`、`scripts/ui/*` | HUD 精致化：暖金双框 / 内细线 / 角标 / 顶端微光；四条状态图标徽章 + 渐变条 + 高光 / 刻度 / 低值预警；7 种物资图标重绘 + 暗描边；罗盘小地图（16 刻度 + N/E/S/W + 指针阴影 / 高光）+ `青丘原 · HH:MM` 实时时间标牌；手绘感小地图烘焙（512×512，林冠 / 草甸 / 石滩 / 水 / 路 / 山体明暗 / 等高线 / 树点）；格内裁剪 + 标题层级修复 |
| `README.md`、`docs/gathering.md`、`docs/terrain.md` | 同步 v0.1.10 说明与新截图；`VERSION` = `v0.1.10-build1` |

## 1. 渲染、光照与后处理

- **Environment**：ACES tonemap（曝光 0.95，white 6.0）、SSAO 保留（radius 2.4 / intensity 2.6 / power 1.8 / light_affect 0.35）、Glow（阈值 1.3，intensity 0.40，bloom 0.06）、体积雾（density 0.0042、anisotropy 0.58、length 70、ambient inject 0.15、temporal reprojection 0.85）、距离雾（density 0.0007、light color `(0.68,0.77,0.74)`、energy 0.65、sun scatter 0.22、aerial perspective 0.25）、色彩调整（亮度 1.02 / 对比 1.06 / 饱和 1.06）。环境光 `(0.56,0.65,0.66)` × 0.78，暗部不再死黑。
- **太阳**：`DirectionalLight3D (-30,-52,0)` 暖晨光 `(1.0,0.88,0.72)`、能量 1.20、体积光能量 1.0、shadow opacity 0.70、4 级 PSSM 4096 阴影最远 240m。
- **光柱**：3 盏 `SpotLight3D`（`SunShaftForestA/B`、`SunShaftMeadow`，带阴影，体积光能量 1.7 / 1.3 / 1.2，光锥角 15°/13°/18°）；4 张显式光带卡（`SunBeamForestA/B/C`、`SunBeamMeadow`，alpha 0.115 / 0.085 / 0.09 / 0.08，`sunbeam.gdshader` 边缘摇曳 + 多条断续光丝，不再像 3 条直白光束）；3 处暖色落点补光 1.6 / 0.95 / 1.2。
- **局部雾体积**（Forward+）：`ForestFogVolume`（176×26×176，density 0.011，height_falloff 0.18，edge_fade 0.35，淡灰绿）与 `WaterfallFogVolume`（52×20×48，density 0.022，淡青白）。
- **相机**：`CameraAttributesPractical` 远景 DOF（distance 46m / transition 36m / amount 0.012，仅轻微虚化远景；位置 / 旋转 / FOV 70 不变）。
- **PostFX**（3D 与 HUD 之间）：轻调色（冷暗部 / 暖高光）、轻墨线（0.08）、纸纹（0.035）、暗角（0.05，只留很轻一圈）、暗部轻提（+0.012~0.016）。
- **抗锯齿**：4x MSAA + FXAA + Debanding（TAA 关闭）。

## 2. 贴图、地形材质与地表细节

- 6 张 AI 贴图用途不变：`bark_conifer` 树干 / 枝干；`ground_forest` 林下 + 土路；`rock_moss` 苔石 / 崖体 / 石滩 / 潭边 / 路边岩 / 露头 / 可采石块 / 燧石 / 铜矿；`leather_cloth` 行者皮革（仅取明度做细纹 / 缝线起伏）；`grass_meadow` 草甸 / 林下 / 山脚；`ground_sand` 石滩 / 浅滩。
- **地形混合**（`terrain.gdshader`）：
  - splat 512×512（1m/px）做 **5 点柔化**（0.44 + 4×0.14），再用两层 fbm 噪声在权重上做 ±20% 抖动，消除区域硬边；
  - 每张贴图 **双 / 三尺度混合**（大尺度打底 + 小尺度细节，镜像平铺防接缝）：草甸 `wp/(8.4 / 3.1 / 1.35)`、林下 `9.2 / 3.9 / 1.6`、沙地 `8.8 / 3.4 / 1.5`、苔石 `6.8 / 2.8 / 1.3`，草甸不再出现巨大的三叶草叶片；
  - 沙地贴图向冷橄榄色压暗（`× (0.58,0.70,0.60)` 90% 混合），草甸 / 林下略压黄；顶点色亮度校正系数 0.86；
  - **微凹凸**：世界空间 3 层解析噪声高度探针（2.6 / 5.6 / 11.5 频率）有限差分求梯度，扰动法线（`bump_strength 0.20`）；
  - **土路路缘**：`path_tex` 叠 fbm 噪声软边；路面包裹双尺度 `ground_forest`；边缘带按 fbm + 高频噪声混入暖色落叶斑点、碎土颗粒与零散小石粒，中心踩实更暗；
  - **湿感**：取消 `specular_disabled`，土路 + 近水 48–92m + 低海拔（<4.6m）处降低粗糙度至 0.46 并加 0.28 镜面，湿处颜色压暗 14%。
- **苔石**（`rock.gdshader`）：三平面 + 亮度校正；解析噪声凹凸法线（`bump_strength 0.30`）；朝上表面叠加 fbm 苔藓斑块；水线 3.15m 以下压暗 20% 并降低粗糙度 0.18（湿岩）。
- **道路细节**：`TerrainSplat.PATH_POINTS` 不变（13 控制点，半宽约 1.55m，避让 190 树与 240 资源点；验证：距最近树 ≥1.6m、距最近资源 ≥1.5m）。

## 3. 植被

### 3.1 叶卡更小、张数更多、层次更清楚

- **针叶树**（`ForestTrees`，76 棵，X/Z 位置不变）：10.6m 基础高、9 边树干（`bark_conifer`）；**12 层轮生松针枝**，每层 5 张（顶部 4 张）较小叶卡，外层 / 高处更亮、内层深色小核心压暗；其中 2 层各 1 张赭黄秋色针叶；场景纵向 1.45–2.25 倍 → 15–25m。
- **阔叶团簇树**（38 棵）：9 个小叶簇（7 绿 + 2 赭黄 / 琥珀），每簇 5 张散开小叶卡 + 深色内核；卡片宽度约 0.64–0.84 × 簇半径（比 v0.1.9 缩小约 4 成）。
- **伞盖古木**（38 棵）：7 层，每层 2 张平展小叶卡（1.55r × 1.02r）+ 4 张斜立小叶卡 + 深色内核，最上层混赭黄。
- **虬枝老松**（38 棵）：6 个平顶针叶垫，每垫 2 张平展卡 + 5 张细小针叶卡，含 1 个秋色垫。
- **巨树 / 桂树**：同样改为多簇小叶卡（巨树 6 卡 / 簇 + 2 处秋色，桂树 5 卡 / 簇），树干 / 果实 / 位置数量不变；50 棵桂树采集数值不变。
- **叶色**：5 阶墨绿 `deep(0.035,0.09,0.06) → tip(0.21,0.37,0.20)` + 秋色 `(0.48,0.36,0.13)` / `(0.65,0.46,0.18)`；`foliage.gdshader` 对约 12% 实例按哈希整体偏赭黄（`autumn_amount 0.72`），混在墨绿林冠里形成冷暖对比；树皮柱面采样与苔藓不变。
- **叶背透光**：`foliage.gdshader` 与 `grass_wind.gdshader` 新增 `BACKLIGHT`（暖黄绿，强度 0.70 / 0.55），晨光从背面穿过叶卡时叶片发亮、叶缘透光；保持 `depth_prepass_alpha` + alpha scissor 与朝上偏法线。

### 3.2 草丛

- 图集草叶重绘：34 / 28 根主叶（宽 1.5–2.8px、高 34–104px、弯曲）+ 16 根根部短叶（宽 1.3–2.4px、高 14–36px）；25% 草叶偏黄绿 / 枯黄；同一根草叶内部由暗到亮、梢部略偏暖。
- 草丛网格：3 张错落卡片（高度 0.80–1.0×、宽度 0.82–1.0×、轻微侧倾 + 位置偏移），根部深绿 → 梢部黄绿顶点色渐变；不再是一撮粗刺。
- 数量与分布：`MeadowGrass` 15,800 + `MeadowGrassGold` 4,200（成片黄绿 / 枯黄草带，合计 20,000）；`MeadowGrassNear` 18,000（出生点周边 34m，比例缩小到 0.66–1.16）；`ForestGrass` 9,000（比例 0.70–1.24）；合计 47,000 丛 / 282,000 三角。

### 3.3 林下与土路两侧地被

| 节点 | 数量 | 单实例三角 | 合计三角 | 说明 |
| --- | --- | --- | --- | --- |
| `ForestFerns` 蕨类 | 1,750 | 18 | 31,500 | 数量不变，叶卡材质加透光 |
| `ForestShrubs` 灌木 | 570 | 72 | 41,040 | 内核缩小 + 3 组小叶卡 + 2 张秋色小叶卡（不再是大块橙色实体） |
| `ForestGrass` 林下草 | 9,000 | 6 | 54,000 | 更细更短 |
| `ForestMushrooms` 蘑菇丛 | 300 | 112 | 33,600 | 不变 |
| `ForestVines` 垂挂藤蔓 | 227 | 60 | 13,620 | 不变 |
| `ForestLeafLitter` / `ForestLeafLitterGold` 落叶层（新） | 1,287 / 413 | 10 | 17,000 | 贴地 5 片小叶卡，暖褐 / 金黄两色；68% 沿路两侧 1.75–4.8m，其余林下 |
| `ForestTwigs` 枯枝（新） | 440 | 36 | 15,840 | 3 段交错细枝 + 枝节；72% 路缘 |
| `ForestMossPatches` 苔藓斑块（新） | 300 | 54 | 16,200 | 贴地扁平苔团；62% 树干基部 |
| `ForestEdgeFerns` 路边小蕨（新） | 340 | 18 | 6,120 | 路缘 1.85–4.6m 的小蕨，衔接路面与林下 |
| `BambooGrove` 竹海 | 168 | 278 | 46,704 | 不变 |
| 小花 4 色 | 480 | 28 | 13,440 | 不变 |

- 落叶层 / 枯枝 / 苔藓 / 小蕨全部避让路面中心（`near_path`），让土路从“踩实泥土”自然过渡到林下地被。

## 4. 岩石、矿露头与水 / 瀑布

- **圆润多块苔石**：新增 `_add_boulder()`（主椭球 + 1–2 块伴生石 + 顶部苔盖，平滑法线），替换原多边形棱柱：
  - `ForestPathRocks`：34 处路旁苔石 + 34 块散石，9,568 三角；
  - `PondRocks`：34 处潭边 / 浅滩岩石；
  - `BeachRocks`：26 处石滩岩块；
  - `WaterfallBoulders`（新）：12 组崖脚 / 崖肩苔石（含 4 组 5.8–7.4m 高的侧翼岩肩），2,568 三角，让瀑布从岩壁间落下。
- **英雄区铜矿露头** `HeroCopperOutcrop`（`(-78.35,-83.85)` 不变）：8 组圆润苔石叠块 + 石缝裂纹 + 6 条更细的青蓝矿脉 + 6 根更细晶柱；点光能量 0.45 / 0.22 → 0.22 / 0.10，range 7 / 5.5 → 6.0 / 4.8；自发光能量降为 1.55 / 1.05（pulse 0.10）。10 处可采铜矿：圆润多块苔石 + 苔盖 + 碎石；`GlowVeins` 保留，`GlowLight` 能量 0.55→0.26，range 5→4.4。
- **可采石块 / 燧石 / 葛麻 / 祝余**：石块 / 燧石 / 铜矿统一 `rock_moss`；葛麻改为 4 茎 + 5 张宽叶卡片的蓬松丛（高约 0.62–0.80m），不再像芦苇尖刺。
- **水面**（`water.gdshader`）：
  - 深度纹理（`hint_depth_texture`）：按真实水深 `water_thick` 做深度吸收 / 岸线软过渡（`shore_soft`）与浅水细沫；
  - 屏幕纹理（`hint_screen_texture`）：按法线做轻微折射（强度 0.016，受水深与岸线遮罩控制）；
  - 流动噪声法线（4.2 系数）、菲涅尔天空色 0.32、低粗糙度（0.34→0.16 掠射）环境反射、柔和亮纹 + 窄 / 宽两层太阳高光（`pow 180 / 36`，强度 0.20 / 0.045）；
  - 瀑布落水口 `fall_pos`（`pond_x-26.2, 62`）向外扩散的同心涟漪（法线扰动 + 白色涟漪环，随时间与距离衰减）；
  - 岸线细白泡沫：mask 由 128→256（0.5m/px），泡沫带 0.30m→0.18m，叠双层流动噪声 + 一圈淡青湿沫；
  - 调色：浅青 `(0.19,0.47,0.47)` / 深青 `(0.045,0.22,0.30)` / 天空色 `(0.44,0.64,0.76)`，base alpha 0.52，glint 0.20。
- **瀑布**（`waterfall.gdshader`）：三层水帘保留（Back / 主帘 / Front）；水丝由单组低频改为三组交织高频流纹（`sin u*19 / 38 / 64`）+ 细碎噪声，顶部入水口微亮、底部水花更白；EMISSION 0.40→0.24；保留落水白沫 `WaterfallFoam`、水雾面 `WaterfallMist`、96 颗水花粒子与 38 颗水雾粒子。

## 5. 云、远山与大气

- **远山重构**：由一圈圈独立锥形晶体改为 **4 圈 × 2 重连续山脊**（前山低脊 + 主脊），每圈 150–180 段；山脊线由 5 个频率的幂函数峰形叠加，逐顶点墨色渐变（山脚深 → 山腰 → 山脊 / 雪线），近山青灰、远山淡青，受光面微亮；`distant_mountain.gdshader` 按距离（380→1250m）与海拔混合雾色（`haze_low (0.76,0.84,0.86)` → `haze_high (0.52,0.67,0.75)`），山脚融入水汽；共 7,920 三角。
- **云**：`_build_cloud_soft()` 重写为横向铺展的层状云带（8 个扁椭圆云团叠加 + 两层 fbm 侵蚀，顶部受晨光偏暖、底部偏冷蓝灰）；云卡改为 2 张横向交叉卡（4.2×1.35）+ 1 张低角度平卡；`cloud.gdshader` 侧对相机淡出（`facing_fade`，消除 edge-on 白纸带）+ 220–760m 距离混入雾色 + 高度淡入。
- **云海 / 山腰云带**：`CloudSea` 72→56 张（更扁更宽，半径 330–520m，y 5–22m，透明度 0.44）；`MountainClouds` 52→36 张（透明度 0.38）；`MountainMistLow/Mid/High` 密度 0.56/0.48/0.40 → 0.32/0.27/0.22、偏冷青；`ForestMistLow/High` 与 `PondMistLow/High` 保留。
- **天空**：`sky.gdshader` 云带更柔（cover 过渡加宽、透明度 0.78→0.62），顶部 / 中部 / 地平线色板略调；`postfx` 暗角 / 纸纹 / 墨线均下调。

## 6. 行者

- **比例**：头身比约 1 : 6.5，肩枢 ±0.225m（肩宽约 0.45m，外加肩甲），髋高 0.93m、大腿 0.42m、腿更长；总高约 **1.80m**（实测 1.797m），脚底贴地（y≈-0.002m），仍完全落在 0.4×1.8 碰撞胶囊内；相机 / 碰撞不变。
- **配色**：斗篷 `CLOAK (0.12,0.18,0.215)` / `CLOAK_LIGHT (0.205,0.285,0.32)` / `CLOAK_DARK (0.048,0.078,0.098)`（深靛偏墨绿）；皮甲 `LEATHER_MID (0.50,0.33,0.18)` / `LEATHER_LIGHT (0.66,0.47,0.25)` / `LEATHER_DARK (0.23,0.145,0.085)`；朱砂领巾 / 腰带 / 缨穗 `CINNABAR`；亚麻内衬、玉坠、竹篓、木矛保留。
- **造型**：连帽斗篷（兜帽顶部 / 后脑 / 两侧护耳 / 帽檐皮革包边 / 兜帽尖，帽檐下压暗上半脸）；三层皮甲胸甲 + 肩甲叠片 + 铆钉 + 缝线 + 胸背交叉绑带 + 腰带铜扣 + 皮囊 + 朱砂腰带；护腕两道绑带；绑腿布条 + 皮靴靴筒 / 鞋带 / 鞋底；背后斜挎长剑（深色皮鞘 + 金属鞘口 / 鞘尾 + 两道皮箍 + 护手 + 缠皮柄 + 剑首）；右后腰竹篓（竹条 / 竹箍 / 卷布 / 葫芦）+ 左侧腰间朱砂垂布。
- **材质**（`character.gdshader`）：顶点色 alpha 作为材质掩码（`alpha≈0` 皮革、`alpha≈1` 布料 / 皮肤 / 金属）；皮革只取 `leather_cloth` 线性明度做细纹 / 缝线起伏（`leather_strength 0.36`、`leather_tex_scale 2.4`、`leather_gain 1.06`），不替换色相；布料 / 皮肤保持干净顶点色 + 很轻布纹噪声 / 纸纹；`albedo_gain 1.0`、`shadow_lift 0.09` 暗部轻提；暖色 Fresnel 边缘光 `rim_strength 0.16`、`rim_power 2.6`（`abs(dot(NORMAL, VIEW))` 避免 `cull_disabled` 背面法线整片泛白）；不再整身 1.55× 提亮。
- **动画**：保留待机呼吸、走路膝盖弯曲 / 重心起伏、跑步节奏、采集俯身、披风两节 / 腰带垂布 / 矛缨 / 帽饰摆动；步幅 / 摆频略调更自然；节点路径与动作接口不变。
- **三角**：18 个网格部件，约 **6,517 三角**（v0.1.9 为 4,882）。

## 7. HUD

`InventoryUI` 仍是唯一 HUD CanvasLayer；功能、按键、数据流不变（8 格快捷栏 + 12 格背包、Tab、1–8、E 提示 / 飘字、生命接 `Player.health`）。样式与图标全面重做：

| 区域 | 内容 |
| --- | --- |
| 面板样式 | 深暖半透明底 + 1px 暖金描边 + 内细线 / 角标 / 顶端微光 / 投影（`HudFrame`），标题衬线字体、正文无衬线，8–10px 圆角；1280×720 与 1920×1080 对齐 |
| 左上 `PlayerPanel` | 金色菱形徽记 + `行者` + `Lv.1` + 分隔线 + 实时 `坐标: X, Z`（格式不变） |
| 右上 `MinimapWrap` | 顶部标牌 `青丘原 · HH:MM`（实时系统时间）；168×168 圆形小地图：新烘焙 512×512 底图（林冠 / 草甸 / 石滩 / 水 / 路 / 山体明暗 / 崖壁 / 10m 等高线 / 树冠点 / 纸纹）+ 16 刻度黄铜双环 + N/E/S/W + 指针（阴影 / 描边 / 渐变 / 高光 / 中心铆钉） |
| 左下 `StatusPanel` | `HudBars`：圆形图标徽章（心 / 闪电 / 鸡腿 / 水滴）+ 圆角渐变底槽 + 垂直渐变填充 + 顶部高光 / 底部暗面 / 端帽高光 + 25% 刻度 + 1px 金边 + 数值右对齐；生命接 `Player.health`，其余静态占位 95/80/70；低值变色预警 |
| 底部居中 `HotbarPanel` | 标题 `◆ 快捷栏` + `1–8 切换`；8 格：7 种物资图标重绘（桂木两截原木 + 年轮 + 叶、桂果串、多面苔石、束扎葛麻、祝余花穗、燧石崩口 + 火星、铜矿 + 橙色矿脉 + 青蓝矿脉），带暗描边与柔光底；数量胶囊 `×N`、数字键徽标、选中格金色高亮 + 外发光；`HudIcon` 另提供 `set_tool("axe"/"pickaxe"/"spear"/"sword")` 字形接口（当前不作为已拥有物品显示） |
| 右下 `ObjectivesPanel` | `◆ 目标` + 金色菱形条目 `探索 招摇林` / `收集 桂木 ×5` + `Tab 背包 · 1–8 切换` |
| 背包 `BackpackPanel` | 4×3 12 格，`◆ 背包` + `Tab 关闭`，图标裁剪在格内（`clip_contents`）；Tab 开关；超出 8 格堆叠进入背包；满格提示保留 |
| 提示 / 飘字 | 交互提示胶囊（`按 E 采集 铜矿露头`）+ 采集飘字保留，样式与面板统一 |

## 8. 性能数据

测试环境：Linux，Godot **4.8-stable**，**Forward+ / Vulkan（Mesa llvmpipe 软件渲染，Vulkan 1.4.318）**，Xvfb，**非真实显卡**；1280×720（Xvfb :99）与 1920×1080（Xvfb :98）各跑一次 `/tmp/metrics_v0110.gd`。

### 启动与烘焙耗时（1280×720，软件渲染 / 多进程并发环境）

| 项目 | 实测 |
| --- | --- |
| 地形生成器初始化（129² 布局 + 251² 加密高度） | ≈ 139 ms |
| 地形渲染网格构建（63,001 顶点平滑法线 / 顶点色 / AO + 索引） | ≈ 330 ms |
| 程序化 + 地形贴图首次烘焙（植被图集 + splat + 路径遮罩） | ≈ 1,179 ms |
| 主场景构建（`add_child(main)`，含地形 / 碰撞 / 远山 / 云雾 / 植被 / 露头 / 光柱 / 角色 / 240 资源 / HUD / 小地图烘焙） | ≈ 3,932 ms |

> 小地图 512×512 烘焙在 HUD `_ready` 中额外约 1.2–1.6 s（含 splat 烘焙）；软渲染下首帧着色器编译另需数十秒。

### 场景三角与实例（`metrics_v0110.gd`，1280×720）

| 项目 | 实例数 | 单实例三角 | 合计三角 |
| --- | --- | --- | --- |
| 地形 `TerrainMesh` | 1 | 125,000 | 125,000 |
| 远山 `DistantMountains`（新 4 圈 8 脊） | 1 | 7,920 | 7,920 |
| 云海 `CloudSea` / 山腰云 `MountainClouds` | 56 / 36 | 6 | 336 / 216 |
| 针叶树 `ForestTrees`（12 层 × 5 卡） | 76 | 258 | 19,608 |
| 阔叶树 `ForestTreesClusters` | 38 | 274 | 10,412 |
| 伞盖古木 `ForestTreesUmbrella` | 38 | 246 | 9,348 |
| 虬枝老松 `ForestTreesPines` | 38 | 258 | 9,804 |
| 竹海 `BambooGrove` | 168 | 278 | 46,704 |
| 蕨类 `ForestFerns` | 1,750 | 18 | 31,500 |
| 灌木 `ForestShrubs` | 570 | 72 | 41,040 |
| 林下草 `ForestGrass` | 9,000 | 6 | 54,000 |
| 蘑菇 `ForestMushrooms` | 300 | 112 | 33,600 |
| 藤蔓 `ForestVines` | 227 | 60 | 13,620 |
| 落叶层 `ForestLeafLitter` / `ForestLeafLitterGold`（新） | 1,287 / 413 | 10 | 17,000 |
| 枯枝 `ForestTwigs`（新） | 440 | 36 | 15,840 |
| 苔藓斑块 `ForestMossPatches`（新） | 300 | 54 | 16,200 |
| 路边小蕨 `ForestEdgeFerns`（新） | 340 | 18 | 6,120 |
| 草甸 `MeadowGrass` / `MeadowGrassGold`（新）/ `MeadowGrassNear` | 15,800 / 4,200 / 18,000 | 6 | 94,800 / 25,200 / 108,000 |
| 小花 4 色 | 480 | 28 | 13,440 |
| 芦苇 `PondReeds` | 190 | 74 | 14,060 |
| 路边苔石 `ForestPathRocks`（新多块） | 1 | 9,568 | 9,568 |
| 瀑布苔石 `WaterfallBoulders`（新） | 1 | 2,568 | 2,568 |
| 行者（18 个网格部件） | 18 | — | 6,517 |
| 其余（露头 / 岩石 / 祭坛 / 240 资源点 / 铜矿发光网格等） | — | — | 其余 |

**`metrics_v0110.gd` 统计：约 825,711 三角 / 326 个网格实例**（含 240 资源点、铜矿发光网格、祭坛、岩石、参照物与 6,517 三角行者）；地形本身 **125,000 三角**（≤ 13 万预算）。场景计数：190 棵树 / 47,000 丛草 / 480 朵花 / 240 个资源点 / 2 个 `FogVolume`。

### 渲染统计与软件渲染帧率

| 分辨率 | 三角数 | draw calls | primitives | objects | 平均帧率（llvmpipe） | 平均帧时 |
| --- | --- | --- | --- | --- | --- | --- |
| 1280×720 | **825,711** | **412** | **1,977,555** | **2,380** | **≈ 1.02 fps** | ≈ 980 ms |
| 1920×1080 | **825,711** | **412** | **1,977,555** | **2,380** | **≈ 0.74 fps** | ≈ 1,355 ms |

- 与 v0.1.9（647,825 三角；1280×720 280 draw calls / 1.70M primitives / 1.41 fps）相比：三角增加约 17.8 万（草甸 / 近景草加密、落叶 / 枯枝 / 苔藓 / 小蕨、圆润多块苔石、12 层针叶与多簇叶卡），draw calls 上升至 412（新增落叶 / 枯枝 / 苔藓 / 小蕨 / 瀑布苔石等节点 + 2 个局部雾体积 / 额外阴影投射体），软件渲染帧率下降约 28%（新增 12 个额外深度 / 体积光采样源：水面深度纹理 + 屏幕纹理折射、DOF、2 个 FogVolume、更密的草与叶卡）。
- **1080p 真实中端显卡 60fps 未在本环境实测**（无硬件 GPU）：本机仅有 llvmpipe 软渲染。场景约 82.6 万三角、1280×720 下 412 draw calls / 198 万 primitives（含阴影与多 pass 统计）；真机 60fps 目标需验收方在 Vulkan 独显 / 中端显卡上确认。若性能吃紧可优先：关闭远景 DOF（`CameraAttributesPractical`）、关闭 2 个 `FogVolume` / 体积雾、把 `MeadowGrassNear` 从 18,000 降到 10,000、MSAA 4x→2x。

## 9. 不变项与兼容性验证

自动化校验脚本 `/tmp/verify_v0110.gd` 在 **Xvfb + Forward+（Vulkan / llvmpipe）** 下运行，**179 项全部通过（0 失败）**；另做 `--headless --path . --import` 与 `--headless --path . --quit-after 5` 无脚本 / 资源 / Shader 错误。

- **渲染与光照**：项目渲染器 `forward_plus`、运行时 `forward_plus` + `vulkan`；MSAA 4x / FXAA / Debanding；ACES / SSAO / glow / 体积雾 / 距离雾开启；环境光 0.78 / 曝光 0.95 / shadow opacity 0.70；3 盏体积光 SpotLight / 4 张光柱卡 / 3 处落点补光；2 个 `FogVolume`；相机 `CameraAttributesPractical` 远景 DOF；6 张 AI 贴图均 1024×1024 加载；地形 Shader 绑定 splat / path / 4 张地表贴图与微凹凸 / 湿感参数；水 Shader 使用 `hint_depth_texture` / `hint_screen_texture` 并绑定 `fall_pos`；植被 / 草 Shader 含 `BACKLIGHT`。
- **不变项**：seed `20261223`、水面高度 3.0、五地标中心、出生点 X/Z (100,110) 且落在加密表面；地形 125,000 三角 / 碰撞 125,000 面；碰撞胶囊 0.4 / 1.8 / 偏移 (0,0.9,0)；相机 pivot (0,1.4,0)、相机 (0,0.6,5)、旋转 (-0.20944,0,0)、FOV 70。
- **布局逐点对比 v0.1.8**：240 个资源点（类型 / X / Z / 采集次数 / 每次与最终产出 / 物品 / 额外产出）与 190 个视觉树点**逐点完全一致**；50 桂树 + 10 铜矿等数量一致（对比文件 `/tmp/layout_v018.json`）。
- **植被**：76 棵针叶树 15–25m；`ForestFerns` 1,750 / `ForestShrubs` 570 / `ForestGrass` 9,000 / `ForestMushrooms` 300 / `ForestVines` ≥150 / `BambooGrove` 168 / 小花 480；新增 `ForestLeafLitter` 1,287、`ForestLeafLitterGold` 413、`ForestTwigs` 440、`ForestMossPatches` 300、`ForestEdgeFerns` 340；`MeadowGrass` + `MeadowGrassGold` = 20,000、`MeadowGrassNear` = 18,000、草合计 47,000；`CloudSea` 56 / `MountainClouds` 36。
- **岩石 / 矿**：`ForestPathRocks` / `WaterfallBoulders` / `WaterfallCliff` / `BeachRocks` / `PondRocks` 全部使用 `RockMaterial`（`rock_moss`）；`HeroCopperOutcrop` 位置 / ≥2 青蓝点光 / `OutcropRock` / `OutcropGlow` 保留；10 处可采铜矿均有 `GlowVeins` + `GlowLight`。
- **行者**：`HeadMesh` / `SwordMesh` / `SpearMesh` / `BasketMesh` / `CapePivot1/2` / `SashPivot` 存在；`character.gdshader` 绑定 `leather_cloth`、`leather_strength 0.36`；约 6,517 三角；走路摆腿、采集俯身动画生效。
- **HUD / 功能**：HUD 节点（`PlayerPanel` / `Minimap` / `MapHeader` / `StatusPanel/Bars` / `HotbarPanel` / `ObjectivesPanel` / `BackpackPanel` / `PromptPanel` / `Toast`）齐全；小地图 512×512 烘焙 + Shader `map_tex` 绑定；生命条与 `Player.health` 同步（120/120），其余静态 95/80/70；`1`–`8` 选格、`Tab` 开关背包、`E` 采集石块入包 ×3（快捷栏 0 号格显示图标 + `×3`）、7 种物资图标、交互提示、入包飘字、选中高亮、格内裁剪全部通过；`WASD` 位移 > 1.5m、鼠标视角正常。
- **版本 / 文档**：`VERSION` = `v0.1.10-build1`；`docs/art.md`、`README.md` 已更新。

### 验证命令

```bash
godot --headless --path . --import
godot --headless --path . --quit-after 5
godot --path .        # 窗口运行主场景（需 Vulkan / Forward+）
```

本环境带渲染验证（Xvfb + Vulkan/llvmpipe）：

```bash
export LD_LIBRARY_PATH=/tmp/xvfb/root/usr/lib/x86_64-linux-gnu
export VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json
DISPLAY=:99 godot --path . --rendering-method forward_plus --rendering-driver vulkan \
  --audio-driver Dummy --resolution 1280x720 -s verify_v0110.gd
```

## 10. Before / After 同机位截图

- **Before**：v0.1.9（`4d6a2e6`，独立 worktree `/tmp/v019_before`）；**After**：v0.1.10-build1 当前分支。
- 同一捕获脚本（`/tmp/capture_style_proof.gd`，新增 `waterfall` 自由机位）同一机位 / 相机参数 / 玩家 X/Z 与朝向 / HUD 初始状态；1280×720。人物近景正面面向晨光、背面背对晨光；HUD 截图为英雄区机位 + 相同物资入包；瀑布为潭东岸自由机位（`(-116,12,63.5) → (-173,7.2,62)`，FOV 50）。
- 文件位于 `docs/screenshots/art-before-<场景>-v0.1.9.png` 与 `docs/screenshots/art-after-<场景>-v0.1.10.png`。

| 场景 | Before（v0.1.9） | After（v0.1.10-build1） |
| --- | --- | --- |
| 出生点视角 | `screenshots/art-before-spawn-v0.1.9.png` | `screenshots/art-after-spawn-v0.1.10.png` |
| **招摇林英雄区（土路 + 发光矿 + 行者 + HUD）** | `screenshots/art-before-forest-hero-v0.1.9.png` | `screenshots/art-after-forest-hero-v0.1.10.png` |
| 青丘草甸 | `screenshots/art-before-meadow-v0.1.9.png` | `screenshots/art-after-meadow-v0.1.10.png` |
| 飞瀑潭 | `screenshots/art-before-pond-v0.1.9.png` | `screenshots/art-after-pond-v0.1.10.png` |
| 瀑布近景 | `screenshots/art-before-waterfall-v0.1.9.png` | `screenshots/art-after-waterfall-v0.1.10.png` |
| 青丘山远景 | `screenshots/art-before-mountain-v0.1.9.png` | `screenshots/art-after-mountain-v0.1.10.png` |
| 行者近景（正面） | `screenshots/art-before-character-front-v0.1.9.png` | `screenshots/art-after-character-front-v0.1.10.png` |
| 行者近景（背面） | `screenshots/art-before-character-back-v0.1.9.png` | `screenshots/art-after-character-back-v0.1.10.png` |
| HUD 全图（含已采物资快捷栏） | `screenshots/art-before-hud-v0.1.9.png` | `screenshots/art-after-hud-v0.1.10.png` |
| HUD 背包面板（Tab 开关，After 补充） | `screenshots/art-before-hud-backpack-v0.1.9.png` | `screenshots/art-after-hud-backpack-v0.1.10.png` |

![Before 招摇林英雄区（v0.1.9：迷彩绿方块行者 / 大叶卡 / 棱柱石 / 硬光柱）](screenshots/art-before-forest-hero-v0.1.9.png)

![After 招摇林英雄区（v0.1.10-build1：小叶簇层叠林冠 + 落叶土路 + 圆润苔石 / 细矿脉 + 柔化晨光 + 新行者 + 新 HUD）](screenshots/art-after-forest-hero-v0.1.10.png)

![Before 出生点（v0.1.9）](screenshots/art-before-spawn-v0.1.9.png)

![After 出生点（v0.1.10-build1：压暗沙色 + 更密细草 + 层叠远山 + 新 HUD）](screenshots/art-after-spawn-v0.1.10.png)

![Before 行者近景正面（v0.1.9：迷彩绿块面 / 比例与层次欠佳）](screenshots/art-before-character-front-v0.1.9.png)

![After 行者近景正面（v0.1.10-build1：深靛兜帽斗篷 / 赭石分层皮甲 / 朱砂点缀 / 缝线绑带）](screenshots/art-after-character-front-v0.1.10.png)

![Before 行者近景背面（v0.1.9）](screenshots/art-before-character-back-v0.1.9.png)

![After 行者近景背面（v0.1.10-build1：斗篷 / 长剑金属鞘口 / 竹篓 / 木矛）](screenshots/art-after-character-back-v0.1.10.png)

![Before HUD（v0.1.9：平面面板 / 简陋图标）](screenshots/art-before-hud-v0.1.9.png)

![After HUD 全图（v0.1.10-build1：金双框面板 / 渐变状态条 / 重绘图标 / 罗盘小地图 + 青丘原时间标牌）](screenshots/art-after-hud-v0.1.10.png)

![After HUD 背包面板（Tab 开关，v0.1.10-build1）](screenshots/art-after-hud-backpack-v0.1.10.png)

![Before 青丘草甸（v0.1.9：大叶片 / 草丛像粗刺）](screenshots/art-before-meadow-v0.1.9.png)

![After 青丘草甸（v0.1.10-build1：细密草叶 + 黄绿 / 金黄草带 + 双尺度地表）](screenshots/art-after-meadow-v0.1.10.png)

![Before 飞瀑潭（v0.1.9：平涂青绿水面 / 棱柱岸石）](screenshots/art-before-pond-v0.1.9.png)

![After 飞瀑潭（v0.1.10-build1：深度 / 折射 / 太阳高光水色 + 圆润苔石）](screenshots/art-after-pond-v0.1.10.png)

![Before 瀑布近景（v0.1.9：蓝白低模锥山 / 白棉球云 / 平涂水面）](screenshots/art-before-waterfall-v0.1.9.png)

![After 瀑布近景（v0.1.10-build1：细密水丝 + 落水水雾 + 崖肩圆润苔石 + 层叠远山）](screenshots/art-after-waterfall-v0.1.10.png)

![Before 青丘山远景（v0.1.9：蓝白锥形远山 / 棉球云）](screenshots/art-before-mountain-v0.1.9.png)

![After 青丘山远景（v0.1.10-build1：四圈层叠远山 + 层状云带 + 雾体积）](screenshots/art-after-mountain-v0.1.10.png)

## 11. 已知限制

- **真实显卡 1080p 60fps 未实测**：本环境只有 llvmpipe 软件渲染（Forward+ 1280×720 约 1.02 fps）；场景约 82.6 万三角 / 412 draw calls，需验收方在 Vulkan 显卡上确认 60fps；新增 DOF / 2 个 FogVolume / 水面深度与屏幕纹理采样是相对 v0.1.9 的主要额外开销，可按第 8 节建议降级。
- **植被仍为交叉叶卡**：树冠 / 草丛 / 蕨 / 落叶均为程序化叶卡 + 深色内核，无骨骼 / 体积树冠 / LOD；近看仍有卡片平面感；12% 实例秋色为整体染色，不是逐枝变色；`BACKLIGHT` 在背光时会让叶片整体更亮，密林里可能略泛黄绿，可调 `backlight_strength`。
- **行者仍为节点式程序化动画**：无骨骼蒙皮 / 布料物理；皮革贴图只取明度做细纹，三平面采样在关节处可能有拉伸；兜帽内侧脸部为低模多面体，近看较风格化；长剑为背部装饰（不参与战斗）。
- **地形**：splat 仍为 512×512（1m/px）+ 着色器柔化，区域边界为噪声过渡而非高精度遮罩；微凹凸为解析噪声法线（未生成法线贴图），近看细节不如真实法线贴图；湿感只有低粗糙度 / 镜面与压暗，无真实积水 / 反射探针；沙地压暗后仍偏亮（出生点石滩）。
- **水面 / 瀑布**：水面深度用 `hint_depth_texture`、折射用 `hint_screen_texture`，在 Forward+ 正常运行；水面仍为单平面，无真实反射 / 折射 / 流体模拟，环境反射依赖天空辐射（无反射探针），掠射角时仍可能偏亮；瀑布为三层曲线 Shader 面片 + 粒子，非流体模拟；岸边泡沫依赖烘焙 mask + 噪声，不会随水位动态变化。
- **远山 / 云**：远山为 4 圈 8 重低模山脊面片（无真实体积 / 受光计算，仅顶点渐变 + 雾色混合）；云仍为程序化云带卡片 + 水平雾面，侧对相机淡出后极端角度可能略薄；`CloudSea` / `MountainClouds` 无体积厚度，远看为层状云带。
- **HUD**：小地图为静态俯视烘焙（只更新玩家指针 / 朝向；不旋转地图；无动态资源点 / 任务标记）；地图时间读取真实系统时间而非游戏内时钟；等级 / 目标文字 / 体力 / 饥饿 / 水分仍为静态占位，生命条绑定 `Player.health` 但当前无伤害来源；背包仅 12 格 + 无拖拽 / 整理 / 使用；快捷栏 1–8 为背包格位，斧 / 镐 / 矛 / 剑仅为 `HudIcon` 预留字形接口，当前没有工具物品，不显示为已拥有；移动端 / 触屏未适配。
- **其他**：240 个资源点仍各自独立 `MeshInstance3D`；巨石 / 祭坛等保留低模结构（祭坛未换贴图）；`CloudSea` / 云雾为无光照卡片；`_add_boulder` 为平滑椭球叠块，未做真实裂隙 / 破碎几何；景深为相机后处理，软渲染下更慢。
