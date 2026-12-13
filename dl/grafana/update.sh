#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

channel=${1}
version=${2}
grafana_path="${setup_path}/server/grafana"

# 架构判断
if [ ${ARCH} == "x86_64" ]; then
    arch_name="amd64"
elif [ ${ARCH} == "aarch64" ]; then
    arch_name="arm64"
else
    error "Unsupported architecture"
fi

grafana_file="grafana-${version}-${arch_name}.tar.xz"

# 下载
cd ${grafana_path}
dl "${grafana_path}" "/grafana/${grafana_file}"

# 解压
tar -Jxvf ${grafana_file}
rm -f ${grafana_file}

grafana_extracted="grafana-${version}-${arch_name}"
if [ ! -d "${grafana_extracted}" ]; then
    error "Grafana extraction failed"
fi

# 停止服务
systemctl stop grafana

# 备份用户数据
\cp -rf ${grafana_path}/data /tmp/grafana_data_bak
\cp -rf ${grafana_path}/plugins /tmp/grafana_plugins_bak
\cp -rf ${grafana_path}/logs /tmp/grafana_logs_bak
if [ -f "${grafana_path}/conf/custom.ini" ]; then
    \cp -f ${grafana_path}/conf/custom.ini /tmp/grafana_custom_ini_bak
fi

# 清除旧版应用文件
find ${grafana_path} -maxdepth 1 -mindepth 1 ! -name 'data' ! -name 'logs' ! -name 'plugins' ! -name "${grafana_extracted}" -exec rm -rf {} +

# 删除新版包内的 data 子目录
rm -rf ${grafana_extracted}/data

# 展平新版本
mv ${grafana_extracted}/* ${grafana_path}/
rm -rf ${grafana_extracted}

if [ ! -f "${grafana_path}/bin/grafana" ] && [ ! -f "${grafana_path}/bin/grafana-server" ]; then
    error "Grafana extraction failed"
fi

# 确保数据目录存在
mkdir -p ${grafana_path}/{data,logs,plugins}

# 恢复备份数据
\cp -rf /tmp/grafana_data_bak/* ${grafana_path}/data/ 2>/dev/null
\cp -rf /tmp/grafana_plugins_bak/* ${grafana_path}/plugins/ 2>/dev/null
\cp -rf /tmp/grafana_logs_bak/* ${grafana_path}/logs/ 2>/dev/null
if [ -f "/tmp/grafana_custom_ini_bak" ]; then
    \cp -f /tmp/grafana_custom_ini_bak ${grafana_path}/conf/custom.ini
fi

# 清理备份
rm -rf /tmp/grafana_data_bak /tmp/grafana_plugins_bak /tmp/grafana_logs_bak /tmp/grafana_custom_ini_bak

# 权限
chown -R www:www ${grafana_path}
chmod -R 700 ${grafana_path}

systemctl start grafana

acepanel app write grafana ${channel} ${version}

echo -e $HR
echo "Upgrade successful"
echo -e $HR
