# 版本交付说明

本目录保存每个合并版本的交付说明。每次合并后，调度台在这里新增一份 `<版本号>.md`，更新下方「版本索引」和仓库根目录 `README.md` 的「查看最新版本」入口，再把说明整理成群消息直接转发。

## 版本索引

| 版本 | 日期 | 说明 |
| --- | --- | --- |
| [v0.1.2-build1](v0.1.2-build1.md) | 2026-12-19 | 当前样例：Windows 可执行包导出配置、构建获取方式与版本交付说明 |

## 调度台每次合并后的步骤

1. 按要求收尾 `VERSION`（去掉 `-build<N>`）并打 tag。
2. 复制下方「交付说明模板」，新建 `docs/releases/<版本号>.md`，填写版本号、变更、打开/运行方式、截图或录屏、构建获取方式与已知限制。
3. 在装有 Godot 4.8 与 Windows 导出模板的机器上运行 `./scripts/export-windows.sh`（可用 `GODOT_BIN=/path/to/godot` 指定 Godot）。把 `build/fellows-<版本号>-windows-x86_64.zip` 上传为 GitHub Release 附件，**不要提交进 Git**；同时记录 SHA-256。
4. 在交付说明的「验收结论（调度台填写）」中填写验收人、验收日期、结论与备注。
5. 更新本文件版本索引与 `README.md` 的「查看最新版本」入口。
6. 按交付说明里的「版本、改了什么、验收结果、截图或录屏、构建获取方式」整理群消息并转发；需要时把构建 zip 发群文件。

### 导出环境准备（可复现）

- Godot 4.8-stable 标准版（无需 .NET）：从 Godot 官方发布页下载。
- Windows 导出模板：下载 `Godot_v4.8-stable_export_templates.tpz`，解压后把其中的 `windows_release_x86_64.exe`、`windows_debug_x86_64.exe` 与 `version.txt` 放到 `~/.local/share/godot/export_templates/4.8.stable/`（Linux/macOS）或 `%APPDATA%\Godot\export_templates\4.8.stable\`（Windows）。
- 执行 `./scripts/export-windows.sh`，产物在 `build/`：可执行文件、zip 包与 `.sha256` 校验文件。

## 交付说明模板

复制到 `docs/releases/<版本号>.md` 后填写：

```markdown
# Fellows <版本号> 交付说明

- 版本号：`<版本号>`（合并收尾后为 `<终版版本号>`）
- 构建日期：<YYYY-MM-DD>
- 基线：`<上一版本号>`

## 改了什么

- <变更条目，按模块列出>

## 怎么打开/运行

### Windows 可执行包（推荐给群成员）

1. 下载 `fellows-<版本号>-windows-x86_64.zip`，获取方式见下方「构建获取方式」。
2. 解压后双击 `fellows-<版本号>-windows-x86_64.exe`。
3. 系统要求：Windows 10/11 64 位，支持 OpenGL 3.3 的显卡驱动（GL Compatibility）。

### 从源码运行

1. 安装 Godot 4.4 或更高版本（标准版即可；本次导出使用 Godot 4.8-stable）。
2. `godot --headless --path . --import`
3. `godot --path .`

### 操作

- `W` / `A` / `S` / `D`：相对相机朝向移动角色
- 鼠标移动：转动第三人称视角
- `Esc`：释放鼠标；鼠标左键：重新捕获鼠标

## 运行截图或录屏

![<截图说明>](<相对路径或链接>)

<截图/录屏来源与场景说明>

## 构建获取方式

- GitHub Release 附件：<链接>
- SHA-256：`<sha256>`
- 本地复现：`./scripts/export-windows.sh`（产物在 `build/`，不提交进 Git）

## 已知限制

- <限制条目，例如未实机验证的平台、签名、占位资产、尚未实现的功能>

## 验收结论（调度台填写）

| 项目 | 内容 |
| --- | --- |
| 验收人 | 待填写 |
| 验收日期 | 待填写 |
| 验收结论 | 待验收 |
| 备注 | 待填写 |
```
