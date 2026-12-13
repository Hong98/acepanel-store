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
pdo_sqlsrv_version="5.13.3"

if [ ${version} -le "82" ]; then
    pdo_sqlsrv_version="5.12.0"
fi
if [ ${version} -le "80" ]; then
    pdo_sqlsrv_version="5.11.1"
fi
if [ ${version} -le "74" ]; then
    pdo_sqlsrv_version="5.10.1"
fi

Install() {
    # 检查是否已经安装
    is_install=$(cat ${php_path}/etc/php.ini | grep '^extension=pdo_sqlsrv')
    if [ "${is_install}" != "" ]; then
        error "PHP-${version} pdo_sqlsrv already installed"
    fi

    # 安装依赖
    if [ ${OS} == "rhel" ]; then
        dnf install unixODBC-devel -y
    elif [ ${OS} == "debian" ] || [ ${OS} == "ubuntu" ]; then
        apt-get install unixodbc-dev -y
    else
        error "Unsupported operating system"
    fi

    cd ${php_path}/src/ext
    rm -rf pdo_sqlsrv
    rm -rf pdo_sqlsrv-${pdo_sqlsrv_version}.tgz
    dl "${php_path}/src/ext" "/php/modules/pdo_sqlsrv-${pdo_sqlsrv_version}.tgz"

    tar -xzf pdo_sqlsrv-${pdo_sqlsrv_version}.tgz
    mv pdo_sqlsrv-${pdo_sqlsrv_version} pdo_sqlsrv
    rm -f package.xml
    rm -f pdo_sqlsrv-${pdo_sqlsrv_version}.tgz
    cd pdo_sqlsrv
    ${php_path}/bin/phpize
    ./configure --with-php-config=${php_path}/bin/php-config
    make
    if [ "$?" != "0" ]; then
        rm -rf ${php_path}/src/ext/pdo_sqlsrv
        error "PHP-${version} pdo_sqlsrv compilation failed"
    fi
    make install
    if [ "$?" != "0" ]; then
        rm -rf ${php_path}/src/ext/pdo_sqlsrv
        error "PHP-${version} pdo_sqlsrv installation failed"
    fi

    sed -i '/;panel/a\extension=pdo_sqlsrv' ${php_path}/etc/php.ini

    # 重载PHP
    reload_php ${version}
    echo -e $HR
    echo "PHP-${version} pdo_sqlsrv installation successful"
}

Uninstall() {
    # 检查是否已经安装
    is_install=$(cat ${php_path}/etc/php.ini | grep '^extension=pdo_sqlsrv$')
    if [ "${is_install}" == "" ]; then
        error "PHP-${version} pdo_sqlsrv not installed"
    fi

    sed -i '/extension=pdo_sqlsrv/d' ${php_path}/etc/php.ini

    # 重载PHP
    reload_php ${version}
    echo -e $HR
    echo "PHP-${version} pdo_sqlsrv uninstall successful"
}

if [ "$action" == 'install' ]; then
    Install
fi
if [ "$action" == 'uninstall' ]; then
    Uninstall
fi
