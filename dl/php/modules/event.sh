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
event_version="3.2.0"

Install() {
    # 检查是否已经安装
    is_install=$(cat ${php_path}/etc/php.ini | grep '^extension=event')
    if [ "${is_install}" != "" ]; then
        error "PHP-${version} event already installed"
    fi

    # 安装依赖
    if [ ${OS} == "rhel" ]; then
        dnf install libevent-devel -y
    elif [ ${OS} == "debian" ] || [ ${OS} == "ubuntu" ]; then
        apt-get install libevent-dev -y
    else
        error "Unsupported operating system"
    fi

    cd ${php_path}/src/ext
    rm -rf event
    rm -rf event-${event_version}.tgz
    dl "${php_path}/src/ext" "/php/modules/event-${event_version}.tgz"

    tar -xzf event-${event_version}.tgz
    mv event-${event_version} event
    rm -f package.xml
    rm -f event-${event_version}.tgz
    cd event
    ${php_path}/bin/phpize
    ./configure --with-php-config=${php_path}/bin/php-config
    make
    if [ "$?" != "0" ]; then
        rm -rf ${php_path}/src/ext/event
        error "PHP-${version} event compilation failed"
    fi
    make install
    if [ "$?" != "0" ]; then
        rm -rf ${php_path}/src/ext/event
        error "PHP-${version} event installation failed"
    fi

    sed -i '/;panel/a\extension=event' ${php_path}/etc/php.ini

    # 重载PHP
    reload_php ${version}
    echo -e $HR
    echo "PHP-${version} event installation successful"
}

Uninstall() {
    # 检查是否已经安装
    is_install=$(cat ${php_path}/etc/php.ini | grep '^extension=event$')
    if [ "${is_install}" == "" ]; then
        error "PHP-${version} event not installed"
    fi

    sed -i '/extension=event/d' ${php_path}/etc/php.ini

    # 重载PHP
    reload_php ${version}
    echo -e $HR
    echo "PHP-${version} event uninstall successful"
}

if [ "$action" == 'install' ]; then
    Install
fi
if [ "$action" == 'uninstall' ]; then
    Uninstall
fi
