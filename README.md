# Qoder CN for loongarch64（如意玲珑包）

把 Qoder CN 官方的 loongarch64 安装包（`Qoder-CN-linux-loongarch64.deb`）原样封装成**如意玲珑（linglong）包**。

官方 deb 是 UOS 20 旧世界 ABI 的 Electron 应用。玲珑包使用旧世界 base `org.deepin.foundation/20.0.0`，
在 deepin 25/27 这类新世界系统上也能运行。程序文件不做任何修改，只增加一个启动器和 desktop 文件、图标。

## 环境要求

| 组件 | 说明 |
|---|---|
| `ll-cli` | 如意玲珑运行时（`linglong-bin` 包），用来安装、运行玲珑包 |
| `org.deepin.foundation/20.0.0` | 旧世界 base，安装时自动拉取 |
| `la_ow_syscall` 内核模块 | 仅新世界系统（deepin 25/27 等）需要：`sudo apt install liblol-dkms && sudo modprobe la_ow_syscall`。没有它应用启动即崩溃（退出码 133/139） |

目前只在 deepin 27（loong64，X11 会话）上验证过，验证到登录后的工作台界面正常显示为止，各项功能没有逐一验证。

## 安装

```bash
ll-cli install cn.qoder.qoder-cn_0.6.11.1_loong64_binary.uab
ll-cli run cn.qoder.qoder-cn
```

安装后也可以从启动器启动。卸载：`ll-cli uninstall cn.qoder.qoder-cn`。
用户数据在 `~/.config/com.qodercn.app.stable`，与原生安装相同。

## 构建

需要 loongarch64 机器，装有 `ll-builder`（`linglong-builder` 包）、`dpkg-deb`、`sha256sum`，并且能访问玲珑仓库
（构建时拉取 base）。官方 deb 需自行从 Qoder 官方渠道下载，本仓库不包含它。

```bash
git clone git@github.com:mogotech/qoder-loong64.git
cd qoder-loong64
./build.sh ~/Downloads/Qoder-CN-linux-loongarch64.deb

# 产物
dist/cn.qoder.qoder-cn_0.6.11.1_loong64_binary.uab
dist/SHA256SUMS
```

`build.sh` 依次执行：校验 deb 的 sha256、包名、版本、架构 → `ll-builder build` → 启动检查（进程存活 30 秒）
→ `ll-builder export`。没有桌面环境时加 `--skip-run`。

构建前先退出正在运行的 Qoder CN：`ll-builder` 构建末尾的运行时检查会和运行中的实例共用同一个容器目录，
报 `cannot copy: File exists` 而失败。`build.sh` 检测到它在运行时会直接退出。

### 升级到新版本

1. 下载新版官方 deb。
2. 更新 `scripts/versions.sh`（deb 版本、sha256）和 `packaging/linglong.yaml` 的 `package.version`
   （上游版本加打包修订号，共四段：`1:0.6.11` → `0.6.11.1`。只改打包脚本、启动器而上游 deb 不变时，
   递增第四段，否则 `ll-cli install` 会报"应用程序已经安装"）。
3. 重新运行 `./build.sh`。

## 与原生 deb 的差异、已知限制

| 项目 | 说明 |
|---|---|
| 桌面通知、凭据加密 | deb 声明依赖的 `libnotify4`、`libsecret-1-0` 不在 base 里，包内也没有带：没有桌面通知，登录凭据等不会经钥匙串加密存储。base 的构建源（UOS 1070 professional，`pools.uniontech.com`）需要授权才能访问，无法在构建时拉取旧世界版本 |
| 输入法 | base 的 GTK3 没有 fcitx、ibus 模块。启动器在宿主机指定的 GTK 输入法模块不可用时改用 XIM（`GTK_IM_MODULE=xim`），经 `XMODIFIERS` 连接宿主机输入法。已确认 XIM 模块被加载，未实测中文输入 |
| 集成终端、Agent 的执行环境 | 在玲珑沙箱内运行，看到的是 base 的用户态（有 bash、gcc、python3，没有 git、ssh、curl），不是宿主机的工具链 |
| 应用内自动更新 | 沙箱内装不了更新包，请用新版官方 deb 重新构建 |
| 外部链接、默认浏览器 | base 里没有 `xdg-settings`；能否调起宿主机浏览器未验证 |
| 风控身份（UMID） | 日志里反复出现 `UMID 风控身份获取失败`（启动子进程报 `ENOENT`，重试很频繁）：沙箱里缺少它要调用的某个本机程序。对登录、账号功能的影响没有验证 |
| GPU 加速 | 验证用的机器上 GPU 进程反复初始化失败，Chromium 回退到软件渲染；工作台界面在这种状态下能正常显示 |

Chromium 的 seccomp 沙箱在这个 base 里会把登录后的工作台渲染进程杀掉（stderr 里出现
`Sanity checks are failing after receiving SIGSYS`，界面上是"窗口未能恢复"、窗口空白）。所以启动器默认加了
`--disable-seccomp-filter-sandbox`：只关闭 seccomp 过滤这一层，命名空间沙箱仍然保留。

需要连 Chromium 沙箱一并关闭时，把参数透传给程序（`--` 后面要先写启动器名 `qoder-cn`）：

```bash
ll-cli run cn.qoder.qoder-cn -- qoder-cn --no-sandbox
```

## 目录结构

```
packaging/linglong.yaml   玲珑工程文件（ll-builder build 使用）
packaging/entry/qoder-cn  启动器，构建时安装为 files/bin/qoder-cn
scripts/versions.sh       上游 deb 的文件名、版本、sha256
build.sh                  校验输入 → 构建 → 启动检查 → 导出 uab
```

打包流程依据 [linyaps-packager-skill](https://github.com/mogotech/linyaps-packager-skill) 的
LoongArch 旧世界打包说明。

## 声明

本仓库只有打包脚本和配置，不包含 Qoder 的任何程序文件。Qoder 及其商标归其权利人所有。
