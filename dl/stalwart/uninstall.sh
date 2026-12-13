#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

stalwart_path="${setup_path}/server/stalwart"

systemctl stop stalwart
systemctl disable stalwart

rm -rf ${stalwart_path}
rm -f /etc/systemd/system/stalwart.service
systemctl daemon-reload
userdel stalwart 2>/dev/null

acepanel app remove stalwart
echo -e $HR
echo "Stalwart uninstall successful, all mail data has been removed"
echo -e $HR
