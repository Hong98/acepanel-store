#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

channel=${1}
version=${2}
alertmanager_version="0.35.0"
prom_path="${setup_path}/server/prometheus"

# 架构判断
if [ ${ARCH} == "x86_64" ]; then
    arch_name="amd64"
elif [ ${ARCH} == "aarch64" ]; then
    arch_name="arm64"
else
    error "Unsupported architecture"
fi

prom_file="prometheus-${version}.linux-${arch_name}.tar.xz"
am_file="alertmanager-${alertmanager_version}.linux-${arch_name}.tar.xz"

# 下载并解压 Prometheus
cd ${prom_path}
dl "${prom_path}" "/prometheus/${prom_file}"

tar -Jxvf ${prom_file}
rm -f ${prom_file}
prom_extracted="prometheus-${version}.linux-${arch_name}"
if [ ! -d "${prom_extracted}" ]; then
    error "Prometheus extraction failed"
fi

# 替换 Prometheus 二进制
systemctl stop prometheus
rm -f ${prom_path}/prometheus ${prom_path}/promtool
mv ${prom_extracted}/prometheus ${prom_path}/
mv ${prom_extracted}/promtool ${prom_path}/
rm -rf ${prom_extracted}

if [ ! -f "${prom_path}/prometheus" ]; then
    error "Prometheus binary not found after extraction"
fi

# 下载并解压 Alertmanager
dl "${prom_path}" "/prometheus/${am_file}"

tar -Jxvf ${am_file}
rm -f ${am_file}
am_extracted="alertmanager-${alertmanager_version}.linux-${arch_name}"
if [ ! -d "${am_extracted}" ]; then
    error "Alertmanager extraction failed"
fi

# 替换 Alertmanager 二进制
systemctl stop alertmanager
rm -f ${prom_path}/alertmanager/alertmanager ${prom_path}/alertmanager/amtool
mv ${am_extracted}/alertmanager ${prom_path}/alertmanager/
mv ${am_extracted}/amtool ${prom_path}/alertmanager/
rm -rf ${am_extracted}

if [ ! -f "${prom_path}/alertmanager/alertmanager" ]; then
    error "Alertmanager binary not found after extraction"
fi

# 权限
chown -R www:www ${prom_path}
chmod -R 700 ${prom_path}

systemctl start prometheus
systemctl start alertmanager

acepanel app write prometheus ${channel} ${version}

echo -e $HR
echo "Upgrade successful"
echo -e $HR
