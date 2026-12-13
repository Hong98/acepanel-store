#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

channel=${1}
version=${2}
caddy_path="${setup_path}/server/caddy"
tmp_path="/tmp/caddy-install"

if [ ! -f "${caddy_path}/caddy" ]; then
    error "Caddy is not installed"
fi

case ${ARCH} in
x86_64) arch="amd64" ;;
aarch64) arch="arm64" ;;
*) error "Unsupported architecture" ;;
esac

rm -rf ${tmp_path}
mkdir -p ${tmp_path}
cd ${tmp_path}

dl "${tmp_path}" "/caddy/caddy_${version}_linux_${arch}.tar.gz"
tar -zxf caddy_${version}_linux_${arch}.tar.gz || error "Failed to extract archive"
rm -f caddy_${version}_linux_${arch}.tar.gz
if [ ! -f "${tmp_path}/caddy" ]; then
    error "Archive does not contain the caddy binary"
fi

# 停服后再替换，避免覆盖运行中的二进制；替换失败必须中止，否则会用旧二进制重启却记录成新版本
chmod 755 caddy
systemctl stop caddy
cp -f caddy ${caddy_path}/caddy || error "Failed to replace the caddy binary"
cd /
rm -rf ${tmp_path}

systemctl restart caddy
if [ "$?" != "0" ]; then
    error "Caddy startup failed"
fi

acepanel app write caddy ${channel} ${version}

echo -e $HR
echo "Upgrade successful"
echo -e $HR
