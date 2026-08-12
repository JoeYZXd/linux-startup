---
date: 2026-08-12
topic: linux-server-provisioning
---

# 云服务器初始化脚本（Linux Server Provisioning）

## Summary

一套模块化的云服务器初始化脚本项目：入口脚本检测 Linux 发行版后按序执行 zsh、tmux、nginx/certbot 三个独立安装模块，全程 apt 安装、一跑到底、幂等可重跑；先覆盖 Ubuntu/Debian 系，配置模板与逻辑分离，为后续扩展 RHEL 系预留分支。

---

## Problem Frame

手动初始化云服务器的流程对每台新服务器重复发生，且命令序列长、对系统版本敏感。过去的流程基于 RHEL 系习惯编写：tmux 需要从源码编译 ncurses/libevent/tmux 三个组件，还要手工处理 `/usr/lib64` 系统库软链；在 modern 系统上这些步骤既不必要（仓库已有新版），又脆（依赖特定工具链、编译耗时、中断难恢复）。手动执行没有重复运行的安全性——流程中断后重跑会产生重复安装或半配置状态，且每台新服务器都要重新对着笔记逐条执行，耗时且易漏。

---

## Actors

- A1. 服务器管理员（用户本人）：在全新或已有的云服务器上运行入口脚本，期待一条命令完成环境初始化。

---

## Key Flows

- F1. 全新服务器初始化
  - **Trigger:** 用户在一台全新 Ubuntu/Debian 云服务器上运行入口脚本（root 或 sudo 权限）
  - **Actors:** A1
  - **Steps:** 检测发行版 → 校验支持性 → 安装 zsh → 安装 oh-my-zsh 并启用 steeef 主题 → 将 zsh 设为默认登录 shell → 安装 tmux → 写入全局 tmux 配置 → 安装 nginx 与 certbot → 输出完成汇总
  - **Outcome:** 服务器具备可用的 zsh、tmux（带自定义配置）、nginx 与 certbot；任一模块失败则在该模块处中止并输出指明模块的错误信息
  - **Covered by:** R1, R2, R5, R6, R8, R9, R10, R11, R12, R13, R14

---

## Requirements

**发行版检测**
- R1. 脚本运行第一步检测当前操作系统发行版与版本（基于系统标准信息），检测结果决定后续处理路径。
- R2. 识别为 Ubuntu/Debian 系时，正常执行完整安装流程。
- R3. 识别为暂不支持的发行版（含 RHEL 系）时，明确提示"暂不支持该发行版"，安全退出且不执行任何安装/修改操作。
- R4. 发行版信息无法读取时，输出明确错误并退出，不做任何安装。

**执行模型**
- R5. 一条命令触发全部安装，一跑到底，无交互菜单、无需中途确认。
- R6. 按固定顺序执行各工具模块：zsh → tmux → nginx/certbot。
- R7. 幂等：重复运行安全——已安装的工具跳过安装与重复配置，重复运行不报错、不产生重复配置。

**zsh 模块**
- R8. 通过 apt 安装 zsh。
- R9. 安装 oh-my-zsh 并启用 steeef 主题（steeef 为 oh-my-zsh 内置主题，无需额外下载）。
- R10. 将当前用户的默认登录 shell 设为 zsh。

**tmux 模块**
- R11. 通过 apt 安装 tmux，采用仓库提供的版本（不要求固定 3.3，仓库版本为新版即可，低于 3.0 视为不合格并提示）。
- R12. 安装后将 tmux 配置写入全局配置位置（/etc/tmux.conf），内容包含：prefix 改为 C-a、开启鼠标、取消 C-b 默认绑定、C-r 重载配置、vi 风格方向键（hjkl）切换 pane、default-terminal 为 xterm-256color。

**nginx 模块**
- R13. 通过 apt 安装 nginx 与 certbot，保证服务可用（nginx 可启动）；不做站点配置、不签发证书、不配置自动续期。

**失败处理**
- R14. 任一模块安装失败时中止后续安装（fail-fast），输出指明失败模块与原因的错误信息。

---

## Acceptance Examples

- AE1. **Covers R1, R2, R5, R6.** Given 一台全新 Ubuntu 24.04 服务器（root），when 运行入口脚本一次，then 按 zsh → tmux → nginx 顺序完成全部安装，结束时输出完成汇总。
- AE2. **Covers R3.** Given 一台 AlmaLinux 9 服务器（暂不支持），when 运行入口脚本，then 明确提示"暂不支持该发行版"并安全退出，系统无任何变更。
- AE3. **Covers R4.** Given 无法读取发行版信息的非标准环境，when 运行入口脚本，then 输出明确错误并退出，不做任何安装。
- AE4. **Covers R7.** Given 已完成一次完整安装的服务器，when 再次运行入口脚本，then 已安装项被跳过，脚本正常结束，配置不被重复写入、无错误输出。
- AE5. **Covers R14.** Given apt 源不可用导致 zsh 安装失败，when 运行入口脚本，then 在 zsh 模块处中止，输出指明失败模块的错误信息，不继续执行 tmux/nginx 模块。

---

## Success Criteria

- 在一台全新的 Ubuntu/Debian 云服务器上，用户运行一条命令后即可获得可用的 zsh（oh-my-zsh + steeef）、tmux（带自定义键位配置）和 nginx/certbot；重复运行同一命令无副作用。
- 初始化耗时显著低于手动逐条执行（分钟级），且不再依赖源码编译与系统库软链等易碎步骤。
- 需求文档中的行为、边界与决策足以支撑规划直接执行：ce-plan 无需再发明产品行为、范围或成功标准。

---

## Scope Boundaries

- RHEL 系（CentOS/AlmaLinux/Rocky）的安装分支实现——延后到后续版本，但检测框架保留。
- tmux 源码编译及 ncurses/libevent 依赖构建（含系统库软链处理）——已放弃，不做回退路径。
- 交互式安装菜单或选择性安装。
- nginx 站点配置、证书签发与自动续期配置。
- oh-my-zsh 插件（如 zsh-autosuggestions、zsh-syntax-highlighting）。
- 其他开发工具（git、docker、node 等）的安装。

---

## Key Decisions

- 包管理器优先、放弃源码编译：现代 Ubuntu/Debian 仓库的 tmux 已满足"新版即可"的要求；源码编译仅老系统需要，维护成本高且依赖脆弱的软链 hack。
- Ubuntu/Debian 先行、RHEL 延后：覆盖最常用的云服务器系统，检测框架已预留分支，后续扩展成本低。
- 模块化结构（入口 + 各工具独立模块 + 配置模板与逻辑分离）：用户选定方案；每工具隔离便于维护，新增工具或发行版分支时改动局部化。
- 一跑到底、无交互菜单：个人初始化工具场景下交互菜单是纯维护负担。
- 幂等为基本要求：初始化脚本必然会被重复运行（部分失败后重跑、多台服务器复用），重复运行安全是必须而非增强。
- fail-fast 失败即中止：模块失败后继续会产生半配置状态，比"未配置"更难排查；模块相互独立，中止不影响已完成模块。
- tmux 配置写入全局位置 /etc/tmux.conf：沿用用户原流程习惯，多用户共用服务器时配置统一。
- zsh 设为默认登录 shell："初始化系统"的目标状态即开箱可用，否则 oh-my-zsh 安装无意义。

---

## Dependencies / Assumptions

- 脚本以 root 身份或具有 sudo 权限的账户运行。
- 服务器可访问外网：apt 源可用、oh-my-zsh 安装脚本需下载（依赖 curl/git，脚本应确保二者已安装）。
- Ubuntu/Debian 仓库提供 zsh、tmux（≥3.0）、nginx、certbot。
- steeef 是 oh-my-zsh 内置主题，无需额外下载。
- 首次运行目标为全新实例；对已有环境的收敛行为（如已存在其他 shell 配置）不在本版本范围内。

---

## Outstanding Questions

### Deferred to Planning

- [Affects R13][Needs research] Ubuntu 24.04 上 certbot 的安装方式：apt 直接安装 vs snap 官方推荐方式，两者对后续证书插件与续期的影响。
- [Affects R10][Technical] 设置默认登录 shell 的具体方式（chsh vs usermod）及 root/非 root 场景的差异处理。
- [Affects R7][Technical] 各工具"已安装"的判定方式（命令存在性、dpkg 状态等）。
