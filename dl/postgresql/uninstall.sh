#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

postgresql_path="${setup_path}/server/postgresql"

systemctl stop postgresql
systemctl disable postgresql
rm -rf /etc/systemd/system/postgresql.service
systemctl daemon-reload
pkill -9 postgresql
rm -rf ${postgresql_path}

userdel -r postgres
groupdel postgres

find /usr/local/bin/ -type l -lname "${postgresql_path}/bin/*" -exec rm {} \;

acepanel app remove postgresql
acepanel database delete-server --name=local_postgresql

echo -e $HR
echo "Uninstall successful"
echo -e $HR
