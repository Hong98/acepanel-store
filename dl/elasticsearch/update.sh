#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

channel=${1}
version=${2}
es_path="${setup_path}/server/elasticsearch"

# 预检查，手动停止的不算异常，更新后保持停止
check_service elasticsearch && running=true || running=false

# 架构判断
if [ ${ARCH} == "x86_64" ]; then
    arch_name="x86_64"
elif [ ${ARCH} == "aarch64" ]; then
    arch_name="aarch64"
else
    error "Unsupported architecture"
fi

es_file="elasticsearch-${version}-linux-${arch_name}.tar.gz"

# 备份配置和数据
cp -a ${es_path}/config /tmp/es_config_bak
cp -a ${es_path}/data /tmp/es_data_bak

# 停止服务
systemctl stop elasticsearch

# 清理旧文件（保留备份）
rm -rf ${es_path}
mkdir -p ${es_path}
cd ${es_path}

# 下载
dl "${es_path}" "https://artifacts.elastic.co/downloads/elasticsearch/${es_file}"

# 解压
tar -xzf ${es_file}
rm -f ${es_file}
es_extracted="elasticsearch-${version}"
if [ ! -d "${es_extracted}" ]; then
    error "ElasticSearch extraction failed"
fi
mv ${es_extracted}/* ${es_path}/
rm -rf ${es_extracted}

if [ ! -f "${es_path}/bin/elasticsearch" ]; then
    error "ElasticSearch binary not found after extraction"
fi

# 恢复配置和数据（只恢复用户配置，不覆盖新版本的 jvm.options 等系统文件）
cp -a /tmp/es_config_bak/elasticsearch.yml ${es_path}/config/elasticsearch.yml
if [ -d "/tmp/es_config_bak/jvm.options.d" ]; then
    cp -a /tmp/es_config_bak/jvm.options.d/* ${es_path}/config/jvm.options.d/ 2>/dev/null
fi
cp -a /tmp/es_data_bak ${es_path}/data
rm -rf /tmp/es_config_bak /tmp/es_data_bak

mkdir -p ${es_path}/logs

# 权限
chown -R elasticsearch:elasticsearch ${es_path}
chmod -R 700 ${es_path}

if [ "${running}" == "true" ]; then
    systemctl start elasticsearch
fi

acepanel app write elasticsearch ${channel} ${version}

echo -e $HR
echo "Upgrade successful"
echo -e $HR
