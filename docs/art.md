# 风格验证版美术说明：v0.1.9（Forward+ / 贴图 / 密林英雄区 / 行者 / HUD）

本轮（v0.1.9-build1）是「风格验证版」：以公子给定的 4 张参考图（`ref1_forest` / `ref2_camp` / `ref3_volcanic` / `ref4_fox`，本机只读）为目标观感，验证写实向、细节密集、有氛围的 3D 生存游戏画面 + 参考图同款完整 HUD 能否实现。重点交付 **招摇林英雄区（清晨林间小路）+ 行者 + 参考图同款 HUD**，并把新体系（贴图 / 光照）套到现有五个地标区；不做全游戏重做，也不做建造 / 合成 / 工具 / 装备 / 战斗 / 怪物 / Boss / 存档 / 联机。

- **渲染器**：GL Compatibility → **Forward+（Vulkan）**；Windows 导出沿用工程设置，同样走 Forward+（需支持 Vulkan 的显卡与驱动）。
- **唯一外部素材**：甲方提供的 6 张 AI 生成贴图（`assets/textures/`，1024×1024，无版权问题）：`bark_conifer` / `ground_forest` / `rock_moss` / `leather_cloth` / `grass_meadow` / `ground_sand`。其余贴图（植被图集、云 / 雾 / 纸纹 / 水 / 瀑布 / 粒子、HUD 图标）仍为运行时程序化生成或 `_draw()` 绘制，未引入其它现成资源包。
- **不变项**：seed `20261223`、五地标中心、出生点 X/Z、水面高度 3.0、240 资源点位置与采集数值、190 视觉树 + 50 桂树位置与数量、碰撞胶囊（0.4 / 1.8）与第三人称相机（0.4 / 1.8 / FOV 70）全部逐点保持。

## 文件与入口

| 文件 | 作用 |
| --- | --- |
| `project.godot` | 渲染器切换 `forward_plus`，MSAA 4x + FXAA + Debanding，4096 阴影贴图、体积雾 volume 128；新增 `hotbar_7/8` 与 `toggle_backpack`（Tab）输入 |
| `scenes/main.tscn` | Forward+ Environment（ACES / SSAO / glow / 体积雾 / 距离雾 / 色彩调整）；晨光太阳（4 级 PSSM、体积光能量）；HUD 顶部提示改为居中细字 |
| `assets/textures/*.jpg`（新） | 6 张甲方 AI 贴图（唯一外部素材） |
| `scripts/visuals/ai_textures.gd`（新） | 6 张贴图缓存加载（缺失时返回 null） |
| `scripts/visuals/terrain.gdshader` | 地形：4 张 AI 地表贴图按世界空间权重混合（草甸 / 林下 / 沙地 / 苔石）+ 招摇林土路（`ground_forest`）+ 顶点色亮度校正 + 顶点 AO + 轻量纸纹 |
| `scripts/terrain/terrain_splat.gd`（新） | 烘焙 512×512 splat（R 林 / G 草甸 / B 石滩 / A 山岩）与土路遮罩；`PATH_POINTS`（避让 190 树与 240 资源点）与 `near_path()` |
| `scripts/visuals/rock.gdshader`、`rock_material.gd`（新） | 苔石三平面采样 `rock_moss`（崖壁 / 石滩 / 潭边 / 路边岩 / 铜矿露头 / 可采石块 / 燧石） |
| `scripts/visuals/glow.gdshader`、`glow_material.gd`（新） | 青蓝 HDR 自发光矿脉 / 晶簇 + 呼吸闪烁（配合 Forward+ glow） |
| `scripts/visuals/sunbeam.gdshader`（新） | 加法混合斜向光柱卡片（边缘柔化 / 尘埃条带 / 缓慢漂移） |
| `scripts/visuals/foliage.gdshader`、`foliage_visuals.gd` | 新增 `bark_tex` 树皮柱面采样 + 苔藓混色（林间树专用材质）；高大针叶树（10.6m 基础 ×1.45–2.25 → 15–25m）；蘑菇丛 / 垂挂藤蔓网格；调暗叶色 |
| `scripts/terrain/qingqiu_terrain.gd` | 190 树全部加高（针叶 15–25m，其它 11–19m 左右）；林下蕨 / 灌木 / 草加密；蘑菇 / 藤蔓；土路苔石；英雄区铜矿露头（发光矿脉 + 2 点光）；3 盏体积光 SpotLight + 4 张光柱卡 + 3 处暖色落点补光；岩石改苔石材质；巨树 / 桂树用树皮材质 |
| `scripts/gathering/resource_visuals.gd`、`gatherable.gd` | 石块 / 燧石 / 铜矿改苔石材质与圆润岩体；10 处铜矿露头加 `GlowVeins`（发光矿脉 / 晶簇）与 `GlowLight` 点光 |
| `scripts/visuals/player_visual.gd`、`character.gdshader` | 行者重做：连帽斗篷、分层皮甲与斜挎绑带、背后长剑、右后腰小竹篓、木矛；`leather_cloth` 局部三平面采样；保留动画枢轴与动作 |
| `scripts/inventory/inventory.gd`、`inventory_ui.gd`（重写） | 8 格快捷栏 + 12 格背包（20 格）；HUD 合并为单个 CanvasLayer：等级 / 坐标 / 圆形小地图 / 四条状态 / 8 格快捷栏 / 目标 / Tab 背包 / 提示 / 飘字 |
| `scripts/ui/`（新） | `minimap.gdshader`、`minimap_baker.gd`（地形俯视底图 512×512 烘焙）、`hud_bars.gd`（四条状态）、`hud_icon.gd`（7 种物资程序化图标） |
| `scripts/player.gd` | 新增满值 `health / max_health`（120）供 HUD 生命条读取；移动 / 相机逻辑不变 |
| `scripts/gathering/gathering_system.gd` | `HOTBAR_ACTIONS` 6 → 8（保留 1–6，新增 7/8） |
| `docs/gathering.md`、`docs/terrain.md`、`README.md`、`VERSION` | 同步 8 快捷栏 / Tab 背包 / Forward+ 说明；`VERSION` = `v0.1.9-build1` |

## 1. 渲染器与光照

- **Forward+ / Vulkan**：`rendering_method = "forward_plus"`（含 mobile）；`--rendering-method forward_plus --rendering-driver vulkan` 验证通过（Xvfb + Mesa llvmpipe / Vulkan 1.4）。Windows 导出使用同一工程渲染器，需 Vulkan 显卡驱动。
- **Environment**：ACES tonemap（曝光 0.90，white 6.0）、**SSAO**（radius 2.4 / intensity 2.6 / power 1.8，光照影响 0.35）、**Glow**（阈值 1.15，levels 2–5，intensity 0.55，additive）、**体积雾**（density 0.005、anisotropy 0.62、length 70、ambient inject 0.15，带时间重投影）、距离雾（density 0.0008，太阳散射 0.22）、色彩调整（亮度 0.98 / 对比 1.10 / 饱和 1.03）。
- **抗锯齿**：4x MSAA + FXAA + Debanding（TAA 关闭以避免软渲染拖影与性能开销）。
- **太阳**：`DirectionalLight3D rotation (-30, -52, 0)`，暖晨光 `(1.0, 0.88, 0.72)`、能量 1.15、`light_volumetric_fog_energy 1.4`，4 级 PSSM 4096 阴影（split 0.12 / 0.28 / 0.55，混合分割，最远 240m，shadow opacity 0.82）。
- **晨光光柱 / 光柱层次**：
  - 3 盏 `SpotLight3D`（`SunShaftForestA/B`、`SunShaftMeadow`，带阴影，`light_volumetric_fog_energy` 2.8–4.0）参与体积雾散射；
  - 4 张显式加法混合光带卡片（`SunBeamForestA/B/C`、`SunBeamMeadow`，`sunbeam.gdshader`：UV 边缘柔化、顶部强 / 底部散、尘埃条带漂移），保证在密林里也能读到斜向光柱；
  - 3 处暖色 `OmniLight3D` 落点补光（`SunPatchForest` / `SunPatchForestB` / `SunPatchMeadow`，无阴影）照亮小路、蕨类、铜矿露头与行者。
- 保留原有 `ForestMistLow/High` 等 8 层雾面与 72 + 52 个柔边云团，并保留 `PostFX`（纸纹降低强度，仍在 3D 与 HUD 之间）。

## 2. 贴图来源与使用

| AI 贴图（1024×1024） | 使用位置 | 说明 |
| --- | --- | --- |
| `bark_conifer.jpg`（针叶树皮 + 苔藓） | 190 棵视觉树 / 巨树 / 50 棵可砍桂树的树干与枝干 | `foliage.gdshader` 按柱面展开（atan2）镜像采样 + 顶点色着色 + 程序化苔藓斑块；树皮材质 `bark_strength 0.88` |
| `ground_forest.jpg`（松针 / 落叶 / 土 / 苔） | 招摇林地面 + 林间土路 | 地形 splat 的森林权重 + 路径遮罩（中心压暗、边缘碎叶过渡），土路额外压暖偏湿 |
| `rock_moss.jpg`（苔石） | 瀑布崖体、石滩岩、潭边岩、土路旁苔石、铜矿露头、可采石块 / 燧石 / 铜矿 | `rock.gdshader` 世界空间三平面采样，按顶点色亮度校正明度，保留岩石 / 苔藓色调 |
| `leather_cloth.jpg`（缝线皮革 / 布料） | 行者全身皮革 / 布料 | `character.gdshader` 局部空间三平面镜像采样：暖色皮革区域直接贴图着色，冷色布料保留亮度细节；叠加原有布料细噪声 / 编织纹 |
| `grass_meadow.jpg`（草甸草） | 草甸 / 出生点附近 / 林下 / 山脚地面 | 地形 splat 的草甸权重；石滩 / 水边仍按权重混沙地 |
| `ground_sand.jpg`（沙地） | 石滩 / 浅滩 / 水边 | 地形 splat 的石滩权重 |

- 非无缝贴图统一用**镜像平铺**（`abs(fract(uv*0.5)*2-1)`）隐藏接缝；地形 splat 为 1m/px（512×512 覆盖 512m），路径遮罩单独 512×512。
- 程序化贴图继续保留：512×256 植被图集（阔叶 / 松针 / 竹叶 / 草叶 / 蕨叶 / 高草 / 阔叶 B / 草叶 B）、柔边云团 128×128、径向雾片、粒子柔边、纸纹 256×256；全部 ≤512。

## 3. 地形与招摇林英雄区

### 3.1 土路

- `TerrainSplat.PATH_POINTS` 为一条 13 控制点折线，自招摇林南缘 `(-110,-127)` 蜿蜒到 `(-74,-69)`，穿过英雄区 `(-82.2,-85.3) → (-80.8,-82) → (-79.8,-78)`；路径中心距最近视觉树干约 2.0m、距最近资源点约 2.2m（验证见第 7 节），不会穿过树干或资源点。
- 土路遮罩烘焙为 512×512（1m/px）：半宽约 1.55m，叠加低频噪声做出不规则踩踏边，两端 6m 渐隐；地形 Shader 用 `ground_forest` 贴图压暖偏湿混入，中心略暗、边缘保留碎叶。
- 草 / 蕨 / 灌木 / 蘑菇 / 路边岩的布置会避让路径（`TerrainSplat.near_path`），保证路面干净。

### 3.2 高大针叶林与林冠

- 76 棵针叶树（`ForestTrees`，MultiMesh）改为新网格：基础高约 10.6m，9 边锥形树干（底部 0.54m 收至 0.05m，`bark_conifer` 树皮）+ 8 层松针叶卡（每层 4 张交叉卡 + 深色核心）+ 4 根下部枯枝；场景按 1.45–2.25 纵向缩放 → **实测 16.0–25.1m**（平均约 20m），X/Z 位置逐点不变。
- 其余 3 种树形（阔叶团簇 / 伞盖古木 / 虬枝老松，共 114 棵）纵向放大到 1.55–2.55 倍（约 11–19m），同样使用树皮材质，共同形成林冠遮蔽与雾化层次；50 棵金黄可砍桂树位置 / 数量与采集数值不变（树皮材质同步）。
- 叶色调暗为深墨绿（5 级），避免阳光直射下泛黄荧光；风摆保留（树高更大的叶卡摆动仍按高度归一）。

### 3.3 林下密铺

| 节点 | 数量（v0.1.8 → v0.1.9） | 单实例三角 | 合计三角 |
| --- | --- | --- | --- |
| `ForestFerns` 蕨类 | 620 → **1,750** | 18 | 31,500 |
| `ForestShrubs` 灌木 | 310 → **570**（林下 520 + 草甸 50） | 86 | 49,020 |
| `ForestGrass` 林下草 | 5,500 → **9,000** | 6 | 54,000 |
| `ForestMushrooms` 蘑菇丛（新） | **300**（4 朵/丛，程序化实体几何） | 112 | 33,600 |
| `ForestVines` 垂挂藤蔓（新） | **227**（0–2 条/树，细茎 + 叶卡） | 60 | 13,620 |
| `BambooGrove` 竹海 | 168（不变） | 278 | 46,704 |
| `MeadowGrass` / `MeadowGrassNear` | 15,500 / 8,500（不变） | 6 | 144,000 |
| 小花 4 色 | 480（不变） | 28 | 13,440 |

### 3.4 路边岩石与铜矿露头

- `ForestPathRocks`：沿土路两侧 34 处苔石（合并网格 1,407 三角，`rock_moss` 材质），含主石 + 伴石 + 碎石。
- **英雄区路旁铜矿露头** `HeroCopperOutcrop`（位于 `(-78.35, -83.85)`，距土路约 3.2m，在英雄区视角右侧）：5 组圆润苔石叠块 + 2 块小岩（`rock_moss`）+ 青蓝发光矿脉折线（6 条贴面光带）+ 6 根晶柱（`GlowMaterial.get_cyan()` / `glow.gdshader`：HDR 自发光 + 呼吸闪烁）+ 2 盏青蓝 `OmniLight3D`（能量 0.45 / 0.22，无阴影）+ 1 盏专属青色点光；岩石本体保持苔石色，主要靠矿脉 / 晶体发光与 glow 泛光。
- 10 处可采铜矿露头（`Gatherable`）全部升级为圆润苔石岩体 + `GlowVeins` 发光矿脉 / 晶簇网格 + `GlowLight` 青蓝点光（能量 0.55，range 5m），采集逻辑 / 位置 / 4 次 ×4 产出不变。
- 瀑布崖体 / 石滩岩 / 潭边岩全部换 `rock_moss` 苔石材质；峰顶祭坛与漂木仍用原顶点色材质。

### 3.5 其他地标对齐新体系

- 地表四张 AI 贴图按世界权重覆盖全部五地标区：草甸 `grass_meadow`、石滩 `ground_sand`、林下 `ground_forest`、青丘山与陡坡 `rock_moss`；顶点色仍保留五地标色板区分并用于贴图明度校正。
- 出生点 / 草甸 / 飞瀑潭 / 青丘山共享新光照（ACES / SSAO / glow / 体积雾 / 暖晨光）、苔石与更密的植被层次；草甸加了 1 处光柱与落点补光。

## 4. 行者

- **形体**（18 个网格部件，约 **4,882 三角**，v0.1.8 为 4,265）：
  - 加入**连帽斗篷**：兜帽布壳（头顶 / 后脑 / 两侧护耳 / 额前帽檐 / 兜帽尖 + 皮革帽缘包边）、肩头披肩 + 两节披风（从肩到膝上，盖住后背，破损下摆），保留 `CapePivot1/2` 两节摆动；
  - **分层皮甲**：胸甲 / 腹甲 / 背甲 + 圆角胸片 + 甲片边缘 + 缝线 + 金属铆钉；肩甲双层叠片 + 金属扣；腰带 + 金属扣 + 腰侧皮囊 + 玉佩 + 朱砂腰带；胸背斜挎皮带（前后交叉）；
  - **背后长剑**（`SwordMesh`）：斜跨后腰到右肩，含深色皮革剑鞘、金属鞘口 / 鞘尾、两道皮箍、护手、缠皮剑柄、圆头、固定皮带；木矛保留并保留矛缨（原有采集动画用）；
  - 原编织斗笠替换为兜帽，竹篓缩小成右后腰小竹篓行囊（保留 `BasketMesh` 节点名与竹编细节、葫芦水壶、卷布）；
  - 色调改为深苔绿斗篷 + 棕皮革 + 暗色布衣，皮革 / 布料整体提亮，保证林下与背光面仍可读。
- **材质**（`character.gdshader`）：`leather_cloth` 局部三平面镜像采样（暖色皮革直接贴图着色，冷色布料保留亮度细节）+ 布料细噪声 / 编织纹 + 纸纹颗粒 + 轻微掠射暗边；**移除内置 RIM 与自发光轮廓**（Forward+ 下会让低模背面 / 掠射面整片泛白，已实测并修复）。
- **动画**：节点式动画全部保留并适配新部件：待机呼吸、走路膝盖弯曲 / 重心起伏、跑步节奏、采集俯身、披风两节 / 腰带垂布 / 矛缨 / 兜帽挂饰摆动；`player.gd` 的移动 / 相机 / 碰撞逻辑未改（仅新增 `health / max_health`）。

## 5. HUD（参考图风格，合并为单层）

`InventoryUI` 仍是 `scenes/main.tscn` 中唯一的 HUD CanvasLayer（原背包 / 快捷栏 UI 重写为新 HUD，不再叠两层；顶部操作提示改为屏幕顶部居中细字）：

| 区域 | 内容 |
| --- | --- |
| 左上 `PlayerPanel` | `行者` + `Lv.1` + 分隔线 + 实时 `坐标: X, Z`（每帧读取 `Player.global_position`） |
| 右上 `MinimapWrap` | 168×168 圆形小地图：`minimap_baker.gd` 用地形加密高度 + splat + 路径权重 + 190 个树点烘焙 512×512 俯视底图；`minimap.gdshader` 以玩家为中心裁剪（zoom 0.20，北朝上）、边缘压暗、双层圆环 + 四向刻度 + 指针随 `player.rotation.y` 旋转；顶部 `N` 标 |
| 左下 `StatusPanel` | `HudBars` 四条：生命 / 体力 / 饥饿 / 水分，程序化图标 + 半透明底槽 + 彩色填充 + 数值文本；**生命读取 `Player.health / max_health`（120/120）**，体力 / 饥饿 / 水分静态占位 95/100、80/100、70/100 |
| 底部居中 `HotbarPanel` | **8 格快捷栏**：程序化 `_draw()` 图标（桂木 / 桂果 / 石头 / 葛麻 / 祝余 / 燧石 / 铜矿石）、数量（`×N`）、按键数字 1–8；选中格金色描边；`1`–`8` 键切换（保留 `1`–`6`，新增 7/8） |
| 右下 `ObjectivesPanel` | `目标` + `◆ 探索 招摇林` + `◆ 收集 桂木 ×5`（静态占位）+ 键位提示 `Tab 背包 · 1–8 切换` |
| 背包 `BackpackPanel` | 4×3 共 12 格，默认隐藏，**`Tab` 开关**；图标 + 名称缩写 + 数量；超出 8 格快捷栏的堆叠进入背包；满格提示「背包已满」保留 |
| 提示 / 飘字 | 底部居中交互提示胶囊（`按 E 采集 …` / `采集中…`）+ 采集入包飘字（如 `+桂木 ×1`） |

- 样式：半透明深色底（`rgba(0.035,0.05,0.045,0.58–0.78)`）+ 1px 暖金细描边 + 7px 圆角，系统 CJK 字体（Noto Sans CJK SC / 微软雅黑 / 苹方等）；不遮画面中心。
- 背包数据：`HOTBAR_SIZE = 8`、`BACKPACK_SIZE = 12`（共 20 格，原 18 格）；同种物品自动堆叠上限 50 不变；`1`–`8` 均高亮选中。
- 小地图为静态俯视烘焙（玩家指针 / 朝向实时更新），不显示动态资源点标记。

## 6. 性能数据

测试环境：Linux，Godot **4.8-stable**，**Forward+ / Vulkan（Mesa llvmpipe 软件渲染，Vulkan 1.4.318）**，Xvfb，**非真实显卡**；1280×720 与 1920×1080（Xvfb :98）各跑一次 `metrics_style_proof.gd`。

### 启动与烘焙耗时（1280×720，软件渲染环境）

| 项目 | 实测 |
| --- | --- |
| 地形生成器初始化（129² 布局 + 251² 加密高度） | ≈ 171 ms |
| 地形渲染网格构建（63,001 顶点平滑法线 / 顶点色 / AO + 索引） | ≈ 433 ms |
| 程序化 + 地形贴图首次烘焙（植被图集 + splat + 路径遮罩） | ≈ 1,130 ms |
| 主场景构建（`add_child(main)`，含地形 / 碰撞 / 远山 / 云雾 / 植被 / 露头 / 光柱 / 角色 / 240 资源 / HUD / 小地图烘焙） | ≈ 2,924 ms |

> 小地图 512×512 俯视底图在 HUD `_ready` 中额外烘焙一次（262k 次 `surface_height` 采样 + 图像合成，未单独计时，包含在主场景构建时间内）。软渲染下首帧着色器编译另需数十秒。

### 场景三角与实例（`metrics_style_proof.gd`，1280×720）

| 项目 | 实例数 | 单实例三角 | 合计三角 |
| --- | --- | --- | --- |
| 地形 `TerrainMesh` | 1 | 125,000 | 125,000 |
| 针叶树 `ForestTrees`（新网格） | 76 | 200 | 15,200 |
| 阔叶树 `ForestTreesClusters` | 38 | 176 | 6,688 |
| 伞盖古木 `ForestTreesUmbrella` | 38 | 208 | 7,904 |
| 虬枝老松 `ForestTreesPines` | 38 | 234 | 8,892 |
| 可砍桂树 | 50 | — | ≈ 37,000（与 v0.1.8 同网格） |
| 竹海 `BambooGrove` | 168 | 278 | 46,704 |
| 蕨类 `ForestFerns` | 1,750 | 18 | 31,500 |
| 灌木 `ForestShrubs` | 570 | 86 | 49,020 |
| 林下草 `ForestGrass` | 9,000 | 6 | 54,000 |
| 蘑菇 `ForestMushrooms` | 300 | 112 | 33,600 |
| 藤蔓 `ForestVines` | 227 | 60 | 13,620 |
| 草甸 / 近景草 `MeadowGrass` / `Near` | 15,500 / 8,500 | 6 | 93,000 / 51,000 |
| 小花 4 色 | 480 | 28 | 13,440 |
| 芦苇 `PondReeds` | 190 | 74 | 14,060 |
| 路边苔石 `ForestPathRocks` | 1 | 1,407 | 1,407 |
| 远山 `DistantMountains` | 1 | 3,336 | 3,336 |
| 柔边云团 `CloudSea` / `MountainClouds` | 72 / 52 | 8 | 576 / 416 |
| 行者（18 个网格部件） | 18 | — | 4,882 |
| 其余（露头 / 岩石 / 祭坛 / 资源点 / 铜矿发光网格等） | — | — | 其余 |

**`metrics_style_proof.gd` 统计：约 647,825 三角 / 319 个网格实例**（含 240 资源点、铜矿发光网格、祭坛、岩石、参照物与 4,882 三角行者）；地形本身 **125,000 三角**（≤ 13 万预算）。场景计数：190 棵树 / 33,000 丛草 / 480 朵花 / 240 个资源点。

### 渲染统计与软件渲染帧率

| 分辨率 | draw calls | primitives | objects | 平均帧率（llvmpipe） | 平均帧时 |
| --- | --- | --- | --- | --- | --- |
| 1280×720 | **280** | **1,704,504** | 742 | **≈ 1.41 fps** | ≈ 707 ms |
| 1920×1080 | **280** | **1,704,504** | 742 | **≈ 1.05 fps** | ≈ 949 ms |

- 与 v0.1.8 GL Compatibility（1280×720：draw calls 411 / primitives 1,153,436 / 4.9 fps）相比：三角增加约 12.8 万（林下加密、蘑菇 / 藤蔓、高树），draw calls 因 Forward+ 批处理下降，但 **Forward+ 的 SSAO / glow / 体积雾 / 4x MSAA / 3 盏阴影聚光在软件渲染下代价很高**，所以 llvmpipe 帧率明显低于 GL Compatibility；软件渲染帧率只做记录，不代表真实显卡。
- **1080p 真实中端显卡 60fps 未在本环境实测**（无硬件 GPU）：本机仅有 llvmpipe 软渲染。场景约 64.8 万三角、1280×720 下 280 draw calls / 170 万 primitives（含阴影与多 pass 统计）；真机 60fps 目标需验收方在 Vulkan 独显 / 中端显卡上确认。若性能吃紧可优先降草 / 蕨密度、关闭体积雾或减少阴影聚光 / 降到 MSAA 2x。

## 7. 不变项与兼容性验证

自动化校验脚本 `verify_style_proof.gd` 在 **Xvfb + Forward+（Vulkan / llvmpipe）** 下运行，**144 项全部通过**（0 失败）；另做 `--headless --path . --import` 与 `--headless --path . --quit-after 5` 无脚本 / 资源错误。

- **渲染与光照**：项目渲染器 `forward_plus`、运行时 `forward_plus` + `vulkan`；MSAA 4x / FXAA / Debanding；ACES / SSAO / glow / 体积雾 / 距离雾开启；太阳 4 级 PSSM 阴影 + 体积光能量；3 盏体积光 SpotLight / 4 张光柱卡 / 3 处落点补光；6 张 AI 贴图均 1024×1024 加载；地形 Shader 绑定 splat / path / 4 张地表贴图。
- **不变项**：seed `20261223`、水面高度 3.0、五地标中心、出生点 X/Z (100,110) 且落在加密表面；地形 125,000 三角 / 碰撞 125,000 面；碰撞胶囊 0.4 / 1.8 / 偏移 (0,0.9,0)；相机 pivot (0,1.4,0)、相机 (0,0.6,5)、旋转 (-0.20944,0,0)、FOV 70。
- **布局逐点对比 v0.1.8**：240 个资源点（类型 / X / Z / 采集次数 / 每次与最终产出 / 物品 / 额外产出）与 190 个视觉树点 **逐点完全一致**；50 桂树 + 10 铜矿等数量一致（对比文件由 v0.1.8 `e17e065` 独立 worktree 导出）。土路距最近树 2.0m+、距最近资源 2.2m+。
- **招摇林美术**：76 棵针叶树实测高度 16.0–25.1m（均值约 20m）；蕨 1,750 / 灌木 570 / 林下草 9,000 / 蘑菇 300 / 藤蔓 227；竹海 168 / 小花 480 / 巨树 2；树 / 巨树 / 桂树使用 `bark_conifer` 材质；苔石节点（崖体 / 石滩 / 潭边 / 路边 / 露头）使用 `rock_moss` 材质；`HeroCopperOutcrop` + 发光矿脉 + 2 点光存在，10 处可采铜矿均有 `GlowVeins` + `GlowLight`；路径遮罩在英雄区有值。
- **行者**：`HeadMesh`（兜帽）、`SwordMesh`（长剑）、`SpearMesh`、`BasketMesh`、`CapePivot1/2`、`SashPivot` 存在；`character.gdshader` 已绑定 `leather_cloth` 且 `leather_strength 0.45`；4,882 三角；走路摆腿、采集俯身动画生效。
- **HUD / 功能**：HUD 节点（等级坐标 / 小地图 / 四条状态 / 8 格快捷栏 / 目标 / 背包 / 提示）齐全；小地图 512×512 烘焙 + Shader map_tex 绑定；生命条与 `Player.health` 同步（120/120），其余静态 95/80/70；`1`–`8` 选格、`Tab` 开关背包、`E` 采集石块入包 ×3（快捷栏 0 号格显示图标 + `×3`）、7 种物资图标、交互提示、入包飘字、选中高亮均通过；`WASD` 位移 > 1.5m、鼠标视角正常。
- **版本 / 文档**：`VERSION` = `v0.1.9-build1`；`docs/art.md`、`README.md` 已更新。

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
  --audio-driver Dummy --resolution 1280x720 -s verify_style_proof.gd
```

## 8. Before / After 同机位截图

- **Before**：v0.1.8（`e17e065`，独立 worktree，GL Compatibility + llvmpipe）；**After**：v0.1.9-build1 当前分支（Forward+ / Vulkan + llvmpipe）。
- 同一捕获脚本（`capture_style_proof.gd`）同一机位 / 相机参数 / 玩家 X/Z 与朝向 / HUD 初始状态；1280×720。人物近景正面面向晨光、背面背对晨光；HUD 截图为英雄区机位 + 相同物资入包（before 为 6 格快捷栏 + 常显背包，after 为 8 格快捷栏 + Tab 背包）。
- 文件位于 `docs/screenshots/art-before-<场景>-v0.1.8.png` 与 `art-after-<场景>-v0.1.9.png`。

| 场景 | Before（v0.1.8） | After（v0.1.9-build1） |
| --- | --- | --- |
| 出生点视角 | `screenshots/art-before-spawn-v0.1.8.png` | `screenshots/art-after-spawn-v0.1.9.png` |
| **招摇林英雄区（土路 + 发光矿 + 行者 + 光柱）** | `screenshots/art-before-forest-hero-v0.1.8.png` | `screenshots/art-after-forest-hero-v0.1.9.png` |
| 青丘草甸 | `screenshots/art-before-meadow-v0.1.8.png` | `screenshots/art-after-meadow-v0.1.9.png` |
| 飞瀑潭 | `screenshots/art-before-pond-v0.1.8.png` | `screenshots/art-after-pond-v0.1.9.png` |
| 青丘山远景 | `screenshots/art-before-mountain-v0.1.8.png` | `screenshots/art-after-mountain-v0.1.9.png` |
| 行者近景（正面） | `screenshots/art-before-character-front-v0.1.8.png` | `screenshots/art-after-character-front-v0.1.9.png` |
| 行者近景（背面） | `screenshots/art-before-character-back-v0.1.8.png` | `screenshots/art-after-character-back-v0.1.9.png` |
| HUD 全图（含已采物资快捷栏） | `screenshots/art-before-hud-v0.1.8.png` | `screenshots/art-after-hud-v0.1.9.png` |
| HUD 背包面板（Tab 开关，After 补充） | — | `screenshots/art-after-hud-backpack-v0.1.9.png` |

![Before 招摇林英雄区（v0.1.8：青绿低模 / 无土路 / 无发光露头 / 旧 HUD）](screenshots/art-before-forest-hero-v0.1.8.png)

![After 招摇林英雄区（v0.1.9-build1：土路 + 高大针叶林 + 青蓝发光铜矿露头 + 晨光光柱 + 行者 + 新 HUD）](screenshots/art-after-forest-hero-v0.1.9.png)

![Before 出生点（v0.1.8）](screenshots/art-before-spawn-v0.1.8.png)

![After 出生点（v0.1.9-build1：Forward+ 晨光 + 草甸贴图 + 新 HUD）](screenshots/art-after-spawn-v0.1.9.png)

![Before 行者近景正面（v0.1.8：编织斗笠 / 赭石衣）](screenshots/art-before-character-front-v0.1.8.png)

![After 行者近景正面（v0.1.9-build1：连帽斗篷 / 分层皮甲 / 皮甲绑带 / 木矛）](screenshots/art-after-character-front-v0.1.9.png)

![Before 行者近景背面（v0.1.8）](screenshots/art-before-character-back-v0.1.8.png)

![After 行者近景背面（v0.1.9-build1：斗篷 / 背后长剑 / 小竹篓 / 木矛）](screenshots/art-after-character-back-v0.1.9.png)

![Before HUD（v0.1.8：6 格快捷栏 + 常显背包）](screenshots/art-before-hud-v0.1.8.png)

![After HUD 全图（v0.1.9-build1：小地图 / 生命四条 / 8 格快捷栏图标 / 目标 / 提示）](screenshots/art-after-hud-v0.1.9.png)

![After HUD 背包面板（Tab 开关）](screenshots/art-after-hud-backpack-v0.1.9.png)

![After 青丘草甸（v0.1.9-build1）](screenshots/art-after-meadow-v0.1.9.png)

![After 飞瀑潭（v0.1.9-build1）](screenshots/art-after-pond-v0.1.9.png)

![After 青丘山远景（v0.1.9-build1）](screenshots/art-after-mountain-v0.1.9.png)

## 9. 已知限制

- **真实显卡 1080p 60fps 未实测**：本环境只有 llvmpipe 软件渲染（Forward+ 1280×720 约 1.41 fps；1920×1080 见上表），不能代表真实 GPU；场景约 64.8 万三角、Forward+ 下 1280×720 约 280 draw calls / 170 万 primitives（含阴影 / 多 pass），需验收方在 Vulkan 显卡上确认 60fps。
- **Forward+ 需要 Vulkan**：Windows 10/11 需支持 Vulkan 的显卡与驱动；仅支持 OpenGL 的旧机器 / 部分远程桌面环境无法启动或退回失败。导出预设沿用工程 Forward+ 设置，未针对低端设备提供 GL Compatibility 回退开关。
- **软件渲染帧率低**：llvmpipe 下 Forward+ 的 SSAO / glow / 体积雾 / 4x MSAA / 3 盏阴影聚光开销显著；截图捕获在软渲染下约 1–2 分钟启动 + 每张数秒。可在低端设备降低 MSAA、关闭体积雾或减少阴影聚光。
- **树 / 植被仍为交叉叶卡**：高大针叶树 15–25m 只有 76 棵；其余 3 种树形是拉高的阔叶 / 伞盖 / 老松叶卡树（约 11–19m），近看仍是卡片平面，无 LOD / 无体积树冠；蘑菇 / 藤蔓为程序化低模实体 / 卡片。
- **贴图非严格无缝**：6 张 AI 贴图用镜像平铺 + 多尺度混合遮盖接缝，俯视或贴面近看仍可能察觉重复；地形 splat 为 1m/px，土路边缘靠噪声 + 插值柔化。
- **铜矿露头**：发光矿脉 / 晶簇为程序化几何 + HDR 自发光 + 点光，并非 PBR 矿石；点光无阴影；10 处铜矿各带 1 盏点光 + 1 个发光网格，draw call 略增。
- **水 / 瀑布**：水面仍为流动噪声法线 + 菲涅尔 + 烘焙岸边泡沫 mask 的平面（无真实反射 / 折射）；瀑布为三层曲线 Shader 面片 + 白沫 + 粒子，非流体模拟。
- **行者仍为节点式程序化动画**：无骨骼蒙皮 / 布料物理；皮革贴图用局部三平面采样而非 UV 展开；背光面偏暗（已提亮但深色斗篷仍显暗）；长剑为背部装饰（不参与战斗），木矛保留用于采集姿态；竹篓缩小为右后腰小行囊。
- **HUD**：小地图为静态俯视烘焙底图（仅玩家指针 / 朝向实时，无动态资源点 / 任务标记，不旋转地图）；等级 / 目标文字 / 体力 / 饥饿 / 水分是静态占位，生命条虽绑定 `Player.health` 但当前无伤害来源；背包仅 12 格 + 无拖拽 / 整理 / 使用；快捷栏为 8 格、按键 1–8（保留 1–6，新增 7/8）；移动端 / 触屏未适配。
- **其他**：240 个资源点仍各自独立 `MeshInstance3D`；巨石 / 祭坛等保留低模结构（祭坛未换贴图）；远景仍为低模剪影；云团为柔边 2D 卡片。
