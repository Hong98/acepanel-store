#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

channel=${1}
version=${2}
rocketmq_path="${setup_path}/server/rocketmq"

# 预检查，手动停止的不算异常，更新后保持停止
check_service rocketmq-namesrv && namesrv_running=true || namesrv_running=false
check_service rocketmq-broker && broker_running=true || broker_running=false

rocketmq_file="rocketmq-all-${version}-bin-release.zip"

# 备份配置和数据
cp -a ${rocketmq_path}/conf /tmp/rocketmq_conf_bak
cp -a ${rocketmq_path}/store /tmp/rocketmq_store_bak

# 停止服务
systemctl stop rocketmq-broker
systemctl stop rocketmq-namesrv

# 清理旧文件
rm -rf ${rocketmq_path}
mkdir -p ${rocketmq_path}
cd ${rocketmq_path}

# 下载
dl "${rocketmq_path}" "/rocketmq/${rocketmq_file}"

# 解压
unzip -q ${rocketmq_file}
rm -f ${rocketmq_file}
rocketmq_extracted="rocketmq-all-${version}-bin-release"
if [ ! -d "${rocketmq_extracted}" ]; then
    error "RocketMQ extraction failed"
fi
mv ${rocketmq_extracted}/* ${rocketmq_path}/
rm -rf ${rocketmq_extracted}

if [ ! -f "${rocketmq_path}/bin/mqnamesrv" ]; then
    error "RocketMQ binary not found after extraction"
fi

# 恢复配置和数据
cp -a /tmp/rocketmq_conf_bak/* ${rocketmq_path}/conf/
cp -a /tmp/rocketmq_store_bak ${rocketmq_path}/store
rm -rf /tmp/rocketmq_conf_bak /tmp/rocketmq_store_bak

mkdir -p ${rocketmq_path}/logs

# 权限
chown -R rocketmq:rocketmq ${rocketmq_path}
chmod -R 700 ${rocketmq_path}

if [ "${namesrv_running}" == "true" ]; then
    systemctl start rocketmq-namesrv
fi
if [ "${broker_running}" == "true" ]; then
    systemctl start rocketmq-broker
fi

acepanel app write rocketmq ${channel} ${version}

echo -e $HR
echo "Upgrade successful"
echo -e $HR
