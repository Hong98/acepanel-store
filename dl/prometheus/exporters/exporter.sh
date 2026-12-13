#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

action=${1}
exporter_name=${2}
prom_path="${setup_path}/server/prometheus"
exporter_path="${prom_path}/exporters/${exporter_name}"

# 架构映射
if [ ${ARCH} == "x86_64" ]; then
    arch="amd64"
elif [ ${ARCH} == "aarch64" ]; then
    arch="arm64"
else
    error "Unsupported architecture"
fi

# Exporter 配置映射
# 设置: exporter_file, extract_dir, exporter_binary, exporter_port, exporter_args
case "${exporter_name}" in
node_exporter)
    exporter_version="1.13.0"
    exporter_file="node_exporter-${exporter_version}.linux-${arch}.tar.gz"
    extract_dir="node_exporter-${exporter_version}.linux-${arch}"
    exporter_binary="node_exporter"
    exporter_port="9100"
    exporter_args="--web.listen-address=0.0.0.0:${exporter_port}"
    has_env_file=false
    ;;
nginx_exporter)
    exporter_version="1.5.3"
    exporter_file="nginx-prometheus-exporter_${exporter_version}_linux_${arch}.tar.gz"
    extract_dir=""
    exporter_binary="nginx-prometheus-exporter"
    exporter_port="9113"
    exporter_args="--web.listen-address=0.0.0.0:${exporter_port} --nginx.scrape-uri=http://127.0.0.1/nginx_status"
    has_env_file=false
    ;;
mysqld_exporter)
    exporter_version="0.21.0"
    exporter_file="mysqld_exporter-${exporter_version}.linux-${arch}.tar.gz"
    extract_dir="mysqld_exporter-${exporter_version}.linux-${arch}"
    exporter_binary="mysqld_exporter"
    exporter_port="9104"
    exporter_args="--web.listen-address=0.0.0.0:${exporter_port} --config.my-cnf=${exporter_path}/.my.cnf"
    has_env_file=false
    ;;
postgres_exporter)
    exporter_version="0.21.1"
    exporter_file="postgres_exporter-${exporter_version}.linux-${arch}.tar.gz"
    extract_dir="postgres_exporter-${exporter_version}.linux-${arch}"
    exporter_binary="postgres_exporter"
    exporter_port="9187"
    exporter_args="--web.listen-address=0.0.0.0:${exporter_port}"
    has_env_file=true
    ;;
mongodb_exporter)
    exporter_version="0.54.0"
    exporter_file="mongodb_exporter-${exporter_version}.linux-${arch}.tar.gz"
    extract_dir="mongodb_exporter-${exporter_version}.linux-${arch}"
    exporter_binary="mongodb_exporter"
    exporter_port="9216"
    exporter_args="--web.listen-address=0.0.0.0:${exporter_port} --collect-all"
    has_env_file=true
    ;;
elasticsearch_exporter)
    exporter_version="1.11.0"
    exporter_file="elasticsearch_exporter-${exporter_version}.linux-${arch}.tar.gz"
    extract_dir="elasticsearch_exporter-${exporter_version}.linux-${arch}"
    exporter_binary="elasticsearch_exporter"
    exporter_port="9114"
    exporter_args="--web.listen-address=0.0.0.0:${exporter_port} --es.uri=http://localhost:9200"
    has_env_file=true
    ;;
redis_exporter)
    exporter_version="v1.97.0"
    exporter_file="redis_exporter-${exporter_version}.linux-${arch}.tar.gz"
    extract_dir="redis_exporter-${exporter_version}.linux-${arch}"
    exporter_binary="redis_exporter"
    exporter_port="9121"
    exporter_args="--web.listen-address=0.0.0.0:${exporter_port}"
    has_env_file=true
    ;;
memcached_exporter)
    exporter_version="0.18.0"
    exporter_file="memcached_exporter-${exporter_version}.linux-${arch}.tar.gz"
    extract_dir="memcached_exporter-${exporter_version}.linux-${arch}"
    exporter_binary="memcached_exporter"
    exporter_port="9150"
    exporter_args="--web.listen-address=0.0.0.0:${exporter_port} --memcached.address=localhost:11211"
    has_env_file=false
    ;;
kafka_exporter)
    exporter_version="1.11.0"
    exporter_file="kafka_exporter-${exporter_version}.linux-${arch}.tar.gz"
    extract_dir="kafka_exporter-${exporter_version}.linux-${arch}"
    exporter_binary="kafka_exporter"
    exporter_port="9308"
    exporter_args="--web.listen-address=0.0.0.0:${exporter_port} --kafka.server=localhost:9092"
    has_env_file=true
    ;;
*)
    error "Unknown exporter: ${exporter_name}. Supported: node_exporter, nginx_exporter, mysqld_exporter, postgres_exporter, mongodb_exporter, elasticsearch_exporter, redis_exporter, memcached_exporter, kafka_exporter"
    ;;
esac

service_name="prometheus-${exporter_name}"

Install() {
    if [ -d "${exporter_path}" ]; then
        error "${exporter_name} is already installed"
    fi

    mkdir -p ${exporter_path}
    cd ${exporter_path}

    # 下载
    dl "${exporter_path}" "/prometheus/exporters/${exporter_file}"

    # 解压
    tar xzf ${exporter_file}
    rm -f ${exporter_file}

    # 处理不同的解压结构
    if [ -n "${extract_dir}" ] && [ -d "${extract_dir}" ]; then
        mv ${extract_dir}/${exporter_binary} ${exporter_path}/
        rm -rf ${extract_dir}
    fi

    if [ ! -f "${exporter_path}/${exporter_binary}" ]; then
        rm -rf ${exporter_path}
        error "${exporter_name} extraction failed"
    fi

    # 生成配置文件
    case "${exporter_name}" in
    mysqld_exporter)
        mysql_password=$(acepanel setting get mysql_root_password)
        if [ -z "${mysql_password}" ]; then
            mysql_password="your_password_here"
        fi
        cat >${exporter_path}/.my.cnf <<CNFEOF
[client]
user=root
password=${mysql_password}
host=localhost
port=3306
CNFEOF
        chmod 600 ${exporter_path}/.my.cnf
        ;;
    postgres_exporter)
        pg_password=$(acepanel setting get postgres_password)
        if [ -z "${pg_password}" ]; then
            pg_password="your_password_here"
        fi
        cat >${exporter_path}/env <<ENVEOF
DATA_SOURCE_NAME=postgresql://postgres:${pg_password}@localhost:5432/postgres?sslmode=disable
ENVEOF
        chmod 600 ${exporter_path}/env
        ;;
    mongodb_exporter)
        mongo_password=$(acepanel setting get mongodb_admin_password)
        if [ -z "${mongo_password}" ]; then
            mongo_password="your_password_here"
        fi
        cat >${exporter_path}/env <<ENVEOF
MONGODB_URI=mongodb://admin:${mongo_password}@localhost:27017/admin?authSource=admin
ENVEOF
        chmod 600 ${exporter_path}/env
        ;;
    elasticsearch_exporter)
        cat >${exporter_path}/env <<'ENVEOF'
ES_URI=http://localhost:9200
ENVEOF
        chmod 600 ${exporter_path}/env
        ;;
    redis_exporter)
        cat >${exporter_path}/env <<'ENVEOF'
REDIS_ADDR=redis://localhost:6379
REDIS_PASSWORD=
ENVEOF
        chmod 600 ${exporter_path}/env
        ;;
    kafka_exporter)
        cat >${exporter_path}/env <<'ENVEOF'
KAFKA_SERVER=localhost:9092
ENVEOF
        chmod 600 ${exporter_path}/env
        ;;
    esac

    chown -R www:www ${exporter_path}
    chmod -R 700 ${exporter_path}

    # systemd 服务
    env_file_line=""
    if [ "${has_env_file}" == "true" ]; then
        env_file_line="EnvironmentFile=${exporter_path}/env"
    fi

    cat >/etc/systemd/system/${service_name}.service <<EOF
[Unit]
Description=Prometheus ${exporter_name}
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=www
Group=www
${env_file_line}
ExecStart=${exporter_path}/${exporter_binary} ${exporter_args}

SyslogIdentifier=${exporter_name}
Restart=always
RestartSec=1
StartLimitInterval=0

NoNewPrivileges=true
ProtectHome=true
ProtectSystem=strict
ProtectControlGroups=true
ProtectKernelModules=true
ProtectKernelTunables=true

[Install]
WantedBy=multi-user.target
EOF

    chmod 644 /etc/systemd/system/${service_name}.service

    systemctl daemon-reload
    systemctl enable --now ${service_name}

    # 注册到 Prometheus scrape config
    mkdir -p "${prom_path}/scrape_configs"
    cat >"${prom_path}/scrape_configs/${exporter_name}.yml" <<SCRAPEEOF
scrape_configs:
  - job_name: "${exporter_name}"
    static_configs:
      - targets: ["127.0.0.1:${exporter_port}"]
SCRAPEEOF
    chown www:www "${prom_path}/scrape_configs/${exporter_name}.yml"
    curl -s -X POST http://127.0.0.1:9090/-/reload 2>/dev/null || systemctl restart prometheus 2>/dev/null || true

    echo -e $HR
    echo "${exporter_name} installation successful, listening on port ${exporter_port}"
    case "${exporter_name}" in
    mysqld_exporter)
        echo "Config: ${exporter_path}/.my.cnf (edit MySQL credentials)"
        ;;
    postgres_exporter)
        echo "Config: ${exporter_path}/env (edit DATA_SOURCE_NAME)"
        ;;
    mongodb_exporter)
        echo "Config: ${exporter_path}/env (edit MONGODB_URI)"
        ;;
    elasticsearch_exporter)
        echo "Config: ${exporter_path}/env (edit ES_URI)"
        ;;
    redis_exporter)
        echo "Config: ${exporter_path}/env (edit REDIS_ADDR and REDIS_PASSWORD)"
        ;;
    kafka_exporter)
        echo "Config: ${exporter_path}/env (edit KAFKA_SERVER)"
        ;;
    esac
    echo -e $HR
}

Uninstall() {
    if [ ! -d "${exporter_path}" ]; then
        error "${exporter_name} is not installed"
    fi

    systemctl stop ${service_name}
    systemctl disable ${service_name}
    rm -f /etc/systemd/system/${service_name}.service
    systemctl daemon-reload

    rm -rf ${exporter_path}

    # 移除 scrape config
    rm -f "${prom_path}/scrape_configs/${exporter_name}.yml"
    curl -s -X POST http://127.0.0.1:9090/-/reload 2>/dev/null || systemctl restart prometheus 2>/dev/null || true

    echo -e $HR
    echo "${exporter_name} uninstall successful"
    echo -e $HR
}

if [ "$action" == 'install' ]; then
    Install
fi
if [ "$action" == 'uninstall' ]; then
    Uninstall
fi
