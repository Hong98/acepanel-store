#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

channel=${1}
version=${2}
mongo_path="${setup_path}/server/mongodb"

if ! id -u "mongod" >/dev/null 2>&1; then
    groupadd mongod
    useradd -s /sbin/nologin -g mongod mongod
fi

# 架构判断
if [ ${ARCH} == "x86_64" ]; then
    arch_name="x86_64"
    mongosh_arch="x64"
elif [ ${ARCH} == "aarch64" ]; then
    arch_name="aarch64"
    mongosh_arch="arm64"
else
    error "Unsupported architecture"
fi

# 发行版判断（MongoDB 下载链接需要 distro 标识）
if [ ${OS} == "ubuntu" ]; then
    if [ ${VERSION} -ge 24 ]; then
        distro="ubuntu2404"
    else
        distro="ubuntu2204"
    fi
elif [ ${OS} == "debian" ]; then
    if [ ${VERSION} -ge 12 ]; then
        distro="debian12"
    else
        distro="debian12"
    fi
elif [ ${OS} == "rhel" ]; then
    if [ ${VERSION} -ge 9 ]; then
        distro="rhel93"
    else
        distro="rhel93"
    fi
else
    error "Unsupported operating system for MongoDB"
fi

# 准备目录
mkdir -p ${mongo_path}
cd ${mongo_path}

# 下载 MongoDB Server
mongo_file="mongodb-linux-${arch_name}-${distro}-${version}.tgz"
dl "${mongo_path}" "https://fastdl.mongodb.org/linux/${mongo_file}"
dl "${mongo_path}" "https://fastdl.mongodb.org/linux/${mongo_file}.sha256"
sha256sum -c ${mongo_file}.sha256
if [ "$?" != "0" ]; then
    rm -rf ${mongo_path}
    error "MongoDB checksum verification failed"
fi

# 解压
tar -xzf ${mongo_file}
rm -f ${mongo_file} ${mongo_file}.sha256
mongo_extracted="mongodb-linux-${arch_name}-${distro}-${version}"
if [ ! -d "${mongo_extracted}" ]; then
    rm -rf ${mongo_path}
    error "MongoDB extraction failed"
fi
mv ${mongo_extracted}/* ${mongo_path}/
rm -rf ${mongo_extracted}

if [ ! -f "${mongo_path}/bin/mongod" ]; then
    rm -rf ${mongo_path}
    error "MongoDB binary not found after extraction"
fi

# 下载 mongosh
mongosh_version="2.14.2"
mongosh_file="mongosh-${mongosh_version}-${mongosh_arch}.7z"
dl "${mongo_path}" "/mongodb/${mongosh_file}"
7z x ${mongosh_file}
rm -f ${mongosh_file}
if [ -d "mongosh" ]; then
    cp -f mongosh/bin/mongosh ${mongo_path}/bin/
    rm -rf mongosh
fi

# 设置软链接
ln -sf ${mongo_path}/bin/mongod /usr/local/bin/
ln -sf ${mongo_path}/bin/mongosh /usr/local/bin/

# 创建数据和日志目录
mkdir -p ${mongo_path}/{data,logs}

# 生成配置文件
cat >${mongo_path}/mongod.conf <<EOF
storage:
  dbPath: ${mongo_path}/data

systemLog:
  destination: file
  path: ${mongo_path}/logs/mongod.log
  logAppend: true

net:
  port: 27017
  bindIp: 127.0.0.1

processManagement:
  pidFilePath: ${mongo_path}/mongod.pid

security:
  authorization: enabled
EOF

# 权限
chown -R mongod:mongod ${mongo_path}
chmod -R 700 ${mongo_path}

# systemd 服务
cat >/etc/systemd/system/mongod.service <<EOF
[Unit]
Description=MongoDB Database Server
After=network-online.target
Wants=network-online.target

[Service]
Type=forking
User=mongod
Group=mongod
ExecStart=${mongo_path}/bin/mongod --config ${mongo_path}/mongod.conf --fork
WorkingDirectory=${mongo_path}
PIDFile=${mongo_path}/mongod.pid

Restart=on-failure
RestartSec=5
LimitNOFILE=65535
LimitNPROC=65535

[Install]
WantedBy=multi-user.target
EOF

chmod 644 /etc/systemd/system/mongod.service

# 生成随机密码
admin_password=$(openssl rand -base64 16 | tr -dc 'a-zA-Z0-9' | head -c 16)

# 临时无认证启动，创建 admin 用户
sed -i 's/authorization: enabled/authorization: disabled/g' ${mongo_path}/mongod.conf
systemctl daemon-reload
systemctl start mongod
sleep 3

mongosh --quiet --eval "
db.getSiblingDB('admin').createUser({
  user: 'admin',
  pwd: '${admin_password}',
  roles: ['root']
})
" 2>/dev/null

systemctl stop mongod
sleep 2

# 恢复认证
sed -i 's/authorization: disabled/authorization: enabled/g' ${mongo_path}/mongod.conf

# 正式启动
systemctl enable --now mongod

acepanel app write mongodb ${channel} ${version}
acepanel database add-server --type=mongodb --name=local_mongodb --host=127.0.0.1 --port=27017 --username=admin --password=${admin_password}
acepanel setting write mongodb_admin_password ${admin_password}

echo -e $HR
echo "MongoDB ${version} installation successful"
echo "Admin password: ${admin_password}"
echo -e $HR
