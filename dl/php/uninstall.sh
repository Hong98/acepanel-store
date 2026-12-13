#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

slug=${1}
php_path="${setup_path}/server/php/${slug}"

systemctl stop php-fpm-${slug}
systemctl disable php-fpm-${slug}
rm -rf /lib/systemd/system/php-fpm-${slug}.service
systemctl daemon-reload

rm -rf ${php_path}
rm -f /usr/local/bin/php${slug}
rm -f /usr/local/bin/php-${slug}
if [ -L /usr/local/bin/php ]; then
    link_path=$(readlink /usr/local/bin/php)
    [ "${link_path}" == "${php_path}/bin/php" ] && rm -f /usr/local/bin/php
fi
if [ -L /usr/local/bin/phpize ]; then
    link_path=$(readlink /usr/local/bin/phpize)
    [ "${link_path}" == "${php_path}/bin/phpize" ] && rm -f /usr/local/bin/phpize
fi
if [ -L /usr/local/bin/pear ]; then
    link_path=$(readlink /usr/local/bin/pear)
    [ "${link_path}" == "${php_path}/bin/pear" ] && rm -f /usr/local/bin/pear
fi
if [ -L /usr/local/bin/pecl ]; then
    link_path=$(readlink /usr/local/bin/pecl)
    [ "${link_path}" == "${php_path}/bin/pecl" ] && rm -f /usr/local/bin/pecl
fi

echo -e $HR
echo "Uninstall successful"
echo -e $HR
