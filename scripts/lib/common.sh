#!/usr/bin/env bash
# 共享基础库：日志、错误处理、发行版检测、幂等辅助
# 由 setup.sh 与各工具模块 source 使用；不含可执行入口

# 项目根目录（由本文件位置推导；source 场景下 BASH_SOURCE[0] 指向本文件，
# 本文件位于 scripts/lib/ 下，需上溯两级）
PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

# --- 日志 ---
log_info()  { printf '[INFO]  %s\n' "$*"; }
log_step()  { printf '\n[STEP] %s\n' "$*"; }
log_warn()  { printf '[WARN]  %s\n' "$*" >&2; }
log_error() { printf '[ERROR] %s\n' "$*" >&2; }

# --- 错误处理：输出错误信息并以非零码退出（fail-fast） ---
die() {
  log_error "$*"
  exit 1
}

# --- 发行版检测：解析 /etc/os-release，结果写入全局变量 DISTRO_ID / DISTRO_LIKE ---
# 返回 0 表示检测成功，1 表示无法读取
detect_distro() {
  DISTRO_ID=""
  DISTRO_LIKE=""
  if [ ! -f /etc/os-release ]; then
    return 1
  fi
  # shellcheck source=/dev/null
  . /etc/os-release
  DISTRO_ID="${ID:-}"
  DISTRO_LIKE="${ID_LIKE:-}"
  return 0
}

# --- 是否受支持：ubuntu / debian 及其衍生（按 ID 或 ID_LIKE 判定） ---
is_supported_distro() {
  case "${DISTRO_ID}" in
    ubuntu|debian) return 0 ;;
  esac
  case " ${DISTRO_LIKE} " in
    *" ubuntu "*|*" debian "*) return 0 ;;
  esac
  return 1
}

# --- 命令是否已安装（幂等辅助） ---
is_installed() {
  command -v "$1" >/dev/null 2>&1
}

# --- apt 批量安装: 全部已安装则跳过; 任一缺失时 update 后统一安装 ---
apt_ensure() {
  local need=0 pkg
  for pkg in "$@"; do
    if ! is_installed "$pkg"; then
      need=1
    fi
  done
  if [ "$need" -eq 1 ]; then
    export DEBIAN_FRONTEND=noninteractive
    log_info "安装 $*..."
    apt-get update -qq || die "apt-get update 失败（检查网络与 apt 源）"
    apt-get install -y "$@" || die "安装失败: $*"
  else
    log_info "已安装，跳过: $*"
  fi
}

# --- 调用者用户：sudo 场景为 SUDO_USER，否则为当前登录用户 ---
caller_user() {
  if [ -n "${SUDO_USER:-}" ]; then
    printf '%s\n' "$SUDO_USER"
  elif [ -n "${USER:-}" ]; then
    printf '%s\n' "$USER"
  else
    id -un
  fi
}

# --- 用户 passwd 字段 ---
user_field() {
  getent passwd "$1" | cut -d: -f"$2"
}

# --- 用户家目录 ---
user_home() {
  user_field "$1" 6
}
