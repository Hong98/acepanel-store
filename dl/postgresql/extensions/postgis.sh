#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

action=${1}
postgresql_path="${setup_path}/server/postgresql"
postgis_version="3.7.0"
j=$(calculate_j)

if [ ! -f "${postgresql_path}/bin/pg_config" ]; then
    error "PostgreSQL is not installed"
fi

Install() {
    # 安装依赖，RHEL 系的 geos/proj/gdal/protobuf-c 由 EPEL 提供
    if [ ${OS} == "rhel" ]; then
        dnf install epel-release -y
        dnf makecache -y
        dnf install geos-devel proj-devel gdal-devel gmp-devel libxml2-devel json-c-devel protobuf-c-devel protobuf-c-compiler pcre2-devel -y
    elif [ ${OS} == "debian" ] || [ ${OS} == "ubuntu" ]; then
        apt-get update
        apt-get install libgeos-dev libproj-dev libgdal-dev libgmp-dev libxml2-dev libjson-c-dev libprotobuf-c-dev protobuf-c-compiler libpcre2-dev -y
    else
        error "Unsupported operating system"
    fi
    if [ "$?" != "0" ]; then
        error "Failed to install dependencies"
    fi

    cd ${postgresql_path}
    rm -rf postgis-${postgis_version}
    dl "${postgresql_path}" "/postgresql/extensions/postgis-${postgis_version}.tar.gz"

    tar -zxvf postgis-${postgis_version}.tar.gz
    rm -f postgis-${postgis_version}.tar.gz
    cd postgis-${postgis_version}
    ./configure --with-pgconfig=${postgresql_path}/bin/pg_config
    if [ "$?" != "0" ]; then
        cd ${postgresql_path}
        rm -rf postgis-${postgis_version}
        error "postgis configuration failed"
    fi
    make -j${j}
    if [ "$?" != "0" ]; then
        cd ${postgresql_path}
        rm -rf postgis-${postgis_version}
        error "postgis compilation failed"
    fi
    make install
    if [ "$?" != "0" ]; then
        cd ${postgresql_path}
        rm -rf postgis-${postgis_version}
        error "postgis installation failed"
    fi
    cd ${postgresql_path}
    rm -rf postgis-${postgis_version}

    chown -R postgres:postgres ${postgresql_path}
    chmod -R 700 ${postgresql_path}

    echo -e $HR
    echo "postgis installation successful"
}

Uninstall() {
    if [ ! -f "${postgresql_path}/share/extension/postgis.control" ]; then
        error "postgis not installed"
    fi

    rm -f ${postgresql_path}/lib/postgis*.so
    rm -f ${postgresql_path}/lib/address_standardizer*.so
    rm -f ${postgresql_path}/share/extension/postgis*
    rm -f ${postgresql_path}/share/extension/address_standardizer*
    rm -rf ${postgresql_path}/share/contrib/postgis-*
    rm -f ${postgresql_path}/bin/shp2pgsql
    rm -f ${postgresql_path}/bin/pgsql2shp
    rm -f ${postgresql_path}/bin/raster2pgsql
    rm -f ${postgresql_path}/bin/pgtopo_export
    rm -f ${postgresql_path}/bin/pgtopo_import
    rm -f ${postgresql_path}/bin/postgis
    rm -f ${postgresql_path}/bin/postgis_restore

    echo -e $HR
    echo "postgis uninstall successful"
}

if [ "$action" == 'install' ]; then
    Install
fi
if [ "$action" == 'uninstall' ]; then
    Uninstall
fi
