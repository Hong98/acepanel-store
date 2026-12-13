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

Install() {
    # 检查是否已经安装
    is_install=$(cat ${php_path}/etc/php.ini | grep '^zend_extension=opcache$')
    if [ "${is_install}" != "" ]; then
        error "PHP-${version} Zend OPcache already installed"
    fi

    # 参数调整页在安装前也能写 opcache.* 项，先清掉，免得和下面的默认值重复
    sed -i '/^opcache.*$/d' ${php_path}/etc/php.ini

    if [ ${version} -ge "80" ]; then
        sed -i '/;panel/a\zend_extension=opcache\nopcache.enable = 1\nopcache.enable_cli=1\nopcache.memory_consumption=128\nopcache.interned_strings_buffer=32\nopcache.max_accelerated_files=100000\nopcache.revalidate_freq=3\nopcache.jit_buffer_size=128m\nopcache.jit=tracing' ${php_path}/etc/php.ini
    else
        sed -i '/;panel/a\zend_extension=opcache\nopcache.enable = 1\nopcache.enable_cli=1\nopcache.memory_consumption=128\nopcache.interned_strings_buffer=32\nopcache.max_accelerated_files=100000\nopcache.revalidate_freq=3' ${php_path}/etc/php.ini
    fi

    # 重载PHP
    reload_php ${version}
    echo -e $HR
    echo "PHP-${version} Zend OPcache installation successful"
}

Uninstall() {
    # 检查是否已经安装
    is_install=$(cat ${php_path}/etc/php.ini | grep '^zend_extension=opcache$')
    if [ "${is_install}" == "" ]; then
        error "PHP-${version} Zend OPcache not installed"
    fi

    sed -i '/^opcache.*$/d' ${php_path}/etc/php.ini
    sed -i '/zend_extension=opcache/d' ${php_path}/etc/php.ini

    # 重载PHP
    reload_php ${version}
    echo -e $HR
    echo "PHP-${version} Zend OPcache uninstall successful"
}

if [ "$action" == 'install' ]; then
    Install
fi
if [ "$action" == 'uninstall' ]; then
    Uninstall
fi
