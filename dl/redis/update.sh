#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

channel=${1}
version=${2}
redis_path="${setup_path}/server/redis"

# 预检查，手动停止的不算异常，更新后保持停止
check_service redis && running=true || running=false

# 读取信息
redis_config="${redis_path}/redis.conf"
redis_port=$(cat ${redis_config} | grep 'port ' | grep -v '#' | awk '{print $2}')
redis_pass=$(cat ${redis_config} | grep 'requirepass ' | grep -v '#' | awk '{print $2}')
redis_host=$(cat ${redis_config} | grep 'bind ' | grep -v '#' | awk '{print $2}')
redis_dir=$(cat ${redis_config} | grep 'dir ' | grep -v '#' | awk '{print $2}')

# 备份，停止状态下数据已在关闭时落盘
if [ "${running}" == "true" ] && [ -z "${redis_pass}" ]; then
    redis-cli -p ${redis_port} <<EOF
SAVE
EOF
elif [ "${running}" == "true" ]; then
    redis-cli -p ${redis_port} -a ${redis_pass} <<EOF
SAVE
EOF
fi
mv -f ${redis_dir}/redisdump.rdb /tmp/redisdump.rdb.bak

# 准备目录
rm -rf ${redis_path}
mkdir -p ${redis_path}
cd ${redis_path}

# 下载源码
dl "${redis_path}" "/redis/redis-${version}.zip"

unzip -o redis-${version}.zip
rm -f redis-${version}.zip
mv redis-${version}/* ./ && rm -rf redis-${version}
mkdir -p ${redis_path}/bin

make BUILD_TLS=yes USE_SYSTEMD=yes -j${CORES}
if [ "$?" != "0" ]; then
    error "Compilation failed"
fi

# 停止已有服务
systemctl stop redis

make PREFIX=${redis_path} install
if [ ! -f "${redis_path}/bin/redis-server" ]; then
    error "Installation failed"
fi

# 设置配置文件
sed -i "s|dir \./|dir ${redis_path}/|g" ${redis_path}/redis.conf
sed -i 's/# supervised.*/supervised systemd/g' ${redis_path}/redis.conf
sed -i 's/# maxmemory-policy.*/maxmemory-policy volatile-lfu/g' ${redis_path}/redis.conf
sed -i 's|pidfile.*|pidfile ${redis_path}/redis.pid|g' ${redis_path}/redis.conf

if [ ${ARCH} == "aarch64" ]; then
    echo "ignore-warnings ARM64-COW-BUG" >>${redis_path}/redis.conf
fi

# 恢复配置
if [ -n "${redis_pass}" ]; then
    sed -i "s!# requirepass .*!requirepass ${redis_pass}!g" ${redis_path}/redis.conf
fi
if [ -n "${redis_host}" ]; then
    sed -i "s!bind .*!bind ${redis_host}!g" ${redis_path}/redis.conf
fi
if [ -n "${redis_port}" ]; then
    sed -i "s!port .*!port ${redis_port}!g" ${redis_path}/redis.conf
fi
if [ -n "${redis_dir}" ]; then
    sed -i "s!dir .*!dir ${redis_dir}!g" ${redis_path}/redis.conf
fi

# 恢复数据
if [ -f "/tmp/redisdump.rdb.bak" ]; then
    mv /tmp/redisdump.rdb.bak ${redis_dir}/redisdump.rdb
fi

chown -R redis:redis ${redis_path}
chmod -R 700 ${redis_path}

# 设置服务
\cp -f utils/systemd-redis_server.service /etc/systemd/system/redis.service
sed -i "s!ExecStart=.*!ExecStart=${redis_path}/bin/redis-server ${redis_path}/redis.conf!g" /etc/systemd/system/redis.service
sed -i "s!#User=.*!User=redis!g" /etc/systemd/system/redis.service
sed -i "s!#Group=.*!Group=redis!g" /etc/systemd/system/redis.service
sed -i "s!#WorkingDirectory=.*!WorkingDirectory=${redis_path}!g" /etc/systemd/system/redis.service
sed -i "s!TimeoutStartSec=.*!TimeoutStartSec=30s!g" /etc/systemd/system/redis.service
sed -i "s!TimeoutStopSec=.*!TimeoutStopSec=30s!g" /etc/systemd/system/redis.service

chmod 644 /etc/systemd/system/redis.service

systemctl daemon-reload
if [ "${running}" == "true" ]; then
    systemctl start redis
fi

acepanel app write redis ${channel} ${version}

echo -e $HR
echo "Upgrade successful"
echo -e $HR
