#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

action=${1}
postgresql_path="${setup_path}/server/postgresql"
http_version="1.7.2"
j=$(calculate_j)

if [ ! -f "${postgresql_path}/bin/pg_config" ]; then
    error "PostgreSQL is not installed"
fi

Install() {
    # 依赖 libcurl，安装 PostgreSQL 时已随本体装好，此处兜底补装
    if [ ${OS} == "rhel" ]; then
        dnf install libcurl-devel -y
    elif [ ${OS} == "debian" ] || [ ${OS} == "ubuntu" ]; then
        apt-get install libcurl4-openssl-dev -y
    else
        error "Unsupported operating system"
    fi

    cd ${postgresql_path}
    rm -rf http-${http_version}
    dl "${postgresql_path}" "/postgresql/extensions/http-${http_version}.tar.gz"

    tar -zxvf http-${http_version}.tar.gz
    rm -f http-${http_version}.tar.gz
    cd http-${http_version}
    make -j${j} PG_CONFIG=${postgresql_path}/bin/pg_config
    if [ "$?" != "0" ]; then
        cd ${postgresql_path}
        rm -rf http-${http_version}
        error "http compilation failed"
    fi
    make install PG_CONFIG=${postgresql_path}/bin/pg_config
    if [ "$?" != "0" ]; then
        cd ${postgresql_path}
        rm -rf http-${http_version}
        error "http installation failed"
    fi
    cd ${postgresql_path}
    rm -rf http-${http_version}

    chown -R postgres:postgres ${postgresql_path}
    chmod -R 700 ${postgresql_path}

    echo -e $HR
    echo "http installation successful"
}

Uninstall() {
    if [ ! -f "${postgresql_path}/share/extension/http.control" ]; then
        error "http not installed"
    fi

    rm -f ${postgresql_path}/lib/http.so
    rm -f ${postgresql_path}/share/extension/http.control
    rm -f ${postgresql_path}/share/extension/http--*.sql

    echo -e $HR
    echo "http uninstall successful"
}

if [ "$action" == 'install' ]; then
    Install
fi
if [ "$action" == 'uninstall' ]; then
    Uninstall
fi
