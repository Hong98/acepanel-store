#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

pgadmin_path="${setup_path}/server/pgadmin"

systemctl stop pgadmin
systemctl disable pgadmin

rm -f /etc/systemd/system/pgadmin.service
systemctl daemon-reload

rm -rf ${pgadmin_path}
rm -rf /etc/pgadmin

acepanel app remove pgadmin

echo -e $HR
echo "pgAdmin uninstall successful"
echo -e $HR
