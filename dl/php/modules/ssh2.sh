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
ssh2_version="1.6.1"

if [ ${version} -le "74" ]; then
    ssh2_version="1.4.1"
fi

Install() {
    # 检查是否已经安装
    is_install=$(cat ${php_path}/etc/php.ini | grep '^extension=ssh2')
    if [ "${is_install}" != "" ]; then
        error "PHP-${version} ssh2 already installed"
    fi

    # 安装依赖
    if [ ${OS} == "rhel" ]; then
        dnf install libssh2-devel -y
    elif [ ${OS} == "debian" ] || [ ${OS} == "ubuntu" ]; then
        apt-get install libssh2-1-dev -y
    else
        error "Unsupported operating system"
    fi

    cd ${php_path}/src/ext
    rm -rf ssh2
    rm -rf ssh2-${ssh2_version}.tgz
    dl "${php_path}/src/ext" "/php/modules/ssh2-${ssh2_version}.tgz"

    tar -xzf ssh2-${ssh2_version}.tgz
    mv ssh2-${ssh2_version} ssh2
    rm -f package.xml
    rm -f ssh2-${ssh2_version}.tgz
    cd ssh2
    ${php_path}/bin/phpize
    ./configure --with-php-config=${php_path}/bin/php-config
    make
    if [ "$?" != "0" ]; then
        rm -rf ${php_path}/src/ext/ssh2
        error "PHP-${version} ssh2 compilation failed"
    fi
    make install
    if [ "$?" != "0" ]; then
        rm -rf ${php_path}/src/ext/ssh2
        error "PHP-${version} ssh2 installation failed"
    fi

    sed -i '/;panel/a\extension=ssh2' ${php_path}/etc/php.ini

    # 重载PHP
    reload_php ${version}
    echo -e $HR
    echo "PHP-${version} ssh2 installation successful"
}

Uninstall() {
    # 检查是否已经安装
    is_install=$(cat ${php_path}/etc/php.ini | grep '^extension=ssh2$')
    if [ "${is_install}" == "" ]; then
        error "PHP-${version} ssh2 not installed"
    fi

    sed -i '/extension=ssh2/d' ${php_path}/etc/php.ini

    # 重载PHP
    reload_php ${version}
    echo -e $HR
    echo "PHP-${version} ssh2 uninstall successful"
}

if [ "$action" == 'install' ]; then
    Install
fi
if [ "$action" == 'uninstall' ]; then
    Uninstall
fi
