#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

channel=${1}
version=${2}
os_path="${setup_path}/server/opensearch"

if ! id -u "opensearch" >/dev/null 2>&1; then
    groupadd opensearch
    useradd -s /sbin/nologin -g opensearch opensearch
fi

# 架构判断
if [ ${ARCH} == "x86_64" ]; then
    arch_name="x64"
elif [ ${ARCH} == "aarch64" ]; then
    arch_name="arm64"
else
    error "Unsupported architecture"
fi

os_file="opensearch-${version}-linux-${arch_name}.tar.gz"

# 准备目录
mkdir -p ${os_path}
cd ${os_path}

# 下载
dl "${os_path}" "https://artifacts.opensearch.org/releases/bundle/opensearch/${version}/${os_file}"

# 解压
tar -xzf ${os_file}
rm -f ${os_file}

# 展平目录
os_extracted="opensearch-${version}"
if [ ! -d "${os_extracted}" ]; then
    rm -rf ${os_path}
    error "OpenSearch extraction failed"
fi
mv ${os_extracted}/* ${os_path}/
rm -rf ${os_extracted}

if [ ! -f "${os_path}/bin/opensearch" ]; then
    rm -rf ${os_path}
    error "OpenSearch binary not found after extraction"
fi

# 创建数据和日志目录
mkdir -p ${os_path}/{data,logs}

# 配置
sed -i "s|#path.data:.*|path.data: ${os_path}/data|g" ${os_path}/config/opensearch.yml
sed -i "s|#path.logs:.*|path.logs: ${os_path}/logs|g" ${os_path}/config/opensearch.yml
sed -i "s|#network.host:.*|network.host: 127.0.0.1|g" ${os_path}/config/opensearch.yml
sed -i "s|#discovery.type:.*|discovery.type: single-node|g" ${os_path}/config/opensearch.yml
# 如果没有 discovery.type 配置行，追加
if ! grep -q "^discovery.type:" ${os_path}/config/opensearch.yml; then
    echo "discovery.type: single-node" >> ${os_path}/config/opensearch.yml
fi
# 禁用安全插件（单机开发模式）
echo "plugins.security.disabled: true" >> ${os_path}/config/opensearch.yml

# 权限
chown -R opensearch:opensearch ${os_path}
chmod -R 700 ${os_path}

# systemd 服务
cat >/etc/systemd/system/opensearch.service <<EOF
[Unit]
Description=OpenSearch
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=opensearch
Group=opensearch
ExecStart=${os_path}/bin/opensearch
WorkingDirectory=${os_path}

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

chmod 644 /etc/systemd/system/opensearch.service

systemctl daemon-reload
systemctl enable --now opensearch

acepanel app write opensearch ${channel} ${version}
acepanel database add-server --type=elasticsearch --name=local_opensearch --host=127.0.0.1 --port=9200

echo -e $HR
echo "OpenSearch ${version} installation successful"
echo "http://127.0.0.1:9200"
echo -e $HR
