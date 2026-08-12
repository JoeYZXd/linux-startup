---
title: feat: 云服务器初始化脚本（Server Provisioning Scripts）
type: feat
status: completed
date: 2026-08-12
origin: docs/brainstorms/linux-startup-requirements.md
---

# feat: 云服务器初始化脚本（Server Provisioning Scripts）

## Summary

在空仓库中新建一个模块化 bash 脚本项目：共享基础库（日志/发行版检测/幂等辅助）+ 入口脚本（检测发行版、按序派发、fail-fast）+ zsh / tmux / nginx 三个独立安装模块 + 独立配置模板目录；用 shellcheck 与 Docker 容器冒烟测试（ubuntu:24.04、debian:12）作为验证手段，不引入测试框架。

---

## Problem Frame

用户每购入一台云服务器就要手动逐条执行初始化命令，流程长、易漏、且旧流程基于源码编译（ncurses/libevent/tmux + 软链 hack），与现代 Ubuntu/Debian 系统脱节。手动流程还缺乏重复运行安全性——中断后重跑会产生半配置状态。问题定义、范围与成功标准已在需求文档完整确定（见 Sources & References），本计划只解决"如何实现"。

---

## Requirements

计划必须满足需求文档的全部要求（R1-R14），完整原文见 origin 文档；本计划以模块为单位承载：

- R1-R4. 发行版检测：前置检测、Ubuntu/Debian 正常执行、不支持则提示安全退出、检测失败明确报错（→ U1）
- R5-R7. 执行模型：一跑到底无菜单、固定顺序、幂等（→ U1，幂等判定贯穿 U2-U4）
- R8-R10. zsh 模块：apt 安装、oh-my-zsh + steeef、默认登录 shell（→ U2）
- R11-R12. tmux 模块：apt 安装（≥3.0）、全局配置写入（→ U3）
- R13. nginx 模块：apt 安装 nginx 与 certbot，仅保证可用（→ U4）
- R14. 失败处理：模块失败即中止并指明模块（→ U1 编排）

**Origin actors:** A1（服务器管理员，运行脚本者）
**Origin flows:** F1（全新服务器初始化——检测 → zsh → tmux → nginx → 汇总）
**Origin acceptance examples:** AE1（Ubuntu 24.04 全流程）、AE2（AlmaLinux 提示退出）、AE3（检测失败报错）、AE4（重复运行幂等）、AE5（模块失败中止）

---

## Scope Boundaries

- RHEL 系（CentOS/AlmaLinux/Rocky）安装分支实现（origin 延后项，不在本计划）。
- 交互式菜单/选择性安装。
- nginx 站点配置、证书签发、自动续期配置。
- oh-my-zsh 插件安装。
- 不引入测试框架；不做 CI 集成。

### Deferred to Follow-Up Work

- 容器冒烟测试脚本入库与 CI 集成：本计划中冒烟测试仅作为实施验证手段执行，脚本化入库留待后续迭代。
- oh-my-zsh 插件（zsh-autosuggestions 等）：用户明确要求时另行规划。

---

## Context & Research

### Relevant Code and Patterns

- 仓库为空（仅 README 与需求文档），无既有代码模式可循；需求文档是唯一规范来源。
- 采用事实核查过的外部惯例：`/etc/os-release` 发行版检测（ID/ID_LIKE）；oh-my-zsh 非交互安装（`RUNZSH=no`）；Ubuntu 24.04 与 Debian 12 的 apt 仓库 tmux 均为 3.3a，满足 ≥3.0 要求。

### Institutional Learnings

- 无（仓库无 docs/solutions/）。

### External References

- 无新引入的外部依赖；全部工具经发行版官方 apt 仓库安装。

---

## Key Technical Decisions

- 新增共享基础库模块（日志、错误处理、发行版检测、幂等辅助集中于此），三个工具模块与入口统一复用：避免每个模块内联重复的检测/日志代码；模块接口约定简单（可独立执行、失败即非零退出）。
- oh-my-zsh 主题通过修改其生成的 `~/.zshrc`（替换默认主题行为 steeef）落地，不新建独立 zsh 模板：oh-my-zsh 的安装产物即配置载体，避免双份配置源；tmux 则因用户要求全局配置而走独立模板 `conf/tmux.conf`。
- 幂等判定按"二进制存在性 + 目标配置文件存在性 + /etc/passwd 默认 shell"分项组合：安装与配置各自独立跳过，允许"装了但没配置"的部分状态安全收敛。
- tmux 版本低于 3.0 时警告并跳过该模块的配置写入、整体流程继续：受支持发行版实际不会出现此情况，防御性处理不阻塞 zsh/nginx。
- nginx 服务可用性按环境分流：systemd 环境启动失败即模块失败（R14 fail-fast），仅无 systemd 的容器环境降级为警告——origin R13 要求"保证服务可用（nginx 可启动）"，统一警告会在真实服务器上静默违背该要求。
- 默认 shell 切换作用于调用者（`SUDO_USER` 优先，回退 `USER`），chsh 失败回退 usermod：sudo 场景下改错账户是常见坑。
- certbot 用 apt 安装：需求 R13 已明确"通过 apt 安装"；snap 方案受 Ubuntu 发行版策略约束且超出"只装软件"范围，不采用。
- 验证策略：shellcheck 静态检查（本地可用时）+ Docker 容器冒烟测试（ubuntu:24.04、debian:12 各跑一遍 `setup.sh`），不引入测试框架：bash 项目无现成测试基建，容器冒烟成本低、可验证真实行为。

---

## Open Questions

### Resolved During Planning

- certbot 安装方式（apt vs snap）：apt——由需求 R13 决定。
- 默认 shell 切换方式（chsh vs usermod）：chsh 优先、usermod 回退——见 Key Technical Decisions。
- 幂等判定方式：分项组合判定——见 Key Technical Decisions。
- 非 root 运行时的提权机制：入口自动以 sudo 重执行自身——见 U1。
- 无 systemd 环境下 nginx 启动验证方式：按环境分流（systemd 下失败即模块失败；容器降级为二进制+版本底线验证）——见 U4 与 Key Technical Decisions。

### Deferred to Implementation

- oh-my-zsh 安装脚本的可达性（国内网络访问 githubusercontent 可能慢/失败）：实现时确认是否需要镜像源提示，失败路径给出可操作的错误信息即可。
- shellcheck 在本地环境（Windows）是否可用：不可用则跳过，不影响实施。

---

## Output Structure

```
linux-startup/
├── setup.sh                  # 入口：检测发行版 → 按序执行模块 → 汇总（新建）
├── README.md                 # 使用文档（修改）
├── scripts/
│   ├── lib/
│   │   └── common.sh         # 共享基础库：日志/错误/发行版检测/幂等辅助（新建）
│   ├── zsh.sh                # zsh 模块（新建）
│   ├── tmux.sh               # tmux 模块（新建）
│   └── nginx.sh              # nginx 模块（新建）
├── conf/
│   └── tmux.conf             # tmux 全局配置模板（新建）
└── docs/
    ├── brainstorms/linux-startup-requirements.md   # 需求文档（已有）
    └── plans/2026-08-12-001-feat-server-provisioning-scripts-plan.md  # 本计划
```

---

## High-Level Technical Design

> *This illustrates the intended approach and is directional guidance for review, not implementation specification. The implementing agent should treat it as context, not code to reproduce.*

```mermaid
flowchart TB
    A[setup.sh 入口] --> B[common.sh 发行版检测]
    B --> C{受支持?}
    C -- 否 --> C1[提示暂不支持 安全退出]
    C -- 是 --> D[zsh 模块]
    D --> E[tmux 模块]
    E --> F[nginx 模块]
    F --> G[输出完成汇总]
    D -. 非零退出 .-> Z[中止并报告失败模块]
    E -. 非零退出 .-> Z
    F -. 非零退出 .-> Z
```

模块约定：每个模块可独立运行（自身幂等），失败以非零退出码表示；入口串行调用，捕获到非零退出即中止。每个模块内部先做幂等判定（已装则跳过安装步骤），再执行安装与配置。

---

## Implementation Units

### U1. 共享基础库与入口编排

**Goal:** 建立项目骨架——`common.sh` 提供日志、错误处理、发行版检测、幂等辅助；`setup.sh` 完成检测、按序派发、fail-fast 与汇总输出。

**Requirements:** R1-R7, R14

**Dependencies:** 无

**Files:**
- Create: `setup.sh`
- Create: `scripts/lib/common.sh`

**Approach:**
- common.sh：分阶段日志输出；`die` 错误处理（输出含模块标识的错误并退出）；发行版检测（解析 `/etc/os-release` 的 ID/ID_LIKE，判定 ubuntu/debian 为受支持）；`command -v` 幂等辅助；定义调用者变量（`SUDO_USER` 优先，回退 `USER`）供 zsh 模块使用。
- setup.sh：加载 common.sh → 权限前置：root 直接继续；非 root 且 sudo 可用时自动以 `sudo bash setup.sh` 重执行自身（重执行后 `SUDO_USER` 即原登录用户，后续模块以该用户为目标）；非 root 且无 sudo 则明确提示后退出 → 发行版检测（不支持：提示后安全退出；检测失败：明确报错退出）→ 依次执行 `scripts/zsh.sh`、`scripts/tmux.sh`、`scripts/nginx.sh` → 每个模块执行前打印阶段信息、执行后检查退出码，非零立即中止并报告 → 全部完成输出汇总。
- 模块脚本以直接执行方式被调用，无参数约定；模块内部命令以 root 权限运行为前提（入口保证）。脚本内部对 `scripts/`、`conf/` 等相对路径的引用一律基于脚本自身位置（如 `BASH_SOURCE` 推导）解析，不依赖调用时的 cwd。

**Test scenarios:**
- Happy path：Ubuntu 24.04 容器以 root 运行 → 检测成功，按 zsh → tmux → nginx 顺序输出阶段信息并完成（Covers AE1）
- Error path：AlmaLinux 9 容器运行 → 提示"暂不支持该发行版"并安全退出，无任何安装动作（Covers AE2）
- Error path：无法读取发行版信息的非标准环境 → 明确错误并退出（Covers AE3）
- Error path：模拟 zsh 模块人为失败 → 立即中止，tmux/nginx 模块不被执行，错误信息指明 zsh 模块（Covers AE5）
- Edge：无 root 权限且无 sudo 运行 → 明确提示后退出

**Verification:** 容器冒烟测试全流程通过；不支持发行版路径验证安全退出；shellcheck（若可用）无错误。

---

### U2. zsh 模块

**Goal:** `scripts/zsh.sh` 完成 apt 安装 zsh、非交互安装 oh-my-zsh、启用 steeef 主题、设置默认登录 shell。

**Requirements:** R8-R10

**Dependencies:** U1

**Files:**
- Create: `scripts/zsh.sh`

**Approach:**
- 幂等：`command -v zsh` 已存在则跳过安装。
- 确保 curl、git 可用（oh-my-zsh 安装脚本依赖）。
- oh-my-zsh 以非交互方式安装（`RUNZSH=no`），安装命令以调用者身份执行（`sudo -u`/`su -` 切换、HOME 指向调用者家目录，`SUDO_USER` 非空时以该用户为目标）；仅直接以 root 运行时才以 root 身份安装。
- `~/.zshrc` 已存在时尊重已有配置、提示后跳过安装；此时主题修改一并跳过，不触碰既有文件。
- 主题：仅当 oh-my-zsh 安装成功（本次安装或已存在安装）时修改 `~/.zshrc` 主题项为 steeef；`~/.zshrc` 已存在非默认主题配置（ZSH_THEME 行值非 robbyrussell）时跳过。
- 默认 shell：对调用者（`SUDO_USER` || `USER`）显式传入用户名执行 `chsh -s`（root 下不传用户名会改 root 自己），失败回退 `usermod --shell`；两者均失败视为模块失败。
- 幂等：`/etc/passwd` 中该用户 shell 已是 zsh 则跳过切换。

**Test scenarios:**
- Happy path：全新容器 → zsh 可用、oh-my-zsh 已安装、`~/.zshrc` 主题为 steeef、`getent passwd` 显示默认 shell 为 zsh
- Idempotent：再次运行 → 安装与切换步骤均跳过，无错误输出，配置不被重复修改（Covers AE4）
- Edge：`~/.zshrc` 已存在自定义内容 → oh-my-zsh 安装与主题修改均被跳过，原内容不被覆盖、不被改动，有明确提示
- Integration：以普通用户 sudo 方式运行 → oh-my-zsh 安装产物落在该用户家目录（而非 /root），默认 shell 切换作用于该用户（而非 root）
- Error：网络不可达导致 oh-my-zsh 安装脚本下载失败 → 输出可操作的错误信息（说明镜像/网络原因），模块失败退出

**Verification:** 容器中运行后 `$SHELL`/passwd 显示 zsh；主题为 steeef；重复运行输出跳过且无副作用。

---

### U3. tmux 模块

**Goal:** `scripts/tmux.sh` 完成 apt 安装 tmux、版本校验、写入全局配置 `conf/tmux.conf`。

**Requirements:** R11-R12

**Dependencies:** U1

**Files:**
- Create: `scripts/tmux.sh`
- Create: `conf/tmux.conf`

**Approach:**
- 幂等：`command -v tmux` 已存在则跳过安装；`/etc/tmux.conf` 已存在则跳过写入。
- 版本校验：解析 `tmux -V` 版本号，低于 3.0 时警告并跳过配置写入，整体流程继续（见 Key Technical Decisions）。
- `conf/tmux.conf` 内容按需求 R12 逐条实现：prefix 改为 C-a、开启鼠标、取消 C-b 默认绑定、C-r 重载配置、vi 风格方向键（hjkl）切换 pane、default-terminal 为 xterm-256color（含终端覆盖项）。
- 配置模板通过 `conf/` 目录随项目分发，安装时拷贝到 `/etc/tmux.conf`。

**Test scenarios:**
- Happy path：全新容器 → `tmux -V` 输出 3.x、`/etc/tmux.conf` 存在且包含 R12 全部关键配置行（prefix、mouse、hjkl 绑定、xterm-256color）（Covers AE1）
- Idempotent：再次运行 → 安装与写入均跳过，配置文件内容不被重复追加（Covers AE4）
- Edge：模拟 tmux 版本 <3.0 → 输出警告、跳过配置写入、模块正常返回、流程继续
- Integration：`tmux new-session -d` 能基于写入的配置正常启动会话

**Verification:** 容器中 `tmux -V` ≥ 3.0；`/etc/tmux.conf` 存在且内容正确；重复运行无重复写入；`tmux new-session -d` 启动成功。

---

### U4. nginx 模块

**Goal:** `scripts/nginx.sh` 完成 apt 安装 nginx 与 certbot，保证服务可用。

**Requirements:** R13

**Dependencies:** U1

**Files:**
- Create: `scripts/nginx.sh`

**Approach:**
- 幂等：已安装（命令存在）则跳过。
- `apt-get install nginx certbot`，不做任何站点配置、证书签发或续期配置。
- 服务可用性：检测到 systemd（systemctl 可用且 /run/systemd/system 存在）时启用并启动 nginx，启动失败视为模块失败（触发 R14 fail-fast）；仅无 systemd 的环境（容器冒烟测试）降级为警告，以二进制存在与版本输出为底线验证。

**Test scenarios:**
- Happy path：全新容器 → `nginx -v` 与 `certbot --version` 输出正常版本（Covers AE1）
- Idempotent：再次运行 → 跳过安装，无错误（Covers AE4）
- Error：apt 源不可用导致安装失败 → 模块非零退出，入口中止并报告（Covers AE5）
- Error：systemd 环境下模拟 nginx 启动失败 → 模块非零退出，入口中止（Covers AE5；R13 服务可用性在真实服务器上被强制）

**Verification:** 容器中 `nginx -v`、`certbot --version` 可用；systemd 环境 `systemctl is-active nginx` 正常。

---

### U5. 使用文档

**Goal:** 完善 `README.md`：快速开始、支持范围、验证方式、重跑安全性说明。

**Requirements:** R5（一跑到底的用户引导），Success Criteria（可交接性）

**Dependencies:** U1-U4

**Files:**
- Modify: `README.md`

**Approach:**
- 快速开始：一条命令（`bash setup.sh`；非 root 且 sudo 可用时脚本自动提权重执行）及运行前提（外网可达）。
- 说明支持发行版（Ubuntu/Debian）与暂不支持范围；模块清单与各模块行为（含 tmux 配置要点、幂等重跑安全、失败即中止的行为）。
- 国内网络场景提示（oh-my-zsh 下载失败的处理建议）。

**Test scenarios:** Test expectation: none —— 纯文档变更，无行为测试；由内容审查验证。

**Verification:** 文档覆盖安装前提、运行方式、支持范围、重跑安全性四个场景；示例命令与实际入口一致。

---

## System-Wide Impact

- **Interaction graph:** 无既有代码。新链路为入口 → 模块的单向串行调用；模块不互相依赖。
- **Error propagation:** 模块非零退出 → 入口捕获后中止并报告（fail-fast，R14）；不支持发行版与检测失败为前置退出路径。
- **State lifecycle risks:** 幂等判定边界——安装中断后的部分状态（如 oh-my-zsh 半装、配置已写但服务未启）依赖各模块独立跳过逻辑收敛；配置写入以"目标文件已存在即跳过"防重复。
- **API surface parity:** 无既有 API/CLI 契约受影响；新增 `setup.sh` 为唯一用户入口。
- **Integration coverage:** Docker 容器冒烟测试（ubuntu:24.04、debian:12）覆盖全链路；不支持发行版路径单独验证。
- **Unchanged invariants:** 需求文档的 Scope Boundaries（RHEL 分支、交互菜单、站点配置、证书签发等）不被本计划突破。

---

## Risks & Dependencies

| Risk | Mitigation |
|------|------------|
| 国内网络访问 oh-my-zsh 安装脚本源慢/失败 | 失败路径输出可操作错误信息（含镜像建议）；文档附提示 |
| apt 源意外提供低版本 tmux | 版本校验兜底：<3.0 警告并跳过配置写入，流程不中断 |
| 容器冒烟环境无 systemd，nginx 启动验证受限 | 底线验证为二进制存在与版本输出；启动失败仅警告 |
| 用户误以非 root 运行 | 入口前置检查，明确提示后退出 |

---

## Documentation / Operational Notes

- 唯一运行时文档为 `README.md`（U5），与需求文档、本计划互链。
- 脚本在全新实例上设计，无升级/回滚路径要求；重跑安全性（R7）即收敛手段。
- 验证操作说明（Docker 冒烟命令用法）在 U5 文档中给出，命令本身不入库。

---

## Sources & References

- **Origin document:** [docs/brainstorms/linux-startup-requirements.md](../brainstorms/linux-startup-requirements.md)
- 外部惯例参考：oh-my-zsh 非交互安装（`RUNZSH=no`）；`/etc/os-release` 发行版检测。
