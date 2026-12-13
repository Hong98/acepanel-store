#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

action=${1}
postgresql_path="${setup_path}/server/postgresql"
pg_stat_monitor_version="2.4.0"
conf="${postgresql_path}/data/postgresql.conf"
j=$(calculate_j)

if [ ! -f "${postgresql_path}/bin/pg_config" ]; then
    error "PostgreSQL is not installed"
fi

Install() {
    cd ${postgresql_path}
    rm -rf pg_stat_monitor-${pg_stat_monitor_version}
    dl "${postgresql_path}" "/postgresql/extensions/pg_stat_monitor-${pg_stat_monitor_version}.tar.gz"

    tar -zxvf pg_stat_monitor-${pg_stat_monitor_version}.tar.gz
    rm -f pg_stat_monitor-${pg_stat_monitor_version}.tar.gz
    cd pg_stat_monitor-${pg_stat_monitor_version}
    make -j${j} USE_PGXS=1 PG_CONFIG=${postgresql_path}/bin/pg_config
    if [ "$?" != "0" ]; then
        cd ${postgresql_path}
        rm -rf pg_stat_monitor-${pg_stat_monitor_version}
        error "pg_stat_monitor compilation failed"
    fi
    make install USE_PGXS=1 PG_CONFIG=${postgresql_path}/bin/pg_config
    if [ "$?" != "0" ]; then
        cd ${postgresql_path}
        rm -rf pg_stat_monitor-${pg_stat_monitor_version}
        error "pg_stat_monitor installation failed"
    fi
    cd ${postgresql_path}
    rm -rf pg_stat_monitor-${pg_stat_monitor_version}

    if ! grep -E "^shared_preload_libraries" ${conf} | grep -qw "pg_stat_monitor"; then
        current=$(grep -E "^shared_preload_libraries" ${conf} | head -1 | cut -d"'" -f2 | tr -d ' ')
        if [ -z "${current}" ]; then
            new="pg_stat_monitor"
        else
            new="${current},pg_stat_monitor"
        fi
        sed -i "s|^#\?shared_preload_libraries = '[^']*'|shared_preload_libraries = '${new}'|" ${conf}
    fi

    chown -R postgres:postgres ${postgresql_path}
    chmod -R 700 ${postgresql_path}

    echo -e $HR
    echo "pg_stat_monitor installation successful"
}

Uninstall() {
    if [ ! -f "${postgresql_path}/share/extension/pg_stat_monitor.control" ]; then
        error "pg_stat_monitor not installed"
    fi

    current=$(grep -E "^shared_preload_libraries" ${conf} | head -1 | cut -d"'" -f2 | tr -d ' ')
    if echo ",${current}," | grep -q ",pg_stat_monitor,"; then
        new=$(echo "${current}" | tr ',' '\n' | grep -vx "pg_stat_monitor" | paste -sd, -)
        sed -i "s|^shared_preload_libraries = '[^']*'|shared_preload_libraries = '${new}'|" ${conf}
    fi

    rm -f ${postgresql_path}/lib/pg_stat_monitor.so
    rm -f ${postgresql_path}/share/extension/pg_stat_monitor.control
    rm -f ${postgresql_path}/share/extension/pg_stat_monitor--*.sql

    echo -e $HR
    echo "pg_stat_monitor uninstall successful"
}

if [ "$action" == 'install' ]; then
    Install
fi
if [ "$action" == 'uninstall' ]; then
    Uninstall
fi
