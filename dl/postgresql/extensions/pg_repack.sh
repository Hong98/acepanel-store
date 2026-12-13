#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

action=${1}
postgresql_path="${setup_path}/server/postgresql"
pg_repack_version="1.5.3"
j=$(calculate_j)

if [ ! -f "${postgresql_path}/bin/pg_config" ]; then
    error "PostgreSQL is not installed"
fi

Install() {
    cd ${postgresql_path}
    rm -rf pg_repack-${pg_repack_version}
    dl "${postgresql_path}" "/postgresql/extensions/pg_repack-${pg_repack_version}.tar.gz"

    tar -zxvf pg_repack-${pg_repack_version}.tar.gz
    rm -f pg_repack-${pg_repack_version}.tar.gz
    cd pg_repack-${pg_repack_version}
    make -j${j} PG_CONFIG=${postgresql_path}/bin/pg_config
    if [ "$?" != "0" ]; then
        cd ${postgresql_path}
        rm -rf pg_repack-${pg_repack_version}
        error "pg_repack compilation failed"
    fi
    make install PG_CONFIG=${postgresql_path}/bin/pg_config
    if [ "$?" != "0" ]; then
        cd ${postgresql_path}
        rm -rf pg_repack-${pg_repack_version}
        error "pg_repack installation failed"
    fi
    cd ${postgresql_path}
    rm -rf pg_repack-${pg_repack_version}

    chown -R postgres:postgres ${postgresql_path}
    chmod -R 700 ${postgresql_path}
    ln -sf ${postgresql_path}/bin/pg_repack /usr/local/bin/pg_repack

    echo -e $HR
    echo "pg_repack installation successful"
}

Uninstall() {
    if [ ! -f "${postgresql_path}/share/extension/pg_repack.control" ]; then
        error "pg_repack not installed"
    fi

    rm -f /usr/local/bin/pg_repack
    rm -f ${postgresql_path}/bin/pg_repack
    rm -f ${postgresql_path}/lib/pg_repack.so
    rm -f ${postgresql_path}/share/extension/pg_repack.control
    rm -f ${postgresql_path}/share/extension/pg_repack--*.sql

    echo -e $HR
    echo "pg_repack uninstall successful"
}

if [ "$action" == 'install' ]; then
    Install
fi
if [ "$action" == 'uninstall' ]; then
    Uninstall
fi
