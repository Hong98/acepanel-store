#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

channel=${1}
version=${2}
kafka_path="${setup_path}/server/kafka"

# 检测面板 Java 环境（优先使用高版本，最低要求 JDK 17）
java_home=""
for dir in $(ls -rd ${setup_path}/server/java/*/); do
    if [ -f "${dir}bin/java" ]; then
        slug=$(basename "${dir}")
        if [ "${slug}" -ge 17 ] 2>/dev/null; then
            java_home="${dir%/}"
            break
        fi
    fi
done
if [ -z "${java_home}" ]; then
    error "Java 17+ is not installed. Kafka requires JDK 17 or higher, please install it first via the panel."
fi
source ${java_home}/env.sh

if ! id -u "kafka" >/dev/null 2>&1; then
    groupadd kafka
    useradd -s /sbin/nologin -g kafka kafka
fi

kafka_file="kafka_2.13-${version}.tgz"

# 准备目录
mkdir -p ${kafka_path}
cd ${kafka_path}

# 下载
dl "${kafka_path}" "/kafka/${kafka_file}"

# 解压
tar -xzf ${kafka_file}
rm -f ${kafka_file}

# 展平目录
kafka_extracted="kafka_2.13-${version}"
if [ ! -d "${kafka_extracted}" ]; then
    rm -rf ${kafka_path}
    error "Kafka extraction failed"
fi
mv ${kafka_extracted}/* ${kafka_path}/
rm -rf ${kafka_extracted}

if [ ! -f "${kafka_path}/bin/kafka-server-start.sh" ]; then
    rm -rf ${kafka_path}
    error "Kafka binary not found after extraction"
fi

# 创建数据目录
mkdir -p ${kafka_path}/data

# 配置 KRaft 模式
sed -i "s|log.dirs=.*|log.dirs=${kafka_path}/data|g" ${kafka_path}/config/server.properties

# KRaft 初始化
KAFKA_CLUSTER_ID=$(JAVA_HOME=${java_home} ${kafka_path}/bin/kafka-storage.sh random-uuid)
JAVA_HOME=${java_home} ${kafka_path}/bin/kafka-storage.sh format --standalone -t ${KAFKA_CLUSTER_ID} -c ${kafka_path}/config/server.properties
if [ "$?" != "0" ]; then
    rm -rf ${kafka_path}
    error "Kafka KRaft storage format failed"
fi

# 创建 heap.env
cat >${kafka_path}/config/heap.env <<EOF
KAFKA_HEAP_OPTS=-Xms1g -Xmx1g
EOF

# 权限
chown -R kafka:kafka ${kafka_path}
chmod -R 700 ${kafka_path}

# systemd 服务（参考 nutanix/blueprints 官方模板）
cat >/etc/systemd/system/kafka.service <<EOF
[Unit]
Description=Apache Kafka server (broker)
Documentation=https://kafka.apache.org/documentation.html
Requires=network.target remote-fs.target
After=network.target remote-fs.target

[Service]
Type=simple
User=kafka
Group=kafka
Environment="JAVA_HOME=${java_home}"
EnvironmentFile=${kafka_path}/config/heap.env
ExecStart=${kafka_path}/bin/kafka-server-start.sh ${kafka_path}/config/server.properties
ExecStop=${kafka_path}/bin/kafka-server-stop.sh

Restart=on-failure
RestartSec=5
LimitNOFILE=65535
LimitNPROC=4096

[Install]
WantedBy=multi-user.target
EOF

chmod 644 /etc/systemd/system/kafka.service

systemctl daemon-reload
systemctl enable --now kafka

acepanel app write kafka ${channel} ${version}

echo -e $HR
echo "Kafka ${version} installation successful"
echo "PLAINTEXT://127.0.0.1:9092"
echo -e $HR
