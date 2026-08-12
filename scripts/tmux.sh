#!/usr/bin/env bash
# tmux 模块: apt 安装 tmux(≥3.0) + 全局配置写入
# 幂等: 已安装/已配置则跳过; 版本低于 3.0 时警告并跳过配置写入、流程继续
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
. "$SCRIPT_DIR/lib/common.sh"

export DEBIAN_FRONTEND=noninteractive

# --- 1. 安装 tmux ---
if is_installed tmux; then
  log_info "tmux 已安装，跳过"
else
  log_info "安装 tmux..."
  apt-get update -qq || die "apt-get update 失败（检查网络与 apt 源）"
  apt-get install -y tmux || die "tmux 安装失败"
fi

# --- 2. 版本校验: 低于 3.0 视为不合格，警告并跳过配置写入 ---
TMUX_MAJOR="$(tmux -V 2>/dev/null | sed -n 's/^tmux \([0-9][0-9]*\).*/\1/p')"
if [ -n "$TMUX_MAJOR" ] && [ "$TMUX_MAJOR" -ge 3 ] 2>/dev/null; then
  log_info "tmux 版本满足要求（≥3.0）: $(tmux -V)"
else
  log_warn "tmux 版本低于 3.0 或无法解析，跳过配置写入，流程继续"
  log_warn "当前版本: $(tmux -V 2>/dev/null || echo '未知')"
  exit 0
fi

# --- 3. 写入全局配置（已存在则跳过，防重复） ---
TMUX_CONF=/etc/tmux.conf
if [ -f "$TMUX_CONF" ]; then
  log_info "$TMUX_CONF 已存在，跳过写入"
else
  cp "$SCRIPT_DIR/../conf/tmux.conf" "$TMUX_CONF" || die "tmux 配置写入失败"
  log_info "tmux 配置已写入 $TMUX_CONF"
fi

log_info "tmux 模块完成"
