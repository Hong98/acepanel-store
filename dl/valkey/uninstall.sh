#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

systemctl stop valkey
systemctl disable valkey
rm -rf /etc/systemd/system/valkey.service
systemctl daemon-reload
pkill -9 valkey
rm -rf ${setup_path}/server/valkey

rm -rf /usr/local/bin/valkey-*
rm -rf /usr/local/bin/redis-*

acepanel app remove valkey
acepanel database delete-server --name=local_valkey

echo -e $HR
echo "Uninstall successful"
echo -e $HR
