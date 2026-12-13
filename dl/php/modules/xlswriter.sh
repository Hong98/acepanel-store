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
xlswriter_version="3.0.0"

Install() {
    # 检查是否已经安装
    is_install=$(cat ${php_path}/etc/php.ini | grep '^extension=xlswriter')
    if [ "${is_install}" != "" ]; then
        error "PHP-${version} xlswriter already installed"
    fi

    cd ${php_path}/src/ext
    rm -rf xlswriter
    rm -rf xlswriter-${xlswriter_version}.tgz
    dl "${php_path}/src/ext" "/php/modules/xlswriter-${xlswriter_version}.tgz"

    tar -xzf xlswriter-${xlswriter_version}.tgz
    mv xlswriter-${xlswriter_version} xlswriter
    rm -f package.xml
    rm -f xlswriter-${xlswriter_version}.tgz
    cd xlswriter
    # gcc>=15 补丁
    gcc_major=$(gcc -dumpversion 2>/dev/null | cut -d. -f1)
    if [ "${gcc_major:-0}" -ge 15 ]; then
        export CFLAGS="-std=gnu17${CFLAGS:+ $CFLAGS}"
    fi
    ${php_path}/bin/phpize
    ./configure --with-php-config=${php_path}/bin/php-config
    make
    if [ "$?" != "0" ]; then
        rm -rf ${php_path}/src/ext/xlswriter
        error "PHP-${version} xlswriter compilation failed"
    fi
    make install
    if [ "$?" != "0" ]; then
        rm -rf ${php_path}/src/ext/xlswriter
        error "PHP-${version} xlswriter installation failed"
    fi

    sed -i '/;panel/a\extension=xlswriter' ${php_path}/etc/php.ini

    # 重载PHP
    reload_php ${version}
    echo -e $HR
    echo "PHP-${version} xlswriter installation successful"
}

Uninstall() {
    # 检查是否已经安装
    is_install=$(cat ${php_path}/etc/php.ini | grep '^extension=xlswriter$')
    if [ "${is_install}" == "" ]; then
        error "PHP-${version} xlswriter not installed"
    fi

    sed -i '/extension=xlswriter/d' ${php_path}/etc/php.ini

    # 重载PHP
    reload_php ${version}
    echo -e $HR
    echo "PHP-${version} xlswriter uninstall successful"
}

if [ "$action" == 'install' ]; then
    Install
fi
if [ "$action" == 'uninstall' ]; then
    Uninstall
fi
