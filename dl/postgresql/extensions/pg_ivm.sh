#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

action=${1}
postgresql_path="${setup_path}/server/postgresql"
pg_ivm_version="1.17"
j=$(calculate_j)

if [ ! -f "${postgresql_path}/bin/pg_config" ]; then
    error "PostgreSQL is not installed"
fi

Install() {
    cd ${postgresql_path}
    rm -rf pg_ivm-${pg_ivm_version}
    dl "${postgresql_path}" "/postgresql/extensions/pg_ivm-${pg_ivm_version}.tar.gz"

    tar -zxvf pg_ivm-${pg_ivm_version}.tar.gz
    rm -f pg_ivm-${pg_ivm_version}.tar.gz
    cd pg_ivm-${pg_ivm_version}
    make -j${j} PG_CONFIG=${postgresql_path}/bin/pg_config
    if [ "$?" != "0" ]; then
        cd ${postgresql_path}
        rm -rf pg_ivm-${pg_ivm_version}
        error "pg_ivm compilation failed"
    fi
    make install PG_CONFIG=${postgresql_path}/bin/pg_config
    if [ "$?" != "0" ]; then
        cd ${postgresql_path}
        rm -rf pg_ivm-${pg_ivm_version}
        error "pg_ivm installation failed"
    fi
    cd ${postgresql_path}
    rm -rf pg_ivm-${pg_ivm_version}

    chown -R postgres:postgres ${postgresql_path}
    chmod -R 700 ${postgresql_path}

    echo -e $HR
    echo "pg_ivm installation successful"
}

Uninstall() {
    if [ ! -f "${postgresql_path}/share/extension/pg_ivm.control" ]; then
        error "pg_ivm not installed"
    fi

    rm -f ${postgresql_path}/lib/pg_ivm.so
    rm -f ${postgresql_path}/share/extension/pg_ivm.control
    rm -f ${postgresql_path}/share/extension/pg_ivm--*.sql

    echo -e $HR
    echo "pg_ivm uninstall successful"
}

if [ "$action" == 'install' ]; then
    Install
fi
if [ "$action" == 'uninstall' ]; then
    Uninstall
fi
