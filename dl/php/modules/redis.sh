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
phpredis_version="6.3.0"

Install() {
    # 检查是否已经安装
    is_install=$(cat ${php_path}/etc/php.ini | grep '^extension=redis$')
    if [ "${is_install}" != "" ]; then
        error "PHP-${version} phpredis already installed"
    fi

    # 安装依赖
    if [ ${OS} == "rhel" ]; then
        dnf install libzstd-devel -y
    elif [ ${OS} == "debian" ] || [ ${OS} == "ubuntu" ]; then
        apt-get install libzstd-dev -y
    else
        error "Unsupported operating system"
    fi

    cd ${php_path}/src/ext
    rm -rf phpredis
    rm -rf phpredis-${phpredis_version}.zip
    dl "${php_path}/src/ext" "/php/modules/phpredis-${phpredis_version}.zip"

    unzip -o phpredis-${phpredis_version}.zip
    mv phpredis-${phpredis_version} phpredis
    rm -f phpredis-${phpredis_version}.zip
    cd phpredis
    ${php_path}/bin/phpize
    ./configure --with-php-config=${php_path}/bin/php-config --enable-redis-igbinary --enable-redis-zstd
    make
    if [ "$?" != "0" ]; then
        rm -rf ${php_path}/src/ext/phpredis
        error "PHP-${version} phpredis compilation failed"
    fi
    make install
    if [ "$?" != "0" ]; then
        rm -rf ${php_path}/src/ext/phpredis
        error "PHP-${version} phpredis installation failed"
    fi

    sed -i '/;panel/a\extension=redis' ${php_path}/etc/php.ini

    # 重载PHP
    reload_php ${version}
    echo -e $HR
    echo "PHP-${version} phpredis installation successful"
}

Uninstall() {
    # 检查是否已经安装
    is_install=$(cat ${php_path}/etc/php.ini | grep '^extension=redis$')
    if [ "${is_install}" == "" ]; then
        error "PHP-${version} phpredis not installed"
    fi

    sed -i '/extension=redis/d' ${php_path}/etc/php.ini

    # 重载PHP
    reload_php ${version}
    echo -e $HR
    echo "PHP-${version} phpredis uninstall successful"
}

if [ "$action" == 'install' ]; then
    Install
fi
if [ "$action" == 'uninstall' ]; then
    Uninstall
fi
