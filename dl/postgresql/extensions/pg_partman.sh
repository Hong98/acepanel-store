#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

action=${1}
postgresql_path="${setup_path}/server/postgresql"
pg_partman_version="5.5.1"
j=$(calculate_j)

if [ ! -f "${postgresql_path}/bin/pg_config" ]; then
    error "PostgreSQL is not installed"
fi

Install() {
    cd ${postgresql_path}
    rm -rf pg_partman-${pg_partman_version}
    dl "${postgresql_path}" "/postgresql/extensions/pg_partman-${pg_partman_version}.tar.gz"

    tar -zxvf pg_partman-${pg_partman_version}.tar.gz
    rm -f pg_partman-${pg_partman_version}.tar.gz
    cd pg_partman-${pg_partman_version}
    make -j${j} PG_CONFIG=${postgresql_path}/bin/pg_config
    if [ "$?" != "0" ]; then
        cd ${postgresql_path}
        rm -rf pg_partman-${pg_partman_version}
        error "pg_partman compilation failed"
    fi
    make install PG_CONFIG=${postgresql_path}/bin/pg_config
    if [ "$?" != "0" ]; then
        cd ${postgresql_path}
        rm -rf pg_partman-${pg_partman_version}
        error "pg_partman installation failed"
    fi
    cd ${postgresql_path}
    rm -rf pg_partman-${pg_partman_version}

    chown -R postgres:postgres ${postgresql_path}
    chmod -R 700 ${postgresql_path}

    echo -e $HR
    echo "pg_partman installation successful"
}

Uninstall() {
    if [ ! -f "${postgresql_path}/share/extension/pg_partman.control" ]; then
        error "pg_partman not installed"
    fi

    rm -f ${postgresql_path}/lib/pg_partman_bgw.so
    rm -f ${postgresql_path}/share/extension/pg_partman.control
    rm -f ${postgresql_path}/share/extension/pg_partman--*.sql

    echo -e $HR
    echo "pg_partman uninstall successful"
}

if [ "$action" == 'install' ]; then
    Install
fi
if [ "$action" == 'uninstall' ]; then
    Uninstall
fi
