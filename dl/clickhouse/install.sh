#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

channel=${1}
version=${2}
ch_path="${setup_path}/server/clickhouse"

if ! id -u "clickhouse" >/dev/null 2>&1; then
    groupadd clickhouse
    useradd -s /sbin/nologin -g clickhouse clickhouse
fi

# 架构判断
if [ ${ARCH} == "x86_64" ]; then
    arch_name="amd64"
elif [ ${ARCH} == "aarch64" ]; then
    arch_name="arm64"
else
    error "Unsupported architecture"
fi

ch_file="clickhouse-${version}-${arch_name}.7z"

# 准备目录
mkdir -p ${ch_path}
cd ${ch_path}

# 下载
dl "${ch_path}" "/clickhouse/${ch_file}"

# 解压
7z x ${ch_file}
rm -f ${ch_file}

# 展平目录：clickhouse-common-static-{version}/usr/bin/clickhouse -> bin/clickhouse
ch_extracted="clickhouse-common-static-${version}"
if [ ! -d "${ch_extracted}" ]; then
    rm -rf ${ch_path}
    error "ClickHouse extraction failed"
fi
mkdir -p ${ch_path}/bin
mv ${ch_extracted}/usr/bin/clickhouse ${ch_path}/bin/clickhouse
rm -rf ${ch_extracted}

if [ ! -f "${ch_path}/bin/clickhouse" ]; then
    rm -rf ${ch_path}
    error "ClickHouse binary not found after extraction"
fi

chmod +x ${ch_path}/bin/clickhouse

# 创建符号链接
ln -sf ${ch_path}/bin/clickhouse ${ch_path}/bin/clickhouse-server
ln -sf ${ch_path}/bin/clickhouse ${ch_path}/bin/clickhouse-client
ln -sf ${ch_path}/bin/clickhouse /usr/local/bin/clickhouse
ln -sf ${ch_path}/bin/clickhouse /usr/local/bin/clickhouse-server
ln -sf ${ch_path}/bin/clickhouse /usr/local/bin/clickhouse-client

# 创建目录
mkdir -p ${ch_path}/{data,tmp,log,config/users.d}

# 生成随机密码
default_password=$(openssl rand -base64 16 | tr -dc 'a-zA-Z0-9' | head -c 16)
password_hash=$(echo -n "${default_password}" | sha256sum | awk '{print $1}')

# 生成配置文件
cat >${ch_path}/config/config.yaml <<EOF
listen_host: "127.0.0.1"
http_port: 8123
tcp_port: 9000
path: ${ch_path}/data/
tmp_path: ${ch_path}/tmp/
format_schema_path: ${ch_path}/data/format_schemas/
user_files_path: ${ch_path}/data/user_files/
user_directories:
  users_xml:
    path: users.yaml
  local_directory:
    path: ${ch_path}/data/access/
logger:
  level: information
  log: ${ch_path}/log/clickhouse-server.log
  errorlog: ${ch_path}/log/clickhouse-server.err.log
  size: 100M
  count: 3
mark_cache_size: 5368709120
EOF

# users.yaml 基础文件（ClickHouse 从此文件名派生 users.d/ 目录）
echo '{}' > ${ch_path}/config/users.yaml

# profiles 和 quotas
cat >${ch_path}/config/users.d/profiles.yaml <<EOF
profiles:
  default:
    max_memory_usage: 10000000000
    load_balancing: random
quotas:
  default:
    interval:
      duration: 3600
      queries: 0
      errors: 0
      result_rows: 0
      read_rows: 0
      execution_time: 0
EOF

# default 用户
cat >${ch_path}/config/users.d/default.yaml <<EOF
users:
  default:
    password_sha256_hex: "${password_hash}"
    networks:
      ip:
        - "127.0.0.1"
        - "::1"
    profile: default
    quota: default
    access_management: 1
EOF

# 权限
chown -R clickhouse:clickhouse ${ch_path}
chmod -R 700 ${ch_path}

# systemd 服务
cat >/etc/systemd/system/clickhouse-server.service <<EOF
[Unit]
Description=ClickHouse Server
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=clickhouse
Group=clickhouse
ExecStart=${ch_path}/bin/clickhouse-server --config-file=${ch_path}/config/config.yaml
WorkingDirectory=${ch_path}

Restart=on-failure
RestartSec=5
LimitNOFILE=65535
LimitNPROC=65535
LimitCORE=infinity

[Install]
WantedBy=multi-user.target
EOF

chmod 644 /etc/systemd/system/clickhouse-server.service

systemctl daemon-reload
systemctl enable --now clickhouse-server

# 等待 ClickHouse 启动（HTTP 端口可用）
for i in {1..60}; do
    if curl -sf -o /dev/null --connect-timeout 1 "http://127.0.0.1:8123/ping"; then
        echo "ClickHouse service has started"
        break
    fi
    echo "Waiting for ClickHouse to start..."
    sleep 1
done

if ! curl -sf -o /dev/null --connect-timeout 1 "http://127.0.0.1:8123/ping"; then
    error "ClickHouse startup timeout"
fi

acepanel app write clickhouse ${channel} ${version}
acepanel database add-server --type=clickhouse --name=local_clickhouse --host=127.0.0.1 --port=8123 --username=default --password=${default_password}
acepanel setting write clickhouse_default_password ${default_password}

echo -e $HR
echo "ClickHouse ${version} installation successful"
echo "HTTP: http://127.0.0.1:8123"
echo "TCP:  127.0.0.1:9000"
echo "Default password: ${default_password}"
echo -e $HR
