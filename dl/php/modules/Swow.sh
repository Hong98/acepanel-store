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
swow_version="1.6.2"

Install() {
    # 检查是否已经安装
    is_install=$(cat ${php_path}/etc/php.ini | grep '^extension=swow')
    if [ "${is_install}" != "" ]; then
        error "PHP-${version} swow already installed"
    fi

    cd ${php_path}/src/ext
    rm -rf swow
    rm -rf swow-${swow_version}.zip
    dl "${php_path}/src/ext" "/php/modules/swow-${swow_version}.zip"

    unzip swow-${swow_version}.zip
    mv swow-${swow_version} swow
    rm -f swow-${swow_version}.zip
    cd swow/ext
    ${php_path}/bin/phpize
    ./configure --with-php-config=${php_path}/bin/php-config
    make
    if [ "$?" != "0" ]; then
        rm -rf ${php_path}/src/ext/swow
        error "PHP-${version} swow compilation failed"
    fi
    make install
    if [ "$?" != "0" ]; then
        rm -rf ${php_path}/src/ext/swow
        error "PHP-${version} swow installation failed"
    fi

    sed -i '/;panel/a\extension=swow' ${php_path}/etc/php.ini

    # 重载PHP
    reload_php ${version}
    echo -e $HR
    echo "PHP-${version} swow installation successful"
}

Uninstall() {
    # 检查是否已经安装
    is_install=$(cat ${php_path}/etc/php.ini | grep '^extension=swow$')
    if [ "${is_install}" == "" ]; then
        error "PHP-${version} swow not installed"
    fi

    sed -i '/extension=swow/d' ${php_path}/etc/php.ini

    # 重载PHP
    reload_php ${version}
    echo -e $HR
    echo "PHP-${version} swow uninstall successful"
}

if [ "$action" == 'install' ]; then
    Install
fi
if [ "$action" == 'uninstall' ]; then
    Uninstall
fi
