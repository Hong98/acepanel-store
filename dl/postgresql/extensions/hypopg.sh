#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

action=${1}
postgresql_path="${setup_path}/server/postgresql"
hypopg_version="1.4.5"
j=$(calculate_j)

if [ ! -f "${postgresql_path}/bin/pg_config" ]; then
    error "PostgreSQL is not installed"
fi

Install() {
    cd ${postgresql_path}
    rm -rf hypopg-${hypopg_version}
    dl "${postgresql_path}" "/postgresql/extensions/hypopg-${hypopg_version}.tar.gz"

    tar -zxvf hypopg-${hypopg_version}.tar.gz
    rm -f hypopg-${hypopg_version}.tar.gz
    cd hypopg-${hypopg_version}
    make -j${j} PG_CONFIG=${postgresql_path}/bin/pg_config
    if [ "$?" != "0" ]; then
        cd ${postgresql_path}
        rm -rf hypopg-${hypopg_version}
        error "hypopg compilation failed"
    fi
    make install PG_CONFIG=${postgresql_path}/bin/pg_config
    if [ "$?" != "0" ]; then
        cd ${postgresql_path}
        rm -rf hypopg-${hypopg_version}
        error "hypopg installation failed"
    fi
    cd ${postgresql_path}
    rm -rf hypopg-${hypopg_version}

    chown -R postgres:postgres ${postgresql_path}
    chmod -R 700 ${postgresql_path}

    echo -e $HR
    echo "hypopg installation successful"
}

Uninstall() {
    if [ ! -f "${postgresql_path}/share/extension/hypopg.control" ]; then
        error "hypopg not installed"
    fi

    rm -f ${postgresql_path}/lib/hypopg.so
    rm -f ${postgresql_path}/share/extension/hypopg.control
    rm -f ${postgresql_path}/share/extension/hypopg--*.sql

    echo -e $HR
    echo "hypopg uninstall successful"
}

if [ "$action" == 'install' ]; then
    Install
fi
if [ "$action" == 'uninstall' ]; then
    Uninstall
fi
