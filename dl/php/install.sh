#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

slug=${1}
version=${2}
php_path="${setup_path}/server/php/${slug}"
j=$(calculate_j)

# 安装依赖
if [ ${OS} == "rhel" ]; then
    dnf makecache -y
    dnf groupinstall "Development Tools" -y
    dnf install autoconf glibc-headers gdbm-devel gd gd-devel re2c systemd-devel perl oniguruma-devel libsodium-devel libxml2-devel sqlite-devel libzip-devel bzip2-devel xz-devel libpng-devel libjpeg-devel libwebp-devel libavif-devel freetype-devel gmp-devel openssl-devel readline-devel libxslt-devel libcurl-devel pkgconfig libedit-devel zlib-devel pcre2-devel crontabs libicu libicu-devel c-ares bison tzdata -y
elif [ ${OS} == "debian" ] || [ ${OS} == "ubuntu" ]; then
    apt-get update
    # Debian 13+ 及 Ubuntu 25+ 需要单独安装 systemd-dev，旧版系统不能安装否则会出现严重问题
    if { [ ${OS} == "debian" ] && [ ${VERSION} -ge 13 ]; } || { [ ${OS} == "ubuntu" ] && [ ${VERSION} -ge 25 ]; }; then
        apt-get install systemd-dev -y
    fi
    apt-get install build-essential autoconf libc6-dev libgdbm-dev libgd-tools libgd-dev re2c libsystemd-dev perl libonig-dev libsodium-dev libxml2-dev libsqlite3-dev libzip-dev libbz2-dev liblzma-dev libpng-dev libjpeg-dev libwebp-dev libavif-dev libfreetype6-dev libgmp-dev libssl-dev libreadline-dev libxslt1-dev libcurl4-openssl-dev pkg-config libedit-dev zlib1g-dev libpcre2-dev cron libicu-dev libc-ares2 libc-ares-dev bison tzdata -y
else
    error "Unsupported operating system"
fi
if [ "$?" != "0" ]; then
    error "Failed to install dependencies"
fi

# 准备安装目录
rm -rf ${php_path}
mkdir -p ${php_path}
cd ${php_path}

# 下载源码
dl "${php_path}" "/php/php-${version}.tar.xz"

tar -Jxvf php-${version}.tar.xz
rm -f php-${version}.tar.xz
mv php-* src

# 自定义编译参数
run_custom_pre php${slug}
eval "custom_args=($(get_custom_args php${slug}))"

# 配置
cd src
chmod +x buildconf
chmod +x configure
chmod +x build/shtool
chmod +x build/config-stubs
chmod +x build/*.sh

# 7.4 ~ 8.2 补丁，取自 Remi 的 RPM 仓库（git.remirepo.net/cgit/rpms/scl-php<slug>/php.git），按其 spec 顺序应用
# gcc14 / proto：gcc 14+ 默认更严格、gcc 15 默认 C23 下编译；icu：ICU 74+ 下编译 intl；bash53：bash 5.3 下 configure 路径展开出错
# systzdata：改用系统时区库（自带的已过时）；openssl3：OpenSSL 3 支持
case ${slug} in
74) patches="php-7.4.33-gcc14.patch php-7.4.33-icu.patch php-7.4.33-proto.patch php-7.4.33-bash53.patch php-7.3.3-systzdata-v19.patch php-7.4.26-openssl3.patch" ;;
80) patches="php-8.0.30-icu.patch php-8.0.30-proto.patch php-7.4.33-bash53.patch php-8.0.10-systzdata-v21.patch php-8.0.21-openssl3.patch" ;;
81) patches="php-7.4.33-bash53.patch php-8.1.0-systzdata-v24.patch" ;;
82) patches="php-7.4.33-bash53.patch php-8.2.23-systzdata-v24.patch" ;;
*) patches="" ;;
esac
for patch_file in ${patches}; do
    dl "${php_path}/src" "/php/patches/${patch_file}"
    patch -p1 <${patch_file}
    if [ "$?" != "0" ]; then
        error "Failed to apply ${patch_file}"
    fi
done

# 个别系统可能没有libavif
WITH_AVIF=""
if pkg-config --exists libavif; then
    WITH_AVIF="--with-avif"
fi

# EOL 快照包没有附带 configure；打过补丁的官方包也要重新生成，补丁会改 config.m4
if [ ! -f "configure" ] || [ -n "${patches}" ]; then
    ./buildconf --force
fi

# 8.5 原生支持 OPcache
WITH_OPCACHE="--enable-opcache"
[[ ${slug} -ge "85" ]] && WITH_OPCACHE=""

# 7.4 ~ 8.2 打了 systzdata 补丁，改用系统时区库
WITH_TZDATA=""
[[ ${slug} -le "82" ]] && WITH_TZDATA="--with-system-tzdata"

# 配置
if [ ${slug} -ge "81" ]; then
    ./configure --prefix=${php_path} --with-config-file-path=${php_path}/etc --enable-fpm --with-fpm-user=www --with-fpm-group=www --with-fpm-systemd --enable-litespeed --enable-mysqlnd --with-mysqli=mysqlnd --with-pdo-mysql=mysqlnd --with-freetype --with-jpeg --with-zlib --enable-xml --disable-rpath --enable-bcmath --enable-shmop --with-curl --enable-mbregex --enable-mbstring --enable-pcntl --enable-ftp --enable-gd --with-openssl --with-mhash --enable-pcntl --enable-sockets --enable-soap --disable-fileinfo ${WITH_OPCACHE} --with-sodium --with-webp ${WITH_AVIF} ${WITH_TZDATA} "${custom_args[@]}"
else
    ./configure --prefix=${php_path} --with-config-file-path=${php_path}/etc --enable-fpm --with-fpm-user=www --with-fpm-group=www --with-fpm-systemd --enable-litespeed --enable-mysqlnd --with-mysqli=mysqlnd --with-pdo-mysql=mysqlnd --with-freetype --with-jpeg --with-zlib --enable-xml --disable-rpath --enable-bcmath --enable-shmop --with-curl --enable-mbregex --enable-mbstring --enable-pcntl --enable-ftp --enable-gd --with-openssl --with-mhash --enable-pcntl --enable-sockets --enable-soap --disable-fileinfo ${WITH_OPCACHE} --with-sodium --with-webp ${WITH_TZDATA} "${custom_args[@]}"
fi

# RHEL 8 PHP 8.3+ 修复
# https://github.com/php/php-src/issues/12774
if [ ${OS} == "rhel" ] && [ $(rpm -E %{rhel}) == "8" ] && [ ${slug} -ge "83" ]; then
    sed -i 's|^CC = cc|CC = cc -fPIE -pie|g' Makefile
    sed -i 's|^BUILD_CC = cc|BUILD_CC = cc -fPIE -pie|g' Makefile
fi

# 编译安装
make "-j${j}"
if [ "$?" != "0" ]; then
    error "Compilation failed"
fi

make install
if [ ! -f "${php_path}/bin/php" ]; then
    rm -rf ${php_path}
    error "PHP-${slug} installation failed"
fi

# 创建php配置
mkdir -p ${php_path}/etc
\cp php.ini-production ${php_path}/etc/php.ini
chmod 644 ${php_path}/etc/php.ini

# 写入拓展标记位
echo "" >>${php_path}/etc/php.ini
echo ";The following panel flags are not allowed to be deleted, otherwise PHP extensions cannot be installed!" >>${php_path}/etc/php.ini
echo ";panel" >>${php_path}/etc/php.ini

# 8.5 起 OPcache 内置，面板不再提供模块安装，默认参数在这里写入
if [[ ${slug} -ge "85" ]]; then
    cat >>${php_path}/etc/php.ini <<EOF
opcache.enable = 1
opcache.enable_cli=1
opcache.memory_consumption=128
opcache.interned_strings_buffer=32
opcache.max_accelerated_files=100000
opcache.revalidate_freq=3
opcache.jit_buffer_size=128m
opcache.jit=tracing
EOF
fi

# 安装 zip 拓展
cd ${php_path}/src/ext/zip
${php_path}/bin/phpize
./configure --with-php-config=${php_path}/bin/php-config
make "-j${j}"
if [ "$?" != "0" ]; then
    error "zip extension compilation failed"
fi

make install
if [ "$?" != "0" ]; then
    rm -rf ${php_path}
    error "PHP-${slug} zip extension installation failed"
fi

echo "extension=zip" >>${php_path}/etc/php.ini
cd ${php_path}/src

# 设置软链接
ln -sf ${php_path}/bin/php /usr/local/bin/php${slug}
ln -sf ${php_path}/bin/php /usr/local/bin/php-${slug}
ln -sf ${php_path}/sbin/php-fpm /usr/local/bin/php-fpm-${slug}
[ ! -f /usr/local/bin/php ] && ln -sf ${php_path}/bin/php /usr/local/bin/php
[ ! -f /usr/local/bin/phpize ] && ln -sf ${php_path}/bin/phpize /usr/local/bin/phpize
[ ! -f /usr/local/bin/pear ] && ln -sf ${php_path}/bin/pear /usr/local/bin/pear
[ ! -f /usr/local/bin/pecl ] && ln -sf ${php_path}/bin/pecl /usr/local/bin/pecl

# 设置fpm
cat >${php_path}/etc/php-fpm.conf <<EOF
[global]
pid = ${php_path}/var/run/php-fpm.pid
error_log = ${php_path}/var/log/php-fpm.log
log_level = notice

[www]
listen = /tmp/php-cgi-${slug}.sock
listen.backlog = -1
listen.allowed_clients = 127.0.0.1
listen.owner = www
listen.group = www
listen.mode = 0666
user = www
group = www
pm = dynamic
pm.max_children = 30
pm.start_servers = 5
pm.min_spare_servers = 5
pm.max_spare_servers = 10
pm.status_path = /phpfpm_status/${slug}
request_terminate_timeout = 100
request_slowlog_timeout = 30
slowlog = var/log/slow.log
EOF
chmod 644 ${php_path}/etc/php-fpm.conf

# 设置PHP进程数
if [[ ${MEM} -gt 900 && ${MEM} -le 1900 ]]; then
    sed -i "s#pm.max_children.*#pm.max_children = 50#" ${php_path}/etc/php-fpm.conf
    sed -i "s#pm.start_servers.*#pm.start_servers = 5#" ${php_path}/etc/php-fpm.conf
    sed -i "s#pm.min_spare_servers.*#pm.min_spare_servers = 5#" ${php_path}/etc/php-fpm.conf
    sed -i "s#pm.max_spare_servers.*#pm.max_spare_servers = 10#" ${php_path}/etc/php-fpm.conf
elif [[ ${MEM} -gt 1900 && ${MEM} -le 3900 ]]; then
    sed -i "s#pm.max_children.*#pm.max_children = 80#" ${php_path}/etc/php-fpm.conf
    sed -i "s#pm.start_servers.*#pm.start_servers = 5#" ${php_path}/etc/php-fpm.conf
    sed -i "s#pm.min_spare_servers.*#pm.min_spare_servers = 5#" ${php_path}/etc/php-fpm.conf
    sed -i "s#pm.max_spare_servers.*#pm.max_spare_servers = 20#" ${php_path}/etc/php-fpm.conf
elif [[ ${MEM} -gt 3900 && ${MEM} -le 7900 ]]; then
    sed -i "s#pm.max_children.*#pm.max_children = 150#" ${php_path}/etc/php-fpm.conf
    sed -i "s#pm.start_servers.*#pm.start_servers = 10#" ${php_path}/etc/php-fpm.conf
    sed -i "s#pm.min_spare_servers.*#pm.min_spare_servers = 10#" ${php_path}/etc/php-fpm.conf
    sed -i "s#pm.max_spare_servers.*#pm.max_spare_servers = 30#" ${php_path}/etc/php-fpm.conf
elif [[ ${MEM} -gt 7900 && ${MEM} -le 15900 ]]; then
    sed -i "s#pm.max_children.*#pm.max_children = 200#" ${php_path}/etc/php-fpm.conf
    sed -i "s#pm.start_servers.*#pm.start_servers = 15#" ${php_path}/etc/php-fpm.conf
    sed -i "s#pm.min_spare_servers.*#pm.min_spare_servers = 15#" ${php_path}/etc/php-fpm.conf
    sed -i "s#pm.max_spare_servers.*#pm.max_spare_servers = 30#" ${php_path}/etc/php-fpm.conf
elif [[ ${MEM} -gt 15900 ]]; then
    sed -i "s#pm.max_children.*#pm.max_children = 300#" ${php_path}/etc/php-fpm.conf
    sed -i "s#pm.start_servers.*#pm.start_servers = 20#" ${php_path}/etc/php-fpm.conf
    sed -i "s#pm.min_spare_servers.*#pm.min_spare_servers = 20#" ${php_path}/etc/php-fpm.conf
    sed -i "s#pm.max_spare_servers.*#pm.max_spare_servers = 50#" ${php_path}/etc/php-fpm.conf
fi
sed -i "s#listen.backlog.*#listen.backlog = 8192#" ${php_path}/etc/php-fpm.conf
# 最大上传限制100M
sed -i 's/post_max_size =.*/post_max_size = 100M/g' ${php_path}/etc/php.ini
sed -i 's/upload_max_filesize =.*/upload_max_filesize = 100M/g' ${php_path}/etc/php.ini
sed -i 's/short_open_tag =.*/short_open_tag = On/g' ${php_path}/etc/php.ini
sed -i 's/;cgi.fix_pathinfo=.*/cgi.fix_pathinfo=1/g' ${php_path}/etc/php.ini
# 最大运行时间
sed -i 's/max_execution_time =.*/max_execution_time = 300/g' ${php_path}/etc/php.ini
sed -i 's/;sendmail_path =.*/sendmail_path = \/usr\/sbin\/sendmail -t -i/g' ${php_path}/etc/php.ini
# 禁用函数
sed -i 's/disable_functions =.*/disable_functions = passthru,exec,system,putenv,chroot,chgrp,chown,shell_exec,popen,proc_open,pcntl_exec,ini_alter,ini_restore,dl,openlog,syslog,readlink,symlink,popepassthru,pcntl_alarm,pcntl_fork,pcntl_waitpid,pcntl_wait,pcntl_wifexited,pcntl_wifstopped,pcntl_wifsignaled,pcntl_wifcontinued,pcntl_wexitstatus,pcntl_wtermsig,pcntl_wstopsig,pcntl_signal,pcntl_signal_dispatch,pcntl_get_last_error,pcntl_strerror,pcntl_sigprocmask,pcntl_sigwaitinfo,pcntl_sigtimedwait,pcntl_exec,pcntl_getpriority,pcntl_setpriority,imap_open,apache_setenv/g' ${php_path}/etc/php.ini
sed -i 's/display_errors = Off/display_errors = On/g' ${php_path}/etc/php.ini
sed -i 's/error_reporting =.*/error_reporting = E_ALL \& \~E_NOTICE/g' ${php_path}/etc/php.ini

# 设置SSL根证书
#sed -i "s#;openssl.cafile=#openssl.cafile=/etc/pki/tls/certs/ca-bundle.crt#" ${php_path}/etc/php.ini
#sed -i "s#;curl.cainfo =#curl.cainfo = /etc/pki/tls/certs/ca-bundle.crt#" ${php_path}/etc/php.ini

# 关闭php外显
sed -i 's/expose_php = On/expose_php = Off/g' ${php_path}/etc/php.ini

# 添加php-fpm到服务
\cp ${php_path}/src/sapi/fpm/php-fpm.service /lib/systemd/system/php-fpm-${slug}.service
sed -i "/PrivateTmp/d" /lib/systemd/system/php-fpm-${slug}.service
systemctl daemon-reload

# 启动php
systemctl enable --now php-fpm-${slug}
if [ "$?" != "0" ]; then
    error "PHP-${slug} startup failed"
fi

echo -e $HR
echo "Installation successful"
echo -e $HR
