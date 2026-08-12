#!/usr/bin/env bash
# 云服务器初始化入口
# 用法: bash setup.sh
# 行为: 权限前置(自动提权) → 发行版检测 → 按序执行 zsh/tmux/nginx 模块 → 失败即中止 → 汇总
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# shellcheck source=scripts/lib/common.sh
. "$SCRIPT_DIR/scripts/lib/common.sh"

# --- 权限前置: root 直接继续; 非 root 且有 sudo 自动重执行; 否则退出 ---
if [ "$(id -u)" -ne 0 ]; then
  if is_installed sudo; then
    log_warn "非 root 运行，自动以 sudo 重执行（如提示请输入密码）..."
    exec sudo bash "$SCRIPT_DIR/setup.sh" "$@"
  else
    die "需要 root 或 sudo 权限运行"
  fi
fi

# --- 发行版检测 ---
if ! detect_distro; then
  die "无法读取发行版信息（/etc/os-release 不存在），已退出"
fi

if ! is_supported_distro; then
  die "暂不支持该发行版（ID=${DISTRO_ID:-未知}，ID_LIKE=${DISTRO_LIKE:-无}）；当前仅支持 Ubuntu/Debian 系，已安全退出，未做任何修改"
fi
log_info "检测到发行版: ${DISTRO_ID:-?} ${VERSION_CODENAME:-}(ID_LIKE: ${DISTRO_LIKE:-无})"

# --- 按序执行模块（fail-fast: 任一模块失败即中止并指明模块） ---
run_module() {
  local name="$1" path="$2"
  log_step "安装 $name"
  if ! bash "$path"; then
    die "模块 [$name] 失败，已中止后续安装"
  fi
}

run_module "zsh"   "$SCRIPT_DIR/scripts/zsh.sh"
run_module "tmux"  "$SCRIPT_DIR/scripts/tmux.sh"
run_module "nginx" "$SCRIPT_DIR/scripts/nginx.sh"

# --- 完成汇总 ---
log_step "初始化完成！"
log_info "zsh    : $(command -v zsh || echo '未安装')"
log_info "tmux   : $(command -v tmux || echo '未安装')"
log_info "nginx  : $(command -v nginx || echo '未安装')"
log_info "certbot: $(command -v certbot || echo '未安装')"
