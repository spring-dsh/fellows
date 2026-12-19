# Fellows

多人协作开发项目。由 super agent（二春）承接开发，飞书群内多人分派任务。

## 查看最新版本

当前最新版本为 **v0.1.2-build1**，版本交付说明（版本号、改了什么、怎么打开/运行、运行截图、已知限制与 Windows 可执行包获取方式）见 [docs/releases/v0.1.2-build1.md](docs/releases/v0.1.2-build1.md)。

- 群成员：打开上面的交付说明，按「怎么打开/运行」操作即可。
- 调度台：每次合并后按 [版本交付说明模板](docs/releases/README.md) 新增当前版本说明、更新本入口与版本索引，即可直接转群。

## 协作方式

- 在飞书群里 **各自发新消息** @二春 派活，不要互相回复（回复会并进同一个话题 = 同一个任务）
- 一个任务 = 一个话题 = 一张工单 = 一个独立 worktree
- 分工按**文件/模块**切分，避免两人改同一批文件

## 版本号

`v<大>.<小>.<零星>-build<N>`，规则同至管家 Android 项目。

## 运行方式（Godot 4）

工程使用 Godot 4（GL Compatibility 渲染器，占位资产，无需额外资源包）。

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
- `Esc`：释放鼠标；鼠标左键：重新捕获鼠标

### 当前场景

`scenes/main.tscn` 为唯一主场景：一块 40×40 的占位地面、若干占位方块（参照物）、一个可移动角色（`scenes/player.tscn`，WASD + 鼠标控制第三人称相机）、方向光和提示文字。

![主场景运行截图（占位资产）](docs/screenshots/main-scene.png)

### 目录

- `project.godot`：Godot 工程配置与输入映射
- `scenes/main.tscn`：主场景（地面、参照物、角色、灯光、界面提示）
- `scenes/player.tscn`：角色与第三人称相机
- `scripts/player.gd`：角色移动与视角控制
- `export_presets.cfg`：Windows 桌面导出预设（单文件内嵌 PCK）
- `scripts/export-windows.sh`：按当前 `VERSION` 导出 Windows 构建包的可复现脚本
- `docs/releases/`：版本交付说明模板与各版本交付说明

### 当前范围

垂直切片基线只包含占位地面与可操作角色；建造、战斗、Boss、联机、生存数值与多 biome 后续单独开单，本阶段不使用美术/音频资产包。
