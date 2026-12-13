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
apcu_version="5.1.28"

Install() {
    # 检查是否已经安装
    is_install=$(cat ${php_path}/etc/php.ini | grep '^extension=apcu$')
    if [ "${is_install}" != "" ]; then
        error "PHP-${version} apcu already installed"
    fi

    cd ${php_path}/src/ext
    rm -rf apcu
    rm -rf apcu-${apcu_version}.tgz
    dl "${php_path}/src/ext" "/php/modules/apcu-${apcu_version}.zip"

    unzip -o apcu-${apcu_version}.zip
    mv apcu-${apcu_version} apcu
    rm -f apcu-${apcu_version}.zip
    cd apcu
    ${php_path}/bin/phpize
    ./configure --with-php-config=${php_path}/bin/php-config
    make
    if [ "$?" != "0" ]; then
        rm -rf ${php_path}/src/ext/apcu
        error "PHP-${version} apcu compilation failed"
    fi
    make install
    if [ "$?" != "0" ]; then
        rm -rf ${php_path}/src/ext/apcu
        error "PHP-${version} apcu installation failed"
    fi

    sed -i '/;panel/a\extension=apcu' ${php_path}/etc/php.ini

    # 重载PHP
    reload_php ${version}
    echo -e $HR
    echo "PHP-${version} apcu installation successful"
}

Uninstall() {
    # 检查是否已经安装
    is_install=$(cat ${php_path}/etc/php.ini | grep '^extension=apcu$')
    if [ "${is_install}" == "" ]; then
        error "PHP-${version} apcu not installed"
    fi

    sed -i '/extension=apcu/d' ${php_path}/etc/php.ini

    # 重载PHP
    reload_php ${version}
    echo -e $HR
    echo "PHP-${version} apcu uninstall successful"
}

if [ "$action" == 'install' ]; then
    Install
fi
if [ "$action" == 'uninstall' ]; then
    Uninstall
fi
