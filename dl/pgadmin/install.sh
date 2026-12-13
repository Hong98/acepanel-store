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

# 检测面板 Python 环境（优先使用高版本，最低要求 Python 3.9）
python_home=""
python_ver=0
for dir in ${setup_path}/server/python/*/; do
    [ -f "${dir}bin/python3" ] || continue
    ver=$("${dir}bin/python3" -c 'import sys; print(sys.version_info[0]*1000+sys.version_info[1])' 2>/dev/null)
    if [ "${ver:-0}" -ge 3009 ] && [ "${ver:-0}" -gt "${python_ver}" ]; then
        python_home="${dir%/}"
        python_ver=${ver}
    fi
done
if [ -z "${python_home}" ]; then
    error "Python 3.9+ is not installed. pgAdmin requires Python 3.9 or higher, please install it first via the panel."
fi

# 准备目录,sessions 目录必须预建否则会话无法保存
rm -rf ${pgadmin_path}
mkdir -p ${pgadmin_path}/data/sessions ${pgadmin_path}/data/storage ${pgadmin_path}/logs

# 创建虚拟环境
${python_home}/bin/python3 -m venv ${pgadmin_path}/venv
if [ ! -f "${pgadmin_path}/venv/bin/pip3" ]; then
    rm -rf ${pgadmin_path}
    error "Failed to create Python virtual environment"
fi

# 国内使用镜像源加速
if ${in_china}; then
    export PIP_INDEX_URL="https://mirrors.tencent.com/pypi/simple/"
fi

# 安装 pgAdmin 与 gunicorn
${pgadmin_path}/venv/bin/pip3 install --no-cache-dir pgadmin4==${version} gunicorn
if [ "$?" != "0" ]; then
    rm -rf ${pgadmin_path}
    error "Failed to install pgAdmin"
fi

# 定位 pgAdmin 包目录
pgadmin_pkg=$(find ${pgadmin_path}/venv/lib -maxdepth 3 -type d -name pgadmin4 | head -1)
if [ -z "${pgadmin_pkg}" ]; then
    rm -rf ${pgadmin_path}
    error "Failed to locate pgAdmin package"
fi

# 写入系统级配置（/etc/pgadmin 不受 pip 升级影响）
mkdir -p /etc/pgadmin
cat >/etc/pgadmin/config_system.py <<EOF
SERVER_MODE = True
DATA_DIR = '${pgadmin_path}/data'
LOG_FILE = '${pgadmin_path}/logs/pgadmin.log'
SQLITE_PATH = '${pgadmin_path}/data/pgadmin.db'
SESSION_DB_PATH = '${pgadmin_path}/data/sessions'
STORAGE_DIR = '${pgadmin_path}/data/storage'
AZURE_CREDENTIAL_CACHE_DIR = '${pgadmin_path}/data/azurecredentialcache'
KERBEROS_CCACHE_DIR = '${pgadmin_path}/data/kerberoscache'
EOF

# 初始化配置数据库（非交互，生成随机初始账号与密码）
admin_email="admin_$(cat /dev/urandom | head -n 16 | sha256sum | head -c 6)@acepanel.net"
admin_password=$(cat /dev/urandom | head -n 16 | sha256sum | head -c 16)
PGADMIN_SETUP_EMAIL=${admin_email} PGADMIN_SETUP_PASSWORD=${admin_password} ${pgadmin_path}/venv/bin/python3 ${pgadmin_pkg}/setup.py setup-db
if [ "$?" != "0" ]; then
    rm -rf ${pgadmin_path}
    error "Failed to initialize pgAdmin database"
fi

# 保存初始凭据供面板展示
cat >${pgadmin_path}/credential <<EOF
${admin_email}
${admin_password}
EOF

# 端口配置（systemd EnvironmentFile）
cat >${pgadmin_path}/pgadmin.conf <<EOF
PGADMIN_LISTEN=0.0.0.0:5050
EOF

# 稳定的 CLI 入口，面板只依赖此路径，上游命令名变化时仅需调整脚本
cat >${pgadmin_path}/cli <<EOF
#!/bin/bash
exec ${pgadmin_path}/venv/bin/pgadmin4-cli "\$@"
EOF
chmod 700 ${pgadmin_path}/cli

chown -R www:www ${pgadmin_path}
chmod -R 700 ${pgadmin_path}

# 写入服务文件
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

systemctl daemon-reload
systemctl enable --now pgadmin

# 放行端口
firewall_allow 5050/tcp

acepanel app write pgadmin ${channel} ${version}

echo -e $HR
echo "Installation successful"
echo "Access: http://IP:5050 Login: ${admin_email} / ${admin_password}"
echo -e $HR
