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
yaml_version="2.3.0"

Install() {
    # 检查是否已经安装
    is_install=$(cat ${php_path}/etc/php.ini | grep '^extension=yaml')
    if [ "${is_install}" != "" ]; then
        error "PHP-${version} yaml already installed"
    fi

    # 安装依赖
    if [ ${OS} == "rhel" ]; then
        dnf install libyaml-devel -y
    elif [ ${OS} == "debian" ] || [ ${OS} == "ubuntu" ]; then
        apt-get install libyaml-dev -y
    else
        error "Unsupported operating system"
    fi

    cd ${php_path}/src/ext
    rm -rf yaml
    rm -rf yaml-${yaml_version}.tgz
    dl "${php_path}/src/ext" "/php/modules/yaml-${yaml_version}.tgz"

    tar -xzf yaml-${yaml_version}.tgz
    mv yaml-${yaml_version} yaml
    rm -f package.xml
    rm -f yaml-${yaml_version}.tgz
    cd yaml
    ${php_path}/bin/phpize
    ./configure --with-php-config=${php_path}/bin/php-config
    make
    if [ "$?" != "0" ]; then
        rm -rf ${php_path}/src/ext/yaml
        error "PHP-${version} yaml compilation failed"
    fi
    make install
    if [ "$?" != "0" ]; then
        rm -rf ${php_path}/src/ext/yaml
        error "PHP-${version} yaml installation failed"
    fi

    sed -i '/;panel/a\extension=yaml' ${php_path}/etc/php.ini

    # 重载PHP
    reload_php ${version}
    echo -e $HR
    echo "PHP-${version} yaml installation successful"
}

Uninstall() {
    # 检查是否已经安装
    is_install=$(cat ${php_path}/etc/php.ini | grep '^extension=yaml$')
    if [ "${is_install}" == "" ]; then
        error "PHP-${version} yaml not installed"
    fi

    sed -i '/extension=yaml/d' ${php_path}/etc/php.ini

    # 重载PHP
    reload_php ${version}
    echo -e $HR
    echo "PHP-${version} yaml uninstall successful"
}

if [ "$action" == 'install' ]; then
    Install
fi
if [ "$action" == 'uninstall' ]; then
    Uninstall
fi
