#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

action=${1}
postgresql_path="${setup_path}/server/postgresql"
pgvector_version="0.8.7"
j=$(calculate_j)

if [ ! -f "${postgresql_path}/bin/pg_config" ]; then
    error "PostgreSQL is not installed"
fi

Install() {
    cd ${postgresql_path}
    rm -rf pgvector-${pgvector_version}
    dl "${postgresql_path}" "/postgresql/extensions/pgvector-${pgvector_version}.tar.gz"

    tar -zxvf pgvector-${pgvector_version}.tar.gz
    rm -f pgvector-${pgvector_version}.tar.gz
    cd pgvector-${pgvector_version}
    # OPTFLAGS="" 关闭 pgvector 默认的 -march=native，避免 VPS 跨 CPU 迁移后 SIGILL
    make -j${j} OPTFLAGS="" PG_CONFIG=${postgresql_path}/bin/pg_config
    if [ "$?" != "0" ]; then
        cd ${postgresql_path}
        rm -rf pgvector-${pgvector_version}
        error "pgvector compilation failed"
    fi
    make install PG_CONFIG=${postgresql_path}/bin/pg_config
    if [ "$?" != "0" ]; then
        cd ${postgresql_path}
        rm -rf pgvector-${pgvector_version}
        error "pgvector installation failed"
    fi
    cd ${postgresql_path}
    rm -rf pgvector-${pgvector_version}

    chown -R postgres:postgres ${postgresql_path}
    chmod -R 700 ${postgresql_path}

    echo -e $HR
    echo "pgvector installation successful"
}

Uninstall() {
    if [ ! -f "${postgresql_path}/share/extension/vector.control" ]; then
        error "pgvector not installed"
    fi

    rm -f ${postgresql_path}/lib/vector.so
    rm -f ${postgresql_path}/share/extension/vector.control
    rm -f ${postgresql_path}/share/extension/vector--*.sql
    rm -rf ${postgresql_path}/include/server/extension/vector

    echo -e $HR
    echo "pgvector uninstall successful"
}

if [ "$action" == 'install' ]; then
    Install
fi
if [ "$action" == 'uninstall' ]; then
    Uninstall
fi
