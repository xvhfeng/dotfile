#!/usr/bin/env bash
set -euo pipefail

# 定义目标目录和文件路径
TARGET_DIR="$HOME/.hammerspoon"
TARGET_FILE="$TARGET_DIR/init.lua"
SOURCE_FILE="$(pwd)/hammerspoon.lua"

# 检查当前目录下是否存在源文件 hammerspoon.lua
if [[ ! -f "$SOURCE_FILE" ]]; then
  echo "错误: 当前目录 ($(pwd)) 下未找到 hammerspoon.lua 文件。"
  exit 1
fi

# 1. 如果文件夹不存在，则建立该文件夹
if [[ ! -d "$TARGET_DIR" ]]; then
  mkdir -p "$TARGET_DIR"
  echo "已创建目录: $TARGET_DIR"
fi

# 2. 如果目标文件或软链接已存在，则删除（-e 检查普通文件/目录，-L 检查失效的软链接）
if [[ -e "$TARGET_FILE" || -L "$TARGET_FILE" ]]; then
  rm -f "$TARGET_FILE"
  echo "已删除原有文件/链接: $TARGET_FILE"
fi

# 3. 创建软链接（使用绝对路径，防止链接失效）
ln -s "$SOURCE_FILE" "$TARGET_FILE"
echo "软链接创建成功: $TARGET_FILE -> $SOURCE_FILE"