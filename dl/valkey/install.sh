#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

channel=${1}
version=${2}
valkey_path="${setup_path}/server/valkey"

if ! id -u "valkey" >/dev/null 2>&1; then
    groupadd valkey
    useradd -s /sbin/nologin -g valkey valkey
fi

# 安装依赖
if [ ${OS} == "rhel" ]; then
    dnf makecache -y
    dnf groupinstall "Development Tools" -y
    dnf install systemd-devel openssl-devel -y
elif [ ${OS} == "debian" ] || [ ${OS} == "ubuntu" ]; then
    apt-get update
    if { [ ${OS} == "debian" ] && [ ${VERSION} -ge 13 ]; } || { [ ${OS} == "ubuntu" ] && [ ${VERSION} -ge 25 ]; }; then
        apt-get install systemd-dev -y
    fi
    apt-get install build-essential libsystemd-dev libssl-dev -y
else
    error "Unsupported operating system"
fi
if [ "$?" != "0" ]; then
    error "Failed to install dependencies"
fi

# 准备目录
rm -rf ${valkey_path}
mkdir -p ${valkey_path}
cd ${valkey_path}

# 下载源码
dl "${valkey_path}" "/valkey/valkey-${version}.zip"

unzip -o valkey-${version}.zip
rm -f valkey-${version}.zip
mv valkey-${version}/* ./ && rm -rf valkey-${version}
mkdir -p ${valkey_path}/bin

make BUILD_TLS=yes USE_SYSTEMD=yes -j${CORES}
if [ "$?" != "0" ]; then
    rm -rf ${valkey_path}
    error "Compilation failed"
fi
make PREFIX=${valkey_path} install
if [ ! -f "${valkey_path}/bin/valkey-server" ]; then
    rm -rf ${valkey_path}
    error "Installation failed"
fi

# 设置软链接
ln -sf ${valkey_path}/bin/* /usr/local/bin/

sed -i "s|dir \./|dir ${valkey_path}/|g" ${valkey_path}/valkey.conf
sed -i 's/# supervised.*/supervised systemd/g' ${valkey_path}/valkey.conf
sed -i 's/# maxmemory-policy.*/maxmemory-policy volatile-lfu/g' ${valkey_path}/valkey.conf
sed -i "s|pidfile.*|pidfile ${valkey_path}/valkey.pid|g" ${valkey_path}/valkey.conf

if [ ${ARCH} == "aarch64" ]; then
    echo "ignore-warnings ARM64-COW-BUG" >>${valkey_path}/valkey.conf
fi

chown -R valkey:valkey ${valkey_path}
chmod -R 700 ${valkey_path}
chmod 600 ${valkey_path}/valkey.conf

# 设置服务
cat >/etc/systemd/system/valkey.service <<EOF
[Unit]
Description=Valkey data structure server
After=network-online.target
Wants=network-online.target

[Service]
Type=notify
User=valkey
Group=valkey
ExecStart=${valkey_path}/bin/valkey-server ${valkey_path}/valkey.conf
TimeoutStartSec=30s
TimeoutStopSec=30s
Restart=always
RestartSec=5
LimitNOFILE=65535

[Install]
WantedBy=multi-user.target
EOF

chmod 644 /etc/systemd/system/valkey.service

systemctl daemon-reload
systemctl enable --now valkey

acepanel app write valkey ${channel} ${version}
acepanel database add-server --type=redis --name=local_valkey --host=127.0.0.1 --port=6379

echo -e $HR
echo "Installation successful"
echo -e $HR
