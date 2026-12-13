#!/bin/bash

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

mysql_path="${setup_path}/server/mysql"

systemctl stop mysqld
systemctl disable mysqld
rm -rf /etc/systemd/system/mysqld.service
systemctl daemon-reload
pkill -9 mysqld
rm -rf ${setup_path}/server/mysql

find /usr/local/bin/ -type l -lname "${mysql_path}/bin/*" -exec rm {} \;

userdel -r mysql
groupdel mysql

acepanel app remove mysql
acepanel app remove percona
acepanel app remove mariadb
acepanel database delete-server --name=local_mysql

echo -e $HR
echo "Uninstall successful"
echo -e $HR
