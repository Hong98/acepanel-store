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

if [ ! -d "${prom_path}" ]; then
    mkdir -p ${prom_path}
fi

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

# 下载 Prometheus
cd ${prom_path}
dl "${prom_path}" "/prometheus/${prom_file}"

# 解压 Prometheus
tar -Jxvf ${prom_file}
rm -f ${prom_file}
prom_extracted="prometheus-${version}.linux-${arch_name}"
if [ ! -d "${prom_extracted}" ]; then
    rm -rf ${prom_path}
    error "Prometheus extraction failed"
fi

mv ${prom_extracted}/prometheus ${prom_path}/
mv ${prom_extracted}/promtool ${prom_path}/
rm -rf ${prom_extracted}

if [ ! -f "${prom_path}/prometheus" ]; then
    rm -rf ${prom_path}
    error "Prometheus binary not found after extraction"
fi

# 下载 Alertmanager
dl "${prom_path}" "/prometheus/${am_file}"

# 解压 Alertmanager
tar -Jxvf ${am_file}
rm -f ${am_file}
am_extracted="alertmanager-${alertmanager_version}.linux-${arch_name}"
if [ ! -d "${am_extracted}" ]; then
    rm -rf ${prom_path}
    error "Alertmanager extraction failed"
fi

mkdir -p ${prom_path}/alertmanager
mv ${am_extracted}/alertmanager ${prom_path}/alertmanager/
mv ${am_extracted}/amtool ${prom_path}/alertmanager/
rm -rf ${am_extracted}

if [ ! -f "${prom_path}/alertmanager/alertmanager" ]; then
    rm -rf ${prom_path}
    error "Alertmanager binary not found after extraction"
fi

# 创建目录
mkdir -p ${prom_path}/{data,rules,scrape_configs}
mkdir -p ${prom_path}/alertmanager/data
mkdir -p ${prom_path}/exporters

# Prometheus 配置
cat >${prom_path}/prometheus.yml <<EOF
global:
  scrape_interval: 15s
  evaluation_interval: 15s

alerting:
  alertmanagers:
    - static_configs:
        - targets:
            - 127.0.0.1:9093

rule_files:
  # - "rules/*.yml"

scrape_config_files:
  - "${prom_path}/scrape_configs/*.yml"

scrape_configs:
  - job_name: "prometheus"
    static_configs:
      - targets: ["127.0.0.1:9090"]
EOF

# Alertmanager 配置
cat >${prom_path}/alertmanager/alertmanager.yml <<'EOF'
global:
  resolve_timeout: 5m

route:
  receiver: "default"
  group_wait: 10s
  group_interval: 10s
  repeat_interval: 1h

receivers:
  - name: "default"
EOF

# 权限
chown -R www:www ${prom_path}
chmod -R 700 ${prom_path}
ln -sf ${prom_path}/prometheus /usr/local/bin/prometheus
ln -sf ${prom_path}/promtool /usr/local/bin/promtool
ln -sf ${prom_path}/alertmanager/alertmanager /usr/local/bin/alertmanager
ln -sf ${prom_path}/alertmanager/amtool /usr/local/bin/amtool

# Prometheus systemd 服务
cat >/etc/systemd/system/prometheus.service <<EOF
[Unit]
Description=Prometheus
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=www
Group=www
ExecReload=/bin/kill -HUP \$MAINPID
ExecStart=${prom_path}/prometheus \\
    --config.file=${prom_path}/prometheus.yml \\
    --storage.tsdb.path=${prom_path}/data \\
    --storage.tsdb.retention.time=15d \\
    --web.listen-address=0.0.0.0:9090 \\
    --web.enable-lifecycle

SyslogIdentifier=prometheus
Restart=always
RestartSec=5
LimitNOFILE=65000

NoNewPrivileges=true
ProtectHome=true
ProtectSystem=strict
ProtectControlGroups=true
ProtectKernelModules=true
ProtectKernelTunables=true
ReadWritePaths=${prom_path}/data

[Install]
WantedBy=multi-user.target
EOF

# Alertmanager systemd 服务
cat >/etc/systemd/system/alertmanager.service <<EOF
[Unit]
Description=Prometheus Alertmanager
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=www
Group=www
ExecReload=/bin/kill -HUP \$MAINPID
ExecStart=${prom_path}/alertmanager/alertmanager \\
    --config.file=${prom_path}/alertmanager/alertmanager.yml \\
    --storage.path=${prom_path}/alertmanager/data \\
    --web.listen-address=0.0.0.0:9093

SyslogIdentifier=alertmanager
Restart=always
RestartSec=5

NoNewPrivileges=true
ProtectHome=true
ProtectSystem=strict
ProtectControlGroups=true
ProtectKernelModules=true
ProtectKernelTunables=true
ReadWritePaths=${prom_path}/alertmanager/data

[Install]
WantedBy=multi-user.target
EOF

chmod 644 /etc/systemd/system/prometheus.service
chmod 644 /etc/systemd/system/alertmanager.service

systemctl daemon-reload
systemctl enable --now prometheus
systemctl enable --now alertmanager

# 自动配置 Grafana 数据源
grafana_path="${setup_path}/server/grafana"
if [ -d "${grafana_path}" ]; then
    mkdir -p "${grafana_path}/conf/provisioning/datasources"
    if [ ! -f "${grafana_path}/conf/provisioning/datasources/panel.yml" ]; then
        cat > "${grafana_path}/conf/provisioning/datasources/panel.yml" <<'DSEOF'
apiVersion: 1
datasources:
  - name: Prometheus
    type: prometheus
    access: proxy
    url: http://127.0.0.1:9090
    isDefault: true
    editable: true
DSEOF
        chown www:www "${grafana_path}/conf/provisioning/datasources/panel.yml"
        systemctl restart grafana 2>/dev/null || true
    fi
fi

acepanel app write prometheus ${channel} ${version}

echo -e $HR
echo "Prometheus ${version} + Alertmanager ${alertmanager_version} installation successful"
echo -e $HR
