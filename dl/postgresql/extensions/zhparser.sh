#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

action=${1}
postgresql_path="${setup_path}/server/postgresql"
zhparser_version="2.3"
scws_version="1.2.3"
j=$(calculate_j)

if [ ! -f "${postgresql_path}/bin/pg_config" ]; then
    error "PostgreSQL is not installed"
fi

Install() {
    # 编译安装 SCWS 分词库到 /usr/local，zhparser 通过 rpath 链接，已存在时跳过
    if [ ! -f "/usr/local/lib/libscws.so" ]; then
        cd ${postgresql_path}
        rm -rf scws-${scws_version}
        dl "${postgresql_path}" "/postgresql/extensions/scws-${scws_version}.tar.gz"

        tar -zxvf scws-${scws_version}.tar.gz
        rm -f scws-${scws_version}.tar.gz
        cd scws-${scws_version}
        ./configure --prefix=/usr/local
        if [ "$?" != "0" ]; then
            cd ${postgresql_path}
            rm -rf scws-${scws_version}
            error "scws configuration failed"
        fi
        make -j${j}
        if [ "$?" != "0" ]; then
            cd ${postgresql_path}
            rm -rf scws-${scws_version}
            error "scws compilation failed"
        fi
        make install
        if [ "$?" != "0" ]; then
            cd ${postgresql_path}
            rm -rf scws-${scws_version}
            error "scws installation failed"
        fi
        cd ${postgresql_path}
        rm -rf scws-${scws_version}
    fi

    cd ${postgresql_path}
    rm -rf zhparser-${zhparser_version}
    dl "${postgresql_path}" "/postgresql/extensions/zhparser-${zhparser_version}.tar.gz"

    tar -zxvf zhparser-${zhparser_version}.tar.gz
    rm -f zhparser-${zhparser_version}.tar.gz
    cd zhparser-${zhparser_version}
    make -j${j} SCWS_HOME=/usr/local PG_CONFIG=${postgresql_path}/bin/pg_config
    if [ "$?" != "0" ]; then
        cd ${postgresql_path}
        rm -rf zhparser-${zhparser_version}
        error "zhparser compilation failed"
    fi
    make install SCWS_HOME=/usr/local PG_CONFIG=${postgresql_path}/bin/pg_config
    if [ "$?" != "0" ]; then
        cd ${postgresql_path}
        rm -rf zhparser-${zhparser_version}
        error "zhparser installation failed"
    fi
    cd ${postgresql_path}
    rm -rf zhparser-${zhparser_version}

    chown -R postgres:postgres ${postgresql_path}
    chmod -R 700 ${postgresql_path}

    echo -e $HR
    echo "zhparser installation successful"
}

Uninstall() {
    if [ ! -f "${postgresql_path}/share/extension/zhparser.control" ]; then
        error "zhparser not installed"
    fi

    rm -f ${postgresql_path}/lib/zhparser.so
    rm -f ${postgresql_path}/share/extension/zhparser.control
    rm -f ${postgresql_path}/share/extension/zhparser--*.sql
    rm -f ${postgresql_path}/share/tsearch_data/dict.utf8.xdb
    rm -f ${postgresql_path}/share/tsearch_data/rules.utf8.ini

    # 移除 SCWS 分词库
    rm -f /usr/local/lib/libscws.*
    rm -rf /usr/local/include/scws
    rm -f /usr/local/bin/scws
    rm -f /usr/local/bin/scws-cli
    rm -f /usr/local/bin/scws-gen-dict

    echo -e $HR
    echo "zhparser uninstall successful"
}

if [ "$action" == 'install' ]; then
    Install
fi
if [ "$action" == 'uninstall' ]; then
    Uninstall
fi
