#!/bin/bash

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

systemctl stop nginx
systemctl disable nginx
rm -rf /etc/systemd/system/nginx.service
systemctl daemon-reload
pkill -9 nginx
rm -rf ${setup_path}/server/nginx
rm -rf /usr/local/bin/nginx

acepanel app remove openresty
acepanel setting remove webserver

echo -e $HR
echo "Uninstall successful"
echo -e $HR
