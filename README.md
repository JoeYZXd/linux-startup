# linux-startup

云服务器初始化脚本：一条命令在全新 Ubuntu/Debian 云服务器上配置 **zsh**（oh-my-zsh + steeef 主题）、**tmux**（自定义键位配置）与 **nginx + certbot**（仅安装）。

## 快速开始

```bash
bash setup.sh
```

- 需要 root 权限：以 root 登录直接运行；非 root 且 sudo 可用时脚本会自动提权重执行（提示输入密码）
- 需要外网访问（apt 源 + oh-my-zsh 安装脚本下载）
- **可重复运行**：已安装的组件会被跳过，配置不会重复写入，中途失败后重跑可安全收敛

## 支持范围

| 发行版 | 支持 |
|--------|------|
| Ubuntu（22.04+） | ✅ |
| Debian（12+） | ✅ |
| RHEL 系（CentOS/AlmaLinux/Rocky） | ❌ 暂不支持（检测到后会提示并安全退出，不做任何修改） |

## 安装内容

| 模块 | 内容 |
|------|------|
| zsh | zsh + oh-my-zsh（steeef 主题）；默认登录 shell 切换为 zsh |
| tmux | tmux（apt，≥3.0）；全局配置 `/etc/tmux.conf`（prefix `C-a`、鼠标、`C-a` + hjkl 切换 pane、`C-a` `C-r` 重载配置） |
| nginx | nginx + certbot（仅安装，不配置站点、不签发证书） |

## 行为说明

- **执行顺序**：zsh → tmux → nginx，一跑到底、无交互。
- **失败即中止**：任一模块失败立即停止后续安装，并指明失败模块（避免半配置状态叠加）。
- **幂等**：二进制已存在跳过安装；配置文件已存在跳过写入；默认 shell 已是 zsh 跳过切换。
- **sudo 场景**：oh-my-zsh 安装与默认 shell 切换均作用于调用者（`sudo` 时的原登录用户），而非 root。

## 验证

语法检查：

```bash
bash -n setup.sh scripts/*.sh scripts/lib/common.sh
```

Docker 容器冒烟测试（可选，需要本机 Docker）：

```bash
docker run --rm -v "$PWD":/opt/linux-startup ubuntu:24.04 \
  bash /opt/linux-startup/setup.sh
```

> 容器内无 systemd，nginx 模块会降级为"二进制存在 + 版本输出"验证并输出警告；真实服务器上 nginx 启动失败会被视为模块失败并中止。

## 常见问题

- **oh-my-zsh 下载失败（国内网络）**：安装脚本托管于 GitHub 且被 curl 直接执行，网络不可达时会输出明确错误。可配置代理或镜像后重新运行 `bash setup.sh`——已完成的步骤会被跳过。
- **重复运行提示"跳过"**：属正常行为，脚本按幂等设计。
- **tmux 版本低于 3.0**：脚本会输出警告并跳过配置写入（受支持发行版仓库正常情况下不会出现）。
