#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

systemctl stop memcached
systemctl disable memcached
rm -rf /etc/systemd/system/memcached.service
systemctl daemon-reload
rm -rf ${setup_path}/server/memcached

acepanel app remove memcached

echo -e $HR
echo "Uninstall successful"
echo -e $HR
