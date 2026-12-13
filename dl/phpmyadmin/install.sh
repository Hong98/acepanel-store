#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

channel=${1}
version=${2}
phpmyadmin_path="${setup_path}/server/phpmyadmin"
random_dir="$(cat /dev/urandom | head -n 16 | sha256sum | head -c 10)"
webserver=$(acepanel setting get webserver)

# 准备安装目录
rm -rf ${phpmyadmin_path}
mkdir -p ${phpmyadmin_path}
cd ${phpmyadmin_path}

dl "${phpmyadmin_path}" "/phpmyadmin/phpMyAdmin-${version}-all-languages.zip"

unzip -o phpMyAdmin-${version}-all-languages.zip
mv phpMyAdmin-${version}-all-languages phpmyadmin_${random_dir}

# 写入 phpMyAdmin 配置文件（允许登录面板中添加的任意 MySQL 服务器）
blowfish_secret="$(cat /dev/urandom | head -n 16 | sha256sum | head -c 32)"
cat >${phpmyadmin_path}/phpmyadmin_${random_dir}/config.inc.php <<EOF
<?php
declare(strict_types=1);
\$cfg['blowfish_secret'] = '${blowfish_secret}';
\$cfg['AllowArbitraryServer'] = true;
EOF

chown -R www:www ${phpmyadmin_path}
chmod -R 755 ${phpmyadmin_path}
rm -rf phpMyAdmin-${version}-all-languages.zip

# 判断PHP版本
php_version=""
if [ -d "${setup_path}/server/php/74" ]; then
    php_version="74"
fi
if [ -d "${setup_path}/server/php/80" ]; then
    php_version="80"
fi
if [ -d "${setup_path}/server/php/81" ]; then
    php_version="81"
fi
if [ -d "${setup_path}/server/php/82" ]; then
    php_version="82"
fi
if [ -d "${setup_path}/server/php/83" ]; then
    php_version="83"
fi
if [ -d "${setup_path}/server/php/84" ]; then
    php_version="84"
fi
if [ -d "${setup_path}/server/php/85" ]; then
    php_version="85"
fi

if [ "${php_version}" == "" ]; then
    rm -rf ${phpmyadmin_path}
    error "PHP not installed"
fi

# 写入 phpMyAdmin 配置文件
mkdir -p ${setup_path}/sites/phpmyadmin/config
mkdir -p ${setup_path}/sites/phpmyadmin/log
# 清掉其它 Web 服务器留下的配置，主配置通配 include 会把它们一起吃进去导致启动失败
rm -f ${setup_path}/sites/phpmyadmin/config/*.conf

if [ "${webserver}" == "nginx" ]; then
    cat >${setup_path}/sites/phpmyadmin/config/nginx.conf <<EOF
server
{
    listen 888;
    server_name phpmyadmin;
    index index.php;
    root ${setup_path}/server/phpmyadmin;

    location ~ \.php$ {
        try_files \$uri =404;
        fastcgi_pass unix:/tmp/php-cgi-${php_version}.sock;
        fastcgi_index index.php;
        include fastcgi.conf;
        include pathinfo.conf;
    }

    access_log ${setup_path}/sites/phpmyadmin/log/phpmyadmin.log;
    error_log ${setup_path}/sites/phpmyadmin/log/phpmyadmin.log;
}
EOF
elif [ "${webserver}" == "apache" ]; then
    cat >${setup_path}/sites/phpmyadmin/config/apache.conf <<EOF
<VirtualHost *:888>
    DocumentRoot ${setup_path}/server/phpmyadmin
    ErrorLog ${setup_path}/sites/phpmyadmin/log/phpmyadmin.log
    CustomLog ${setup_path}/sites/phpmyadmin/log/phpmyadmin.log combined
    <Directory "${setup_path}/server/phpmyadmin">
        Options Indexes FollowSymLinks
        AllowOverride All
        Require all granted
    </Directory>
    <FilesMatch \.php$>
        SetHandler "proxy:unix:/tmp/php-cgi-${php_version}.sock|fcgi://localhost/"
    </FilesMatch>
</VirtualHost>
EOF
elif [ "${webserver}" == "openlitespeed" ]; then
    # 监听记录与 vhconf，站点注册与监听器由面板重载时汇总生成
    cat >${setup_path}/sites/phpmyadmin/config/openlitespeed.listen.conf <<EOF
listen                   888
domain                   *
EOF
    cat >${setup_path}/sites/phpmyadmin/config/openlitespeed.conf <<EOF
docRoot                  ${setup_path}/server/phpmyadmin

index {
  useServer              0
  indexFiles             index.php
  autoIndex              0
}

errorlog ${setup_path}/sites/phpmyadmin/log/phpmyadmin.log {
  useServer              0
  logLevel               WARN
  rollingSize            10M
}

accesslog ${setup_path}/sites/phpmyadmin/log/phpmyadmin.log {
  useServer              0
  rollingSize            10M
  keepDays               30
}

scripthandler {
  include                ${setup_path}/server/openlitespeed/conf/panel/php/${php_version}.conf
}
EOF
elif [ "${webserver}" == "caddy" ]; then
    cat >${setup_path}/sites/phpmyadmin/config/caddy.conf <<EOF
:888 {
	root * ${setup_path}/server/phpmyadmin
	log {
		output file ${setup_path}/sites/phpmyadmin/log/phpmyadmin.log
	}
	php_fastcgi unix//tmp/php-cgi-${php_version}.sock
	file_server {
		index index.php
	}
}
EOF
fi

# 设置文件权限
chown -R root:root ${setup_path}/sites/phpmyadmin/config
chmod 644 ${setup_path}/sites/phpmyadmin/config/*.conf
chmod -R 755 ${phpmyadmin_path}
chown -R www:www ${phpmyadmin_path}

# 放行端口
firewall_allow 888/tcp

acepanel app write phpmyadmin ${channel} ${version}

acepanel webserver reload

echo -e $HR
echo "Installation successful"
echo -e $HR
