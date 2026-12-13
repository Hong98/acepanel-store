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

# 预检查，手动停止的不算异常，更新后保持停止；OLS 走 LSAPI 时 php-fpm 被面板停用并禁用，跳过检查
if systemctl is-enabled --quiet php-fpm-${slug}; then
    check_service php-fpm-${slug} && running=true || running=false
else
    systemctl is-active --quiet php-fpm-${slug} && running=true || running=false
fi

# 7.4 ~ 8.2 改用系统时区库，缺少 tzdata 时 PHP 无法识别任何时区
if [[ ${slug} -le "82" ]] && [ ! -f /usr/share/zoneinfo/zone.tab ]; then
    if [ ${OS} == "rhel" ]; then
        dnf install tzdata -y
    else
        apt-get update && apt-get install tzdata -y
    fi
    if [ ! -f /usr/share/zoneinfo/zone.tab ]; then
        error "Failed to install tzdata"
    fi
fi

# 准备安装目录
cd ${php_path}
rm -rf src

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

# 停止已有服务
systemctl stop php-fpm-${slug}

make install
if [ ! -f "${php_path}/bin/php" ]; then
    error "PHP-${slug} installation failed"
fi

# 启动php，手动停止或 LSAPI 模式下 php-fpm 保持停止，由 reload_php 让 lsphp 换上新版本
if [ "${running}" == "true" ]; then
    systemctl start php-fpm-${slug}
    if [ "$?" != "0" ]; then
        error "PHP-${slug} startup failed"
    fi
fi
reload_php ${slug}

echo -e $HR
echo "Upgrade successful"
echo -e $HR
