#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

action=${1}
postgresql_path="${setup_path}/server/postgresql"
timescaledb_version="2.32.1"
conf="${postgresql_path}/data/postgresql.conf"
j=$(calculate_j)

if [ ! -f "${postgresql_path}/bin/pg_config" ]; then
    error "PostgreSQL is not installed"
fi

Install() {
    # 安装依赖
    if [ ${OS} == "rhel" ]; then
        dnf install cmake -y
    elif [ ${OS} == "debian" ] || [ ${OS} == "ubuntu" ]; then
        apt-get install cmake -y
    else
        error "Unsupported operating system"
    fi
    if [ "$?" != "0" ]; then
        error "Failed to install dependencies"
    fi

    cd ${postgresql_path}
    rm -rf timescaledb-${timescaledb_version}
    dl "${postgresql_path}" "/postgresql/extensions/timescaledb-${timescaledb_version}.tar.gz"

    tar -zxvf timescaledb-${timescaledb_version}.tar.gz
    rm -f timescaledb-${timescaledb_version}.tar.gz
    cd timescaledb-${timescaledb_version}
    ./bootstrap -DCMAKE_BUILD_TYPE=Release -DPG_CONFIG=${postgresql_path}/bin/pg_config -DREGRESS_CHECKS=OFF -DWARNINGS_AS_ERRORS=OFF
    if [ "$?" != "0" ]; then
        cd ${postgresql_path}
        rm -rf timescaledb-${timescaledb_version}
        error "timescaledb configuration failed"
    fi
    cd build
    make -j${j}
    if [ "$?" != "0" ]; then
        cd ${postgresql_path}
        rm -rf timescaledb-${timescaledb_version}
        error "timescaledb compilation failed"
    fi
    make install
    if [ "$?" != "0" ]; then
        cd ${postgresql_path}
        rm -rf timescaledb-${timescaledb_version}
        error "timescaledb installation failed"
    fi
    cd ${postgresql_path}
    rm -rf timescaledb-${timescaledb_version}

    if ! grep -E "^shared_preload_libraries" ${conf} | grep -qw "timescaledb"; then
        current=$(grep -E "^shared_preload_libraries" ${conf} | head -1 | cut -d"'" -f2 | tr -d ' ')
        if [ -z "${current}" ]; then
            new="timescaledb"
        else
            new="${current},timescaledb"
        fi
        sed -i "s|^#\?shared_preload_libraries = '[^']*'|shared_preload_libraries = '${new}'|" ${conf}
    fi

    chown -R postgres:postgres ${postgresql_path}
    chmod -R 700 ${postgresql_path}

    echo -e $HR
    echo "timescaledb installation successful"
}

Uninstall() {
    if [ ! -f "${postgresql_path}/share/extension/timescaledb.control" ]; then
        error "timescaledb not installed"
    fi

    current=$(grep -E "^shared_preload_libraries" ${conf} | head -1 | cut -d"'" -f2 | tr -d ' ')
    if echo ",${current}," | grep -q ",timescaledb,"; then
        new=$(echo "${current}" | tr ',' '\n' | grep -vx "timescaledb" | paste -sd, -)
        sed -i "s|^shared_preload_libraries = '[^']*'|shared_preload_libraries = '${new}'|" ${conf}
    fi

    rm -f ${postgresql_path}/lib/timescaledb*.so
    rm -f ${postgresql_path}/share/extension/timescaledb.control
    rm -f ${postgresql_path}/share/extension/timescaledb--*.sql

    echo -e $HR
    echo "timescaledb uninstall successful"
}

if [ "$action" == 'install' ]; then
    Install
fi
if [ "$action" == 'uninstall' ]; then
    Uninstall
fi
