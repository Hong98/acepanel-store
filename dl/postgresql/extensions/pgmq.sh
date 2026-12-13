#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

action=${1}
postgresql_path="${setup_path}/server/postgresql"
pgmq_version="1.13.2"

if [ ! -f "${postgresql_path}/bin/pg_config" ]; then
    error "PostgreSQL is not installed"
fi

Install() {
    cd ${postgresql_path}
    rm -rf pgmq-${pgmq_version}
    dl "${postgresql_path}" "/postgresql/extensions/pgmq-${pgmq_version}.tar.gz"

    tar -zxvf pgmq-${pgmq_version}.tar.gz
    rm -f pgmq-${pgmq_version}.tar.gz
    # pgmq 是纯 SQL 扩展，无需编译，扩展位于仓库的 pgmq-extension 子目录
    cd pgmq-${pgmq_version}/pgmq-extension
    # 先单独 make 生成 sql/pgmq--<版本>.sql：Makefile 的 DATA 通配在生成前就展开了，
    # 直接 make install 时 GNU make 4.3 会漏装这个基础安装脚本，导致 CREATE EXTENSION 失败
    make PG_CONFIG=${postgresql_path}/bin/pg_config
    if [ "$?" != "0" ]; then
        cd ${postgresql_path}
        rm -rf pgmq-${pgmq_version}
        error "pgmq build failed"
    fi
    make install PG_CONFIG=${postgresql_path}/bin/pg_config
    if [ "$?" != "0" ]; then
        cd ${postgresql_path}
        rm -rf pgmq-${pgmq_version}
        error "pgmq installation failed"
    fi
    cd ${postgresql_path}
    rm -rf pgmq-${pgmq_version}

    chown -R postgres:postgres ${postgresql_path}
    chmod -R 700 ${postgresql_path}

    echo -e $HR
    echo "pgmq installation successful"
}

Uninstall() {
    if [ ! -f "${postgresql_path}/share/extension/pgmq.control" ]; then
        error "pgmq not installed"
    fi

    rm -f ${postgresql_path}/share/extension/pgmq.control
    rm -f ${postgresql_path}/share/extension/pgmq--*.sql

    echo -e $HR
    echo "pgmq uninstall successful"
}

if [ "$action" == 'install' ]; then
    Install
fi
if [ "$action" == 'uninstall' ]; then
    Uninstall
fi
