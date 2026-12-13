#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

channel=${1}
version=${2}
pgadmin_path="${setup_path}/server/pgadmin"
in_china=$(curl --retry 2 -m 10 -L -k https://www.qualcomm.cn/cdn-cgi/trace 2>/dev/null | grep -qx 'loc=CN' && echo "true" || echo "false")

if [ ! -f "${pgadmin_path}/venv/bin/pip3" ]; then
    error "pgAdmin is not installed"
fi

# 虚拟环境软链到面板 Python，环境被卸载后无法升级
${pgadmin_path}/venv/bin/python3 -c '' >/dev/null 2>&1 || error "The Python environment used by pgAdmin is missing, please reinstall pgAdmin."

# 国内使用镜像源加速
if ${in_china}; then
    export PIP_INDEX_URL="https://mirrors.tencent.com/pypi/simple/"
fi

systemctl stop pgadmin

# 升级 pgAdmin
${pgadmin_path}/venv/bin/pip3 install --no-cache-dir --upgrade pgadmin4==${version}
if [ "$?" != "0" ]; then
    systemctl start pgadmin
    error "Failed to upgrade pgAdmin"
fi

# 定位 pgAdmin 包目录并迁移配置数据库
pgadmin_pkg=$(find ${pgadmin_path}/venv/lib -maxdepth 3 -type d -name pgadmin4 | head -1)
if [ -z "${pgadmin_pkg}" ]; then
    systemctl start pgadmin
    error "Failed to locate pgAdmin package"
fi
${pgadmin_path}/venv/bin/python3 ${pgadmin_pkg}/setup.py setup-db
if [ "$?" != "0" ]; then
    systemctl start pgadmin
    error "Failed to migrate pgAdmin database"
fi

# 重建 CLI 入口与服务文件，包路径变化时自动修正
cat >${pgadmin_path}/cli <<EOF
#!/bin/bash
exec ${pgadmin_path}/venv/bin/pgadmin4-cli "\$@"
EOF
chmod 700 ${pgadmin_path}/cli

cat >/etc/systemd/system/pgadmin.service <<EOF
[Unit]
Description=pgAdmin web interface for PostgreSQL
After=network.target

[Service]
Type=simple
User=www
Group=www
EnvironmentFile=${pgadmin_path}/pgadmin.conf
ExecStart=${pgadmin_path}/venv/bin/gunicorn --bind \${PGADMIN_LISTEN} --workers=1 --threads=25 --chdir ${pgadmin_pkg} pgAdmin4:app
Restart=always
RestartSec=5s

[Install]
WantedBy=multi-user.target
EOF
chmod 644 /etc/systemd/system/pgadmin.service

chown -R www:www ${pgadmin_path}

systemctl daemon-reload
systemctl start pgadmin

acepanel app write pgadmin ${channel} ${version}

echo -e $HR
echo "Upgrade successful"
echo -e $HR
