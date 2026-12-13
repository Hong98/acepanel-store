#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

action=${1}
postgresql_path="${setup_path}/server/postgresql"
pg_cron_version="1.6.8"
conf="${postgresql_path}/data/postgresql.conf"
j=$(calculate_j)

if [ ! -f "${postgresql_path}/bin/pg_config" ]; then
    error "PostgreSQL is not installed"
fi

Install() {
    cd ${postgresql_path}
    rm -rf pg_cron-${pg_cron_version}
    dl "${postgresql_path}" "/postgresql/extensions/pg_cron-${pg_cron_version}.tar.gz"

    tar -zxvf pg_cron-${pg_cron_version}.tar.gz
    rm -f pg_cron-${pg_cron_version}.tar.gz
    cd pg_cron-${pg_cron_version}
    make -j${j} PG_CONFIG=${postgresql_path}/bin/pg_config
    if [ "$?" != "0" ]; then
        cd ${postgresql_path}
        rm -rf pg_cron-${pg_cron_version}
        error "pg_cron compilation failed"
    fi
    make install PG_CONFIG=${postgresql_path}/bin/pg_config
    if [ "$?" != "0" ]; then
        cd ${postgresql_path}
        rm -rf pg_cron-${pg_cron_version}
        error "pg_cron installation failed"
    fi
    cd ${postgresql_path}
    rm -rf pg_cron-${pg_cron_version}

    if ! grep -E "^shared_preload_libraries" ${conf} | grep -qw "pg_cron"; then
        current=$(grep -E "^shared_preload_libraries" ${conf} | head -1 | cut -d"'" -f2 | tr -d ' ')
        if [ -z "${current}" ]; then
            new="pg_cron"
        else
            new="${current},pg_cron"
        fi
        sed -i "s|^#\?shared_preload_libraries = '[^']*'|shared_preload_libraries = '${new}'|" ${conf}
    fi

    chown -R postgres:postgres ${postgresql_path}
    chmod -R 700 ${postgresql_path}

    echo -e $HR
    echo "pg_cron installation successful"
}

Uninstall() {
    if [ ! -f "${postgresql_path}/share/extension/pg_cron.control" ]; then
        error "pg_cron not installed"
    fi

    current=$(grep -E "^shared_preload_libraries" ${conf} | head -1 | cut -d"'" -f2 | tr -d ' ')
    if echo ",${current}," | grep -q ",pg_cron,"; then
        new=$(echo "${current}" | tr ',' '\n' | grep -vx "pg_cron" | paste -sd, -)
        sed -i "s|^shared_preload_libraries = '[^']*'|shared_preload_libraries = '${new}'|" ${conf}
    fi

    rm -f ${postgresql_path}/lib/pg_cron.so
    rm -f ${postgresql_path}/share/extension/pg_cron.control
    rm -f ${postgresql_path}/share/extension/pg_cron--*.sql

    echo -e $HR
    echo "pg_cron uninstall successful"
}

if [ "$action" == 'install' ]; then
    Install
fi
if [ "$action" == 'uninstall' ]; then
    Uninstall
fi
