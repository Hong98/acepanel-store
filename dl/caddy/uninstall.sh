#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

systemctl stop caddy
systemctl disable caddy
rm -f /etc/systemd/system/caddy.service
systemctl daemon-reload
rm -rf ${setup_path}/server/caddy
rm -f /etc/sysctl.d/99-acepanel-caddy.conf

acepanel app remove caddy
acepanel setting remove webserver

echo -e $HR
echo "Uninstallation successful"
echo -e $HR
