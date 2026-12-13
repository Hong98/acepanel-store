#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

channel=${1}
version=${2}
ols_path="${setup_path}/server/openlitespeed"
tmp_path="/tmp/openlitespeed-install"

if [ ! -f "${ols_path}/bin/openlitespeed" ]; then
    error "OpenLiteSpeed is not installed"
fi

case ${ARCH} in
x86_64) arch="x86_64" ;;
aarch64) arch="aarch64" ;;
*) error "Unsupported architecture" ;;
esac

rm -rf ${tmp_path}
mkdir -p ${tmp_path}
cd ${tmp_path}

dl "${tmp_path}" "/openlitespeed/openlitespeed-${version}-${arch}-linux.tgz"
tar -zxf openlitespeed-${version}-${arch}-linux.tgz
rm -f openlitespeed-${version}-${arch}-linux.tgz
cd openlitespeed

# 替换程序文件
systemctl stop openlitespeed
cp -f bin/openlitespeed bin/lswsctrl ${ols_path}/bin/
cp -f modules/*.so ${ols_path}/modules/
cp -f conf/mime.properties ${ols_path}/conf/
rm -rf ${ols_path}/share/autoindex
cp -rf share/autoindex ${ols_path}/share/
chmod 755 ${ols_path}/bin/openlitespeed ${ols_path}/bin/lswsctrl
chmod -R 755 ${ols_path}/share
chmod 600 ${ols_path}/conf/mime.properties
cd /
rm -rf ${tmp_path}

systemctl start openlitespeed
if [ "$?" != "0" ]; then
    error "OpenLiteSpeed startup failed"
fi

acepanel app write openlitespeed ${channel} ${version}

echo -e $HR
echo "Upgrade successful"
echo -e $HR
