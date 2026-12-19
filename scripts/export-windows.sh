#!/usr/bin/env bash
# 导出当前 VERSION 的 Windows x86_64 可执行包。
# 用法：GODOT_BIN=/path/to/godot ./scripts/export-windows.sh
# 产物写入 build/（已被 .gitignore 忽略），不要提交进 Git。
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT_BIN="${GODOT_BIN:-godot}"
EXPORT_PRESET="${EXPORT_PRESET:-Windows Desktop}"

VERSION="$(tr -d '[:space:]' < "$ROOT_DIR/VERSION")"
if [[ -z "$VERSION" ]]; then
  echo "错误：VERSION 文件为空。" >&2
  exit 1
fi

if ! command -v "$GODOT_BIN" >/dev/null 2>&1 && [[ ! -x "$GODOT_BIN" ]]; then
  echo "错误：找不到 Godot 可执行文件（$GODOT_BIN）。请安装 Godot 4.8，或通过 GODOT_BIN 指定路径。" >&2
  exit 1
fi

OUT_DIR="$ROOT_DIR/build"
BASE_NAME="fellows-${VERSION}-windows-x86_64"
EXE_PATH="$OUT_DIR/${BASE_NAME}.exe"
ZIP_PATH="$OUT_DIR/${BASE_NAME}.zip"
SHA_PATH="${ZIP_PATH}.sha256"

mkdir -p "$OUT_DIR"

echo "==> 导入工程资源"
"$GODOT_BIN" --headless --path "$ROOT_DIR" --import

echo "==> 导出 Windows 可执行文件：$EXE_PATH"
rm -f "$EXE_PATH" "$ZIP_PATH" "$SHA_PATH"
"$GODOT_BIN" --headless --path "$ROOT_DIR" --export-release "$EXPORT_PRESET" "$EXE_PATH"

if [[ ! -s "$EXE_PATH" ]]; then
  echo "错误：导出失败，未生成 $EXE_PATH。请确认已安装 Godot 4.8 的 Windows 导出模板。" >&2
  exit 1
fi

if [[ -f "${EXE_PATH%.exe}.pck" ]]; then
  echo "错误：检测到外部 .pck，导出预设应启用 embed_pck。" >&2
  exit 1
fi

echo "==> 打包：$ZIP_PATH"
rm -f "$ZIP_PATH"
zip -q -j "$ZIP_PATH" "$EXE_PATH"

echo "==> 生成校验值：$SHA_PATH"
(
  cd "$OUT_DIR"
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "${BASE_NAME}.zip" > "${BASE_NAME}.zip.sha256"
  else
    shasum -a 256 "${BASE_NAME}.zip" > "${BASE_NAME}.zip.sha256"
  fi
)

echo "完成："
ls -lh "$EXE_PATH" "$ZIP_PATH" "$SHA_PATH"
