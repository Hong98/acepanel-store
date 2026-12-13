#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

channel=${1}
version=${2}
rocketmq_path="${setup_path}/server/rocketmq"

# 检测面板 Java 8 环境（RocketMQ 仅支持 JDK 1.8）
java_home="${setup_path}/server/java/8"
if [ ! -f "${java_home}/bin/java" ]; then
    error "Java 8 is not installed. RocketMQ requires JDK 1.8, please install it first via the panel."
fi
source ${java_home}/env.sh

if ! id -u "rocketmq" >/dev/null 2>&1; then
    groupadd rocketmq
    useradd -s /sbin/nologin -g rocketmq rocketmq
fi

rocketmq_file="rocketmq-all-${version}-bin-release.zip"

# 准备目录
mkdir -p ${rocketmq_path}
cd ${rocketmq_path}

# 下载
dl "${rocketmq_path}" "/rocketmq/${rocketmq_file}"

# 解压
unzip -q ${rocketmq_file}
rm -f ${rocketmq_file}

# 展平目录
rocketmq_extracted="rocketmq-all-${version}-bin-release"
if [ ! -d "${rocketmq_extracted}" ]; then
    rm -rf ${rocketmq_path}
    error "RocketMQ extraction failed"
fi
mv ${rocketmq_extracted}/* ${rocketmq_path}/
rm -rf ${rocketmq_extracted}

if [ ! -f "${rocketmq_path}/bin/mqnamesrv" ]; then
    rm -rf ${rocketmq_path}
    error "RocketMQ binary not found after extraction"
fi

# 创建存储目录
mkdir -p ${rocketmq_path}/{store,logs}

# 配置 broker.conf
cat >${rocketmq_path}/conf/broker.conf <<EOF
brokerClusterName=DefaultCluster
brokerName=broker-a
brokerId=0
namesrvAddr=127.0.0.1:9876
listenPort=10911
deleteWhen=04
fileReservedTime=48
brokerRole=ASYNC_MASTER
flushDiskType=ASYNC_FLUSH
storePathRootDir=${rocketmq_path}/store
storePathCommitLog=${rocketmq_path}/store/commitlog
EOF

# 创建 heap.env
cat >${rocketmq_path}/conf/heap.env <<EOF
ROCKETMQ_NAMESRV_HEAP=-Xms512m -Xmx512m -Dtls.server.mode=disabled
ROCKETMQ_BROKER_HEAP=-Xms1g -Xmx1g -Dtls.server.mode=disabled
EOF

# 权限
chown -R rocketmq:rocketmq ${rocketmq_path}
chmod -R 700 ${rocketmq_path}

# NameServer systemd 服务
cat >/etc/systemd/system/rocketmq-namesrv.service <<EOF
[Unit]
Description=Apache RocketMQ NameServer
After=network.target

[Service]
Type=simple
User=rocketmq
Group=rocketmq
Environment="JAVA_HOME=${java_home}"
EnvironmentFile=${rocketmq_path}/conf/heap.env
ExecStart=/bin/bash -c 'export JAVA_OPT_EXT="\${ROCKETMQ_NAMESRV_HEAP}" && exec ${rocketmq_path}/bin/mqnamesrv'
ExecStop=${rocketmq_path}/bin/mqshutdown namesrv
RemainAfterExit=yes

Restart=always
RestartSec=5s
LimitNOFILE=655350

[Install]
WantedBy=multi-user.target
EOF

# Broker systemd 服务
cat >/etc/systemd/system/rocketmq-broker.service <<EOF
[Unit]
Description=Apache RocketMQ Broker
After=network.target rocketmq-namesrv.service
Requires=rocketmq-namesrv.service

[Service]
Type=simple
User=rocketmq
Group=rocketmq
Environment="JAVA_HOME=${java_home}"
EnvironmentFile=${rocketmq_path}/conf/heap.env
ExecStart=/bin/bash -c 'export JAVA_OPT_EXT="\${ROCKETMQ_BROKER_HEAP}" && exec ${rocketmq_path}/bin/mqbroker -c ${rocketmq_path}/conf/broker.conf -n 127.0.0.1:9876 --enable-proxy'
ExecStop=${rocketmq_path}/bin/mqshutdown broker
RemainAfterExit=yes

Restart=always
RestartSec=5s
LimitNOFILE=655350
LimitMEMLOCK=infinity

[Install]
WantedBy=multi-user.target
EOF

chmod 644 /etc/systemd/system/rocketmq-namesrv.service
chmod 644 /etc/systemd/system/rocketmq-broker.service

systemctl daemon-reload
systemctl enable --now rocketmq-namesrv
systemctl enable --now rocketmq-broker

acepanel app write rocketmq ${channel} ${version}

echo -e $HR
echo "RocketMQ ${version} installation successful"
echo "NameServer: 127.0.0.1:9876"
echo "Broker: 127.0.0.1:10911"
echo -e $HR
