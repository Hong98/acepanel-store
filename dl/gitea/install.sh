#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

channel=${1}
version=${2}
gitea_path="${setup_path}/server/gitea"

if [ ! -d "${gitea_path}" ]; then
    mkdir -p ${gitea_path}
fi

# 架构判断
if [ ${ARCH} == "x86_64" ]; then
    gitea_file="gitea-${version}-linux-amd64.tar.xz"
elif [ ${ARCH} == "aarch64" ]; then
    gitea_file="gitea-${version}-linux-arm64.tar.xz"
else
    error "Unsupported architecture"
fi

# 安装依赖
if [ ${OS} == "rhel" ]; then
    dnf makecache -y
    dnf install git git-lfs -y
elif [ ${OS} == "debian" ] || [ ${OS} == "ubuntu" ]; then
    apt-get update
    apt-get install git git-lfs -y
else
    error "Unsupported system"
fi

git lfs install
git lfs version

# 下载
cd ${gitea_path}
dl "${gitea_path}" "/gitea/${gitea_file}"

# 解压
cd ${gitea_path}
tar -Jxvf ${gitea_file}
rm -f ${gitea_file}
mv gitea-${version}-linux-* gitea
if [ ! -f "${gitea_path}/gitea" ]; then
    rm -rf ${gitea_path}
    error "Extraction failed"
fi

# 初始化目录
mkdir -p ${gitea_path}/{custom,data,log}
chown -R www:www ${gitea_path}
chmod -R 700 ${gitea_path}
ln -sf ${gitea_path}/gitea /usr/local/bin/gitea

# 配置systemd
cat >/etc/systemd/system/gitea.service <<EOF
[Unit]
Description=Gitea (Git with a cup of tea)
After=network.target
###
# 可以自行添加数据库服务依赖
# Can add database service dependencies yourself
###
#
#Wants=mysqld.service
#After=mysqld.service
#
#Wants=postgresql.service
#After=postgresql.service
#
#Wants=redis.service
#After=redis.service
#

[Service]
LimitNOFILE=524288:524288
RestartSec=2s
Type=simple
User=www
Group=www
WorkingDirectory=${setup_path}/server/gitea/
ExecStart=/usr/local/bin/gitea web --config ${setup_path}/server/gitea/app.ini
Restart=always
Environment=USER=www HOME=/home/www GITEA_WORK_DIR=${setup_path}/server/gitea
CapabilityBoundingSet=CAP_NET_BIND_SERVICE
AmbientCapabilities=CAP_NET_BIND_SERVICE
PrivateUsers=false

[Install]
WantedBy=multi-user.target
EOF

chmod 644 /etc/systemd/system/gitea.service

systemctl daemon-reload
systemctl enable --now gitea

# 防火墙
firewall_allow 3000/tcp

acepanel app write gitea ${channel} ${version}

echo -e $HR
echo "gitea installation successful, please visit IP:3000 to complete the initialization wizard"
echo "安装后建议修改 systemd 配置 /etc/systemd/system/gitea.service 中的数据库依赖"
echo -e $HR
