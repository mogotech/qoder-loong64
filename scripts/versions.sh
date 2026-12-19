# 上游 deb 的版本与校验和。升级时改这里，以及 ../../packaging/linglong.yaml 里的 version。
# deb 的 Version 是 "epoch:上游版本"。玲珑包版本 = 上游版本 + 打包修订号，共四段：1:0.6.11 -> 0.6.11.1
# 只改打包脚本、启动器而上游 deb 不变时，递增第四段；否则 ll-cli install 会报"应用程序已经安装"。

QODER_DEB_NAME="Qoder-CN-linux-loongarch64.deb"
QODER_DEB_VERSION="1:0.6.11"
QODER_DEB_SHA256="54c86f07e09ec9424ec8ebe9402ec9cd7d82c4729bf002ad7d3fd72ce2ac2231"
