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

if [ ! -d "${grafana_path}" ]; then
    mkdir -p ${grafana_path}
fi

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

# 展平目录结构
grafana_extracted="grafana-${version}-${arch_name}"
if [ ! -d "${grafana_extracted}" ]; then
    rm -rf ${grafana_path}
    error "Grafana extraction failed"
fi

mv ${grafana_extracted}/* ${grafana_path}/
rm -rf ${grafana_extracted}

if [ ! -f "${grafana_path}/bin/grafana" ] && [ ! -f "${grafana_path}/bin/grafana-server" ]; then
    rm -rf ${grafana_path}
    error "Grafana binary not found after extraction"
fi

# 创建数据目录
mkdir -p ${grafana_path}/{data,logs,plugins}

# 修改 admin 密码
admin_password=$(cat /dev/urandom | head -n 16 | sha256sum | head -c 16)
sed -i "s/^admin_password = admin$/admin_password = ${admin_password}/" ${grafana_path}/conf/defaults.ini

# 权限
chown -R www:www ${grafana_path}
chmod -R 700 ${grafana_path}
ln -sf ${grafana_path}/bin/grafana /usr/local/bin/grafana

# systemd 服务
cat >/etc/systemd/system/grafana.service <<EOF
[Unit]
Description=Grafana
Wants=network-online.target
After=network-online.target

[Service]
Type=simple
User=www
Group=www
WorkingDirectory=${grafana_path}
RuntimeDirectory=grafana
RuntimeDirectoryMode=0750
ExecStart=${grafana_path}/bin/grafana server \\
    --homepath=${grafana_path} \\
    cfg:default.paths.data=${grafana_path}/data \\
    cfg:default.paths.logs=${grafana_path}/logs \\
    cfg:default.paths.plugins=${grafana_path}/plugins \\
    cfg:default.paths.provisioning=${grafana_path}/conf/provisioning

Restart=on-failure
RestartSec=5
LimitNOFILE=10000
TimeoutStopSec=20

NoNewPrivileges=true
ProtectHome=true
ProtectSystem=full
ProtectControlGroups=true
ProtectKernelModules=true
ProtectKernelTunables=true
PrivateDevices=true
PrivateTmp=true
RestrictAddressFamilies=AF_INET AF_INET6 AF_UNIX
UMask=0027

[Install]
WantedBy=multi-user.target
EOF

chmod 644 /etc/systemd/system/grafana.service

systemctl daemon-reload
systemctl enable --now grafana

# 防火墙
firewall_allow 3000/tcp

# 自动配置 Prometheus 数据源
prom_path="${setup_path}/server/prometheus"
if [ -d "${prom_path}" ] && [ -f "${prom_path}/prometheus" ]; then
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
    fi
fi

acepanel app write grafana ${channel} ${version}

echo -e $HR
echo "Grafana ${version} installation successful"
echo "Visit http://IP:3000 , account: admin / ${admin_password}"
echo -e $HR
