#!/usr/bin/env bash
# zsh 模块: apt 安装 zsh + oh-my-zsh(steeef 主题) + 默认登录 shell 切换
# 幂等: 已安装/已配置则跳过; 失败以非零码退出
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
. "$SCRIPT_DIR/lib/common.sh"

export DEBIAN_FRONTEND=noninteractive

TARGET_USER="$(caller_user)"
TARGET_HOME="$(user_home "$TARGET_USER")"
[ -n "$TARGET_HOME" ] || die "无法解析用户 $TARGET_USER 的家目录"
ZSH_RC="$TARGET_HOME/.zshrc"
OMZ_DIR="$TARGET_HOME/.oh-my-zsh"

# --- 1. 安装 zsh / curl / git（任一缺失时统一安装） ---
need_apt=0
if ! is_installed zsh; then need_apt=1; fi
if ! is_installed curl || ! is_installed git; then need_apt=1; fi
if [ "$need_apt" -eq 1 ]; then
  log_info "安装 zsh/curl/git..."
  apt-get update -qq || die "apt-get update 失败（检查网络与 apt 源）"
  apt-get install -y zsh curl git || die "zsh/curl/git 安装失败"
else
  log_info "zsh 已安装，跳过"
fi

# --- 2. oh-my-zsh 安装（非交互） ---
# 安装产物必须落在调用者家目录: sudo 场景以调用者身份执行; 直接 root 运行时以 root 安装
if [ -d "$OMZ_DIR" ]; then
  log_info "oh-my-zsh 已安装，跳过"
elif [ -f "$ZSH_RC" ]; then
  # 尊重已有配置: 安装与主题修改一并跳过，不触碰既有文件
  log_warn "~/.zshrc 已存在，尊重已有配置，跳过 oh-my-zsh 安装与主题修改"
else
  log_info "安装 oh-my-zsh..."
  if [ -n "${SUDO_USER:-}" ]; then
    su - "$TARGET_USER" -c 'RUNZSH=no sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"' \
      || die "oh-my-zsh 安装失败（网络不可达？可配置代理/镜像源后重跑）"
  else
    RUNZSH=no sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" \
      || die "oh-my-zsh 安装失败（网络不可达？可配置代理/镜像源后重跑）"
  fi
fi

# --- 3. 主题: steeef（仅 oh-my-zsh 可用且无非默认主题配置时应用） ---
if [ -d "$OMZ_DIR" ] && [ -f "$ZSH_RC" ]; then
  if grep -q '^[[:space:]]*ZSH_THEME=' "$ZSH_RC"; then
    if grep -Eq '^[[:space:]]*ZSH_THEME="?robbyrussell"?' "$ZSH_RC"; then
      sed -i -E 's/^([[:space:]]*)ZSH_THEME="?robbyrussell"?/\1ZSH_THEME="steeef"/' "$ZSH_RC"
      chown "$TARGET_USER" "$ZSH_RC"
      log_info "主题已设为 steeef"
    else
      log_info "已存在非默认主题配置，跳过主题修改"
    fi
  else
    printf '\nZSH_THEME="steeef"\n' >> "$ZSH_RC"
    log_info "主题已设为 steeef"
  fi
fi

# --- 4. 默认登录 shell 切换（显式传用户名; chsh 失败回退 usermod） ---
ZSH_BIN="$(command -v zsh)"
CURRENT_SHELL="$(getent passwd "$TARGET_USER" | cut -d: -f7)"
if [ "$CURRENT_SHELL" = "$ZSH_BIN" ]; then
  log_info "默认 shell 已是 zsh，跳过"
elif chsh -s "$ZSH_BIN" "$TARGET_USER"; then
  log_info "默认 shell 已切换为 zsh（$TARGET_USER）"
elif usermod --shell "$ZSH_BIN" "$TARGET_USER"; then
  log_info "默认 shell 已切换为 zsh（$TARGET_USER，经 usermod）"
else
  die "默认 shell 切换失败（chsh 与 usermod 均失败）"
fi

log_info "zsh 模块完成"
