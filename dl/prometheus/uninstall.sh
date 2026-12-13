#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

prom_path="${setup_path}/server/prometheus"

# 清理所有 exporter 服务
if [ -d "${prom_path}/exporters" ]; then
    for exporter_dir in ${prom_path}/exporters/*/; do
        if [ -d "${exporter_dir}" ]; then
            exporter_name=$(basename "${exporter_dir}")
            systemctl stop prometheus-${exporter_name} 2>/dev/null
            systemctl disable prometheus-${exporter_name} 2>/dev/null
            rm -f /etc/systemd/system/prometheus-${exporter_name}.service
        fi
    done
fi

# 停止主服务
systemctl stop prometheus
systemctl stop alertmanager
systemctl disable prometheus
systemctl disable alertmanager

# 删除符号链接
rm -f /usr/local/bin/prometheus
rm -f /usr/local/bin/promtool
rm -f /usr/local/bin/alertmanager
rm -f /usr/local/bin/amtool

# 删除安装目录
rm -rf ${prom_path}

# 删除 systemd 文件
rm -f /etc/systemd/system/prometheus.service
rm -f /etc/systemd/system/alertmanager.service
systemctl daemon-reload

acepanel app remove prometheus
echo -e $HR
echo "Prometheus uninstall successful"
echo -e $HR
