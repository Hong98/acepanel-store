#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

channel=${1}
version=${2}
es_path="${setup_path}/server/elasticsearch"

if ! id -u "elasticsearch" >/dev/null 2>&1; then
    groupadd elasticsearch
    useradd -s /sbin/nologin -g elasticsearch elasticsearch
fi

# 架构判断
if [ ${ARCH} == "x86_64" ]; then
    arch_name="x86_64"
elif [ ${ARCH} == "aarch64" ]; then
    arch_name="aarch64"
else
    error "Unsupported architecture"
fi

es_file="elasticsearch-${version}-linux-${arch_name}.tar.gz"

# 准备目录
mkdir -p ${es_path}
cd ${es_path}

# 下载
dl "${es_path}" "https://artifacts.elastic.co/downloads/elasticsearch/${es_file}"

# 解压
tar -xzf ${es_file}
rm -f ${es_file}

# 展平目录
es_extracted="elasticsearch-${version}"
if [ ! -d "${es_extracted}" ]; then
    rm -rf ${es_path}
    error "ElasticSearch extraction failed"
fi
mv ${es_extracted}/* ${es_path}/
rm -rf ${es_extracted}

if [ ! -f "${es_path}/bin/elasticsearch" ]; then
    rm -rf ${es_path}
    error "ElasticSearch binary not found after extraction"
fi

# 创建数据和日志目录
mkdir -p ${es_path}/{data,logs}

# 配置
sed -i "s|#path.data:.*|path.data: ${es_path}/data|g" ${es_path}/config/elasticsearch.yml
sed -i "s|#path.logs:.*|path.logs: ${es_path}/logs|g" ${es_path}/config/elasticsearch.yml
sed -i "s|#network.host:.*|network.host: 127.0.0.1|g" ${es_path}/config/elasticsearch.yml
sed -i "s|#discovery.type:.*|discovery.type: single-node|g" ${es_path}/config/elasticsearch.yml
# 如果没有 discovery.type 配置行，追加
if ! grep -q "^discovery.type:" ${es_path}/config/elasticsearch.yml; then
    echo "discovery.type: single-node" >> ${es_path}/config/elasticsearch.yml
fi
# 禁用安全功能（单机开发模式）
echo "xpack.security.enabled: false" >> ${es_path}/config/elasticsearch.yml

# 权限
chown -R elasticsearch:elasticsearch ${es_path}
chmod -R 700 ${es_path}

# systemd 服务
cat >/etc/systemd/system/elasticsearch.service <<EOF
[Unit]
Description=ElasticSearch
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=elasticsearch
Group=elasticsearch
ExecStart=${es_path}/bin/elasticsearch
WorkingDirectory=${es_path}

Restart=on-failure
RestartSec=5
LimitNOFILE=65535
LimitNPROC=4096
LimitMEMLOCK=infinity

NoNewPrivileges=true
ProtectHome=true

[Install]
WantedBy=multi-user.target
EOF

chmod 644 /etc/systemd/system/elasticsearch.service

systemctl daemon-reload
systemctl enable --now elasticsearch

acepanel app write elasticsearch ${channel} ${version}
acepanel database add-server --type=elasticsearch --name=local_elasticsearch --host=127.0.0.1 --port=9200

echo -e $HR
echo "ElasticSearch ${version} installation successful"
echo "http://127.0.0.1:9200"
echo -e $HR
