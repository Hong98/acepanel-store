#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

channel=${1}
version=${2}
ch_path="${setup_path}/server/clickhouse"

# 预检查，手动停止的不算异常，更新后保持停止
check_service clickhouse-server && running=true || running=false

# 架构判断
if [ ${ARCH} == "x86_64" ]; then
    arch_name="amd64"
elif [ ${ARCH} == "aarch64" ]; then
    arch_name="arm64"
else
    error "Unsupported architecture"
fi

ch_file="clickhouse-${version}-${arch_name}.7z"

cp -a ${ch_path}/config /tmp/ch_config_bak

# 停止服务
systemctl stop clickhouse-server

# 清理旧的二进制
rm -f ${ch_path}/bin/clickhouse
mkdir -p ${ch_path}
cd ${ch_path}

# 下载新版本
dl "${ch_path}" "/clickhouse/${ch_file}"

# 解压
7z x ${ch_file}
rm -f ${ch_file}

ch_extracted="clickhouse-common-static-${version}"
if [ ! -d "${ch_extracted}" ]; then
    error "ClickHouse extraction failed"
fi
mv ${ch_extracted}/usr/bin/clickhouse ${ch_path}/bin/clickhouse
rm -rf ${ch_extracted}

if [ ! -f "${ch_path}/bin/clickhouse" ]; then
    error "ClickHouse binary not found after extraction"
fi

chmod +x ${ch_path}/bin/clickhouse

# 恢复配置
cp -a /tmp/ch_config_bak/* ${ch_path}/config/ 2>/dev/null
rm -rf /tmp/ch_config_bak

mkdir -p ${ch_path}/{tmp,log}

# 权限
chown -R clickhouse:clickhouse ${ch_path}
chmod -R 700 ${ch_path}

if [ "${running}" == "true" ]; then
    systemctl start clickhouse-server
fi

acepanel app write clickhouse ${channel} ${version}

echo -e $HR
echo "Upgrade successful"
echo -e $HR
