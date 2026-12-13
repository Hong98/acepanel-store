#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

action=${1}

Install() {
    rm -f /usr/local/bin/composer
    dl "/usr/local/bin" "/php/composer.phar" "composer"
    chmod +x /usr/local/bin/composer

    # 调整禁用函数放开 Composer
    for php_path in ${setup_path}/server/php/*; do
        ini="${php_path}/etc/php.ini"
        if grep -qsE '^\s*disable_functions\s*=.*\b(putenv|proc_open)\b' "${ini}"; then
            sed -i -E '/^\s*disable_functions\s*=/{s/\b(putenv|proc_open)\b//g;s/,(\s*,)+/,/g;s/=\s*,/= /;s/,\s*$//}' "${ini}"
            reload_php ${php_path##*/}
            echo "PHP-${php_path##*/}: putenv and proc_open removed from disable_functions"
        fi
    done

    echo -e $HR
    echo "Composer installation successful"
}

Uninstall() {
    if [ ! -f "/usr/local/bin/composer" ]; then
        error "Composer not installed"
    fi

    rm -f /usr/local/bin/composer

    echo -e $HR
    echo "Composer uninstall successful"
}

if [ "$action" == 'install' ]; then
    Install
fi
if [ "$action" == 'uninstall' ]; then
    Uninstall
fi
