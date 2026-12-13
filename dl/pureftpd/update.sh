#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

channel=${1}
version=${2}
pureftpd_path="${setup_path}/server/pure-ftpd"
j=$(calculate_j)

# 预检查，手动停止的不算异常，更新后保持停止
check_service pure-ftpd && running=true || running=false

# 准备安装目录
\cp -f ${pureftpd_path}/etc/pureftpd.passwd /tmp/pureftpd.passwd
\cp -f ${pureftpd_path}/etc/pureftpd.pdb /tmp/pureftpd.pdb
\cp -f ${pureftpd_path}/etc/pureftpd.conf /tmp/pureftpd.conf
systemctl stop pure-ftpd.service

cd ${pureftpd_path}
rm -rf src

dl "${pureftpd_path}" "/pureftpd/pure-ftpd-${version}.tar.gz"

tar -xvf pure-ftpd-${version}.tar.gz
rm -f pure-ftpd-${version}.tar.gz
mv pure-ftpd-${version} src
cd src
chmod +x configure

# 自定义编译参数
run_custom_pre pureftpd
eval "custom_args=($(get_custom_args pureftpd))"

./configure --prefix=${pureftpd_path} CFLAGS=-O2 --with-puredb --with-quotas --with-cookie --with-virtualhosts --with-diraliases --with-sysquotas --with-ratios --with-altlog --with-paranoidmsg --with-shadow --with-welcomemsg --with-throttling --with-uploadscript --with-rfc2640 --with-ftpwho --with-tls "${custom_args[@]}"
if [ "$?" != "0" ]; then
    error "Compilation initialization failed"
fi

make "-j${j}"
if [ "$?" != "0" ]; then
    error "Compilation failed"
fi

# 停止已有服务
systemctl stop pure-ftpd

make install
if [ ! -f "${pureftpd_path}/bin/pure-pw" ]; then
    error "Installation failed"
fi

# 还原配置
\cp -f /tmp/pureftpd.passwd ${pureftpd_path}/etc/pureftpd.passwd
\cp -f /tmp/pureftpd.pdb ${pureftpd_path}/etc/pureftpd.pdb
\cp -f /tmp/pureftpd.conf ${pureftpd_path}/etc/pureftpd.conf

systemctl daemon-reload
if [ "${running}" == "true" ]; then
    systemctl start pure-ftpd
fi

acepanel app write pureftpd ${channel} ${version}

echo -e $HR
echo "Upgrade successful"
echo -e $HR
