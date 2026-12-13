#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

channel=${1}
version=${2}
valkey_path="${setup_path}/server/valkey"

# 预检查，手动停止的不算异常，更新后保持停止
check_service valkey && running=true || running=false

# 读取信息
valkey_config="${valkey_path}/valkey.conf"
valkey_port=$(cat ${valkey_config} | grep 'port ' | grep -v '#' | awk '{print $2}')
valkey_pass=$(cat ${valkey_config} | grep 'requirepass ' | grep -v '#' | awk '{print $2}')
valkey_host=$(cat ${valkey_config} | grep 'bind ' | grep -v '#' | awk '{print $2}')
valkey_dir=$(cat ${valkey_config} | grep 'dir ' | grep -v '#' | awk '{print $2}')

# 备份，停止状态下数据已在关闭时落盘
if [ "${running}" == "true" ] && [ -z "${valkey_pass}" ]; then
    valkey-cli -p ${valkey_port} <<EOF
SAVE
EOF
elif [ "${running}" == "true" ]; then
    valkey-cli -p ${valkey_port} -a ${valkey_pass} <<EOF
SAVE
EOF
fi
mv -f ${valkey_dir}/dump.rdb /tmp/valkeydump.rdb.bak 2>/dev/null

# 准备目录
rm -rf ${valkey_path}
mkdir -p ${valkey_path}
cd ${valkey_path}

# 下载源码
dl "${valkey_path}" "/valkey/valkey-${version}.zip"

unzip -o valkey-${version}.zip
rm -f valkey-${version}.zip
mv valkey-${version}/* ./ && rm -rf valkey-${version}
mkdir -p ${valkey_path}/bin

make BUILD_TLS=yes USE_SYSTEMD=yes -j${CORES}
if [ "$?" != "0" ]; then
    error "Compilation failed"
fi

# 停止已有服务
systemctl stop valkey

make PREFIX=${valkey_path} install
if [ ! -f "${valkey_path}/bin/valkey-server" ]; then
    error "Installation failed"
fi

# 设置配置文件
sed -i "s|dir \./|dir ${valkey_path}/|g" ${valkey_path}/valkey.conf
sed -i 's/# supervised.*/supervised systemd/g' ${valkey_path}/valkey.conf
sed -i 's/# maxmemory-policy.*/maxmemory-policy volatile-lfu/g' ${valkey_path}/valkey.conf
sed -i "s|pidfile.*|pidfile ${valkey_path}/valkey.pid|g" ${valkey_path}/valkey.conf

if [ ${ARCH} == "aarch64" ]; then
    echo "ignore-warnings ARM64-COW-BUG" >>${valkey_path}/valkey.conf
fi

# 恢复配置
if [ -n "${valkey_pass}" ]; then
    sed -i "s!# requirepass .*!requirepass ${valkey_pass}!g" ${valkey_path}/valkey.conf
fi
if [ -n "${valkey_host}" ]; then
    sed -i "s!bind .*!bind ${valkey_host}!g" ${valkey_path}/valkey.conf
fi
if [ -n "${valkey_port}" ]; then
    sed -i "s!port .*!port ${valkey_port}!g" ${valkey_path}/valkey.conf
fi
if [ -n "${valkey_dir}" ]; then
    sed -i "s!dir .*!dir ${valkey_dir}!g" ${valkey_path}/valkey.conf
fi

# 恢复数据
if [ -f "/tmp/valkeydump.rdb.bak" ]; then
    mv /tmp/valkeydump.rdb.bak ${valkey_dir}/dump.rdb
fi

chown -R valkey:valkey ${valkey_path}
chmod -R 700 ${valkey_path}

# 设置软链接
ln -sf ${valkey_path}/bin/* /usr/local/bin/

systemctl daemon-reload
if [ "${running}" == "true" ]; then
    systemctl start valkey
fi

acepanel app write valkey ${channel} ${version}

echo -e $HR
echo "Upgrade successful"
echo -e $HR
