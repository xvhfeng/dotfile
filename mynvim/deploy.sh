#!/usr/bin/env sh

######################################################################
# @author      : bgm (bgm@dazuideMacBook-Pro.local)
# @file        : deploy
# @created     : Sunday Jan 26, 2025 17:14:22 CST
#
# @description :
######################################################################


brew install ast-grep

cd ./reps/telescope-fzf-native.nvim && make

# 为 Neovim Python provider 使用独立虚拟环境，避免改动系统 Python。
python3 -m venv "$HOME/.local/share/nvim/python3-provider"
"$HOME/.local/share/nvim/python3-provider/bin/pip" install pynvim


brew install tree-sitter-cli # nvim-treesitter main 需要 CLI；完整依赖清单见 ./install
brew install lolcat
brew install bat #cat的带颜色替代品
brew install delta #git的log带颜色显示
brew install cpplint

# 设置mason安装的可执行文件到path
echo "export PATH=$HOME/.local/share/nvim/mason/bin:$PATH" >> ~/.bashrc

#install sqls
# 手工github下载，然后放置到PATH目录即可
# go install 先设置好go的国内代理
# go env -w GOPROXY=https://mirrors.aliyun.com/goproxy/,direct
# 然后再使用mason安装即可

#注意：
# mason和mason lspconfig安装的提供了格式化和lint功能
# nvim-treesitter main 需要 tree-sitter-cli，parser 由插件自动安装。
# 目前，py sql c 都ok

