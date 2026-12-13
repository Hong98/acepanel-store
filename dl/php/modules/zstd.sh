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
zstd_version="0.18.0"

Install() {
    # 检查是否已经安装
    is_install=$(cat ${php_path}/etc/php.ini | grep '^extension=zstd')
    if [ "${is_install}" != "" ]; then
        error "PHP-${version} zstd already installed"
    fi

    cd ${php_path}/src/ext
    rm -rf zstd
    rm -rf zstd-${zstd_version}.tgz
    dl "${php_path}/src/ext" "/php/modules/zstd-${zstd_version}.tgz"

    tar -xzf zstd-${zstd_version}.tgz
    mv zstd-${zstd_version} zstd
    rm -f package.xml
    rm -f zstd-${zstd_version}.tgz
    cd zstd
    ${php_path}/bin/phpize
    ./configure --with-php-config=${php_path}/bin/php-config
    make
    if [ "$?" != "0" ]; then
        rm -rf ${php_path}/src/ext/zstd
        error "PHP-${version} zstd compilation failed"
    fi
    make install
    if [ "$?" != "0" ]; then
        rm -rf ${php_path}/src/ext/zstd
        error "PHP-${version} zstd installation failed"
    fi

    sed -i '/;panel/a\extension=zstd' ${php_path}/etc/php.ini

    # 重载PHP
    reload_php ${version}
    echo -e $HR
    echo "PHP-${version} zstd installation successful"
}

Uninstall() {
    # 检查是否已经安装
    is_install=$(cat ${php_path}/etc/php.ini | grep '^extension=zstd$')
    if [ "${is_install}" == "" ]; then
        error "PHP-${version} zstd not installed"
    fi

    sed -i '/extension=zstd/d' ${php_path}/etc/php.ini

    # 重载PHP
    reload_php ${version}
    echo -e $HR
    echo "PHP-${version} zstd uninstall successful"
}

if [ "$action" == 'install' ]; then
    Install
fi
if [ "$action" == 'uninstall' ]; then
    Uninstall
fi
