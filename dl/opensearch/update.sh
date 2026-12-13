#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

channel=${1}
version=${2}
os_path="${setup_path}/server/opensearch"

# 预检查，手动停止的不算异常，更新后保持停止
check_service opensearch && running=true || running=false

# 架构判断
if [ ${ARCH} == "x86_64" ]; then
    arch_name="x64"
elif [ ${ARCH} == "aarch64" ]; then
    arch_name="arm64"
else
    error "Unsupported architecture"
fi

os_file="opensearch-${version}-linux-${arch_name}.tar.gz"

# 备份配置和数据
cp -a ${os_path}/config /tmp/os_config_bak
cp -a ${os_path}/data /tmp/os_data_bak

# 停止服务
systemctl stop opensearch

# 清理旧文件
rm -rf ${os_path}
mkdir -p ${os_path}
cd ${os_path}

# 下载
dl "${os_path}" "https://artifacts.opensearch.org/releases/bundle/opensearch/${version}/${os_file}"

# 解压
tar -xzf ${os_file}
rm -f ${os_file}
os_extracted="opensearch-${version}"
if [ ! -d "${os_extracted}" ]; then
    error "OpenSearch extraction failed"
fi
mv ${os_extracted}/* ${os_path}/
rm -rf ${os_extracted}

if [ ! -f "${os_path}/bin/opensearch" ]; then
    error "OpenSearch binary not found after extraction"
fi

# 恢复配置和数据
cp -a /tmp/os_config_bak/* ${os_path}/config/
cp -a /tmp/os_data_bak ${os_path}/data
rm -rf /tmp/os_config_bak /tmp/os_data_bak

mkdir -p ${os_path}/logs

# 权限
chown -R opensearch:opensearch ${os_path}
chmod -R 700 ${os_path}

if [ "${running}" == "true" ]; then
    systemctl start opensearch
fi

acepanel app write opensearch ${channel} ${version}

echo -e $HR
echo "Upgrade successful"
echo -e $HR
