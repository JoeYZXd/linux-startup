#!/usr/bin/env bash
# nginx 模块: apt 安装 nginx + certbot，仅保证软件可用
# 幂等: 已安装则跳过; 不做站点配置、不签发证书、不配置自动续期
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
. "$SCRIPT_DIR/lib/common.sh"

export DEBIAN_FRONTEND=noninteractive

# --- 1. 安装 nginx 与 certbot（任一缺失时统一安装） ---
need_apt=0
if ! is_installed nginx; then need_apt=1; fi
if ! is_installed certbot; then need_apt=1; fi
if [ "$need_apt" -eq 1 ]; then
  log_info "安装 nginx 与 certbot..."
  apt-get update -qq || die "apt-get update 失败（检查网络与 apt 源）"
  apt-get install -y nginx certbot || die "nginx/certbot 安装失败"
else
  log_info "nginx 与 certbot 已安装，跳过"
fi

# --- 2. 服务可用性（按环境分流） ---
# systemd 环境: 启动失败即模块失败（R13 要求"保证服务可用"，触发 R14 fail-fast）
# 无 systemd 环境（如容器冒烟测试）: 降级为警告，以二进制存在与版本输出为底线验证
if [ -d /run/systemd/system ] && is_installed systemctl; then
  systemctl enable nginx >/dev/null 2>&1 || die "nginx 服务启用失败"
  systemctl start nginx || die "nginx 服务启动失败（检查端口占用等；R13 要求服务可用）"
  log_info "nginx 服务已启用并启动"
else
  log_warn "未检测到 systemd（容器环境），跳过服务启动；以二进制与版本输出为底线验证"
fi

# --- 3. 版本确认 ---
log_info "nginx   : $(nginx -v 2>&1)"
log_info "certbot : $(certbot --version 2>&1)"

log_info "nginx 模块完成"
