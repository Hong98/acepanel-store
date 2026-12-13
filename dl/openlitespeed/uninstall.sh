#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

systemctl stop openlitespeed
systemctl disable openlitespeed
rm -f /etc/systemd/system/openlitespeed.service
systemctl daemon-reload
rm -rf ${setup_path}/server/openlitespeed
rm -rf /tmp/lshttpd
rm -f /usr/local/bin/lswsctrl

acepanel app remove openlitespeed
acepanel setting remove webserver

echo -e $HR
echo "Uninstallation successful"
echo -e $HR
