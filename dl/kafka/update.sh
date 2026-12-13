#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

channel=${1}
version=${2}
kafka_path="${setup_path}/server/kafka"

# 预检查，手动停止的不算异常，更新后保持停止
check_service kafka && running=true || running=false

kafka_file="kafka_2.13-${version}.tgz"

# 备份配置和数据
cp -a ${kafka_path}/config /tmp/kafka_config_bak
cp -a ${kafka_path}/data /tmp/kafka_data_bak

# 停止服务
systemctl stop kafka

# 清理旧文件
rm -rf ${kafka_path}
mkdir -p ${kafka_path}
cd ${kafka_path}

# 下载
dl "${kafka_path}" "/kafka/${kafka_file}"

# 解压
tar -xzf ${kafka_file}
rm -f ${kafka_file}
kafka_extracted="kafka_2.13-${version}"
if [ ! -d "${kafka_extracted}" ]; then
    error "Kafka extraction failed"
fi
mv ${kafka_extracted}/* ${kafka_path}/
rm -rf ${kafka_extracted}

if [ ! -f "${kafka_path}/bin/kafka-server-start.sh" ]; then
    error "Kafka binary not found after extraction"
fi

# 恢复配置和数据
cp -a /tmp/kafka_config_bak/* ${kafka_path}/config/
cp -a /tmp/kafka_data_bak ${kafka_path}/data
rm -rf /tmp/kafka_config_bak /tmp/kafka_data_bak

# 权限
chown -R kafka:kafka ${kafka_path}
chmod -R 700 ${kafka_path}

if [ "${running}" == "true" ]; then
    systemctl start kafka
fi

acepanel app write kafka ${channel} ${version}

echo -e $HR
echo "Upgrade successful"
echo -e $HR
