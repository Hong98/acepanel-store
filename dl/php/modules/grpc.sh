#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

action=${1}
version=${2}
php_path="${setup_path}/server/php/${version}"
grpc_version="1.85.0"

Install() {
    # 检查是否已经安装
    is_install=$(cat ${php_path}/etc/php.ini | grep '^extension=grpc')
    if [ "${is_install}" != "" ]; then
        error "PHP-${version} grpc already installed"
    fi

    cd ${php_path}/src/ext
    rm -rf grpc
    rm -rf grpc-${grpc_version}.tgz
    dl "${php_path}/src/ext" "/php/modules/grpc-${grpc_version}.tgz"

    tar -xzf grpc-${grpc_version}.tgz
    mv grpc-${grpc_version} grpc
    rm -f package.xml
    rm -f grpc-${grpc_version}.tgz
    cd grpc
    ${php_path}/bin/phpize
    ./configure --with-php-config=${php_path}/bin/php-config
    make
    if [ "$?" != "0" ]; then
        rm -rf ${php_path}/src/ext/grpc
        error "PHP-${version} grpc compilation failed"
    fi
    make install
    if [ "$?" != "0" ]; then
        rm -rf ${php_path}/src/ext/grpc
        error "PHP-${version} grpc installation failed"
    fi

    sed -i '/;panel/a\extension=grpc' ${php_path}/etc/php.ini

    # 重载PHP
    reload_php ${version}
    echo -e $HR
    echo "PHP-${version} grpc installation successful"
}

Uninstall() {
    # 检查是否已经安装
    is_install=$(cat ${php_path}/etc/php.ini | grep '^extension=grpc$')
    if [ "${is_install}" == "" ]; then
        error "PHP-${version} grpc not installed"
    fi

    sed -i '/extension=grpc/d' ${php_path}/etc/php.ini

    # 重载PHP
    reload_php ${version}
    echo -e $HR
    echo "PHP-${version} grpc uninstall successful"
}

if [ "$action" == 'install' ]; then
    Install
fi
if [ "$action" == 'uninstall' ]; then
    Uninstall
fi
