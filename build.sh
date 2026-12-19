#!/usr/bin/env bash
# 把 Qoder CN 官方 loongarch64 deb（UOS 20 旧世界 ABI）原样封装成如意玲珑（linglong）包。
#
# 用法: ./build.sh [--skip-checksum] [--skip-run] [deb 路径]
#   deb 路径   默认 ~/Downloads/$QODER_DEB_NAME
#   --skip-checksum   不校验 deb 的 sha256（换上游版本时用，并更新 scripts/versions.sh）
#   --skip-run        跳过启动检查（无桌面环境时用）
#
# 产物: dist/<应用 ID>_<版本>_loong64_binary.uab，安装: ll-cli install dist/*.uab
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT="${ROOT}/packaging"
DIST="${ROOT}/dist"
# shellcheck source=scripts/versions.sh
source "${ROOT}/scripts/versions.sh"

APP_ID="$(sed -n 's/^  id: //p' "${PROJECT}/linglong.yaml")"
APP_VERSION="$(sed -n 's/^  version: //p' "${PROJECT}/linglong.yaml")"

SKIP_CHECKSUM=0
SKIP_RUN=0
DEB=""
while [ $# -gt 0 ]; do
    case "$1" in
        --skip-checksum) SKIP_CHECKSUM=1 ;;
        --skip-run) SKIP_RUN=1 ;;
        -h|--help) sed -n '2,12p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
        -*) echo "未知选项: $1" >&2; exit 2 ;;
        *) DEB="$1" ;;
    esac
    shift
done
DEB="${DEB:-${HOME}/Downloads/${QODER_DEB_NAME}}"

for tool in ll-builder sha256sum dpkg-deb; do
    command -v "${tool}" >/dev/null 2>&1 || { echo "缺少命令: ${tool}" >&2; exit 1; }
done
[ -f "${DEB}" ] || { echo "找不到 deb: ${DEB}" >&2; exit 1; }

# 1) 输入校验
if [ "${SKIP_CHECKSUM}" -eq 0 ]; then
    echo "${QODER_DEB_SHA256}  ${DEB}" | sha256sum -c --quiet - \
        || { echo "deb 的 sha256 与 scripts/versions.sh 不一致；换版本请更新该文件，或加 --skip-checksum" >&2; exit 1; }
fi
[ "$(dpkg-deb -f "${DEB}" Package)" = "qoder-cn" ] || { echo "不是 Qoder CN 的 deb: ${DEB}" >&2; exit 1; }
[ "$(dpkg-deb -f "${DEB}" Architecture)" = "loongarch64" ] || { echo "deb 不是 loongarch64 架构: ${DEB}" >&2; exit 1; }
[ "$(dpkg-deb -f "${DEB}" Version)" = "${QODER_DEB_VERSION}" ] \
    || { echo "deb 版本 $(dpkg-deb -f "${DEB}" Version) 与 scripts/versions.sh 的 ${QODER_DEB_VERSION} 不一致" >&2; exit 1; }

# 2) 组装工程目录：deb 放进 linglong/sources/
mkdir -p "${PROJECT}/linglong/sources"
STAGED="${PROJECT}/linglong/sources/${QODER_DEB_NAME}"
if [ "$(readlink -f "${DEB}")" != "$(readlink -f "${STAGED}")" ]; then
    cp -f "${DEB}" "${STAGED}"
fi

# 3) 构建（--skip-strip-symbols：不剥离程序文件的符号，保持原样）
# ll-builder 构建末尾的运行时检查会和运行中的实例共用同一个容器目录，必须先退出已安装的 Qoder CN
if pgrep -f "^/opt/apps/${APP_ID}/files/opt/Qoder CN/qoder-cn" >/dev/null 2>&1; then
    echo "Qoder CN 正在运行，请先退出再构建（否则 ll-builder 的运行时检查会失败）" >&2
    exit 1
fi
( cd "${PROJECT}" && ll-builder build --skip-fetch-source --skip-strip-symbols )

# 4) 启动检查：进程存活 30 秒视为通过（timeout 返回 124），与 linyaps-packager-skill 的兼容性测试一致
if [ "${SKIP_RUN}" -eq 0 ]; then
    if ! lsmod | grep -q '^la_ow_syscall'; then
        echo "提示: 宿主机未加载 la_ow_syscall。deepin 25/27 等新世界系统上旧世界应用需要它才能启动：" >&2
        echo "      sudo apt install liblol-dkms && sudo modprobe la_ow_syscall" >&2
    fi
    set +e
    ( cd "${PROJECT}" && timeout 30 ll-builder run ) > "${ROOT}/linglong-run.log" 2>&1
    rc=$?
    set -e
    if [ "${rc}" -ne 0 ] && [ "${rc}" -ne 124 ]; then
        echo "启动检查失败 (exit ${rc})，日志: ${ROOT}/linglong-run.log" >&2
        exit 1
    fi
    echo "启动检查通过"
fi

# 5) 导出
mkdir -p "${DIST}"
UAB="${DIST}/${APP_ID}_${APP_VERSION}_loong64_binary.uab"
rm -f "${UAB}"
( cd "${PROJECT}" && ll-builder export -o "${UAB}" )
( cd "${DIST}" && sha256sum "$(basename "${UAB}")" > SHA256SUMS )

echo
echo "导出完成: ${UAB}"
echo "安装: ll-cli install '${UAB}'"
echo "运行: ll-cli run ${APP_ID}"
