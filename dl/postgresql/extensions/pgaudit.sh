#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

action=${1}
postgresql_path="${setup_path}/server/postgresql"
# pgaudit 版本号跟随 PostgreSQL 大版本，18.x 对应 PostgreSQL 18
pgaudit_version="18.1"
conf="${postgresql_path}/data/postgresql.conf"
j=$(calculate_j)

if [ ! -f "${postgresql_path}/bin/pg_config" ]; then
    error "PostgreSQL is not installed"
fi

Install() {
    cd ${postgresql_path}
    rm -rf pgaudit-${pgaudit_version}
    dl "${postgresql_path}" "/postgresql/extensions/pgaudit-${pgaudit_version}.tar.gz"

    tar -zxvf pgaudit-${pgaudit_version}.tar.gz
    rm -f pgaudit-${pgaudit_version}.tar.gz
    cd pgaudit-${pgaudit_version}
    make -j${j} USE_PGXS=1 PG_CONFIG=${postgresql_path}/bin/pg_config
    if [ "$?" != "0" ]; then
        cd ${postgresql_path}
        rm -rf pgaudit-${pgaudit_version}
        error "pgaudit compilation failed"
    fi
    make install USE_PGXS=1 PG_CONFIG=${postgresql_path}/bin/pg_config
    if [ "$?" != "0" ]; then
        cd ${postgresql_path}
        rm -rf pgaudit-${pgaudit_version}
        error "pgaudit installation failed"
    fi
    cd ${postgresql_path}
    rm -rf pgaudit-${pgaudit_version}

    if ! grep -E "^shared_preload_libraries" ${conf} | grep -qw "pgaudit"; then
        current=$(grep -E "^shared_preload_libraries" ${conf} | head -1 | cut -d"'" -f2 | tr -d ' ')
        if [ -z "${current}" ]; then
            new="pgaudit"
        else
            new="${current},pgaudit"
        fi
        sed -i "s|^#\?shared_preload_libraries = '[^']*'|shared_preload_libraries = '${new}'|" ${conf}
    fi

    chown -R postgres:postgres ${postgresql_path}
    chmod -R 700 ${postgresql_path}

    echo -e $HR
    echo "pgaudit installation successful"
}

Uninstall() {
    if [ ! -f "${postgresql_path}/share/extension/pgaudit.control" ]; then
        error "pgaudit not installed"
    fi

    current=$(grep -E "^shared_preload_libraries" ${conf} | head -1 | cut -d"'" -f2 | tr -d ' ')
    if echo ",${current}," | grep -q ",pgaudit,"; then
        new=$(echo "${current}" | tr ',' '\n' | grep -vx "pgaudit" | paste -sd, -)
        sed -i "s|^shared_preload_libraries = '[^']*'|shared_preload_libraries = '${new}'|" ${conf}
    fi

    rm -f ${postgresql_path}/lib/pgaudit.so
    rm -f ${postgresql_path}/share/extension/pgaudit.control
    rm -f ${postgresql_path}/share/extension/pgaudit--*.sql

    echo -e $HR
    echo "pgaudit uninstall successful"
}

if [ "$action" == 'install' ]; then
    Install
fi
if [ "$action" == 'uninstall' ]; then
    Uninstall
fi
