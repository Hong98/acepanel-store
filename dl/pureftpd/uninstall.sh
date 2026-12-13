#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

systemctl stop pure-ftpd
systemctl disable pure-ftpd
rm -f /etc/systemd/system/pure-ftpd.service
systemctl daemon-reload
pkill -9 pure-ftpd
rm -rf ${setup_path}/server/pure-ftpd
rm -f /usr/local/bin/pure-pw

acepanel app remove pureftpd

echo -e $HR
echo "Uninstall successful"
echo -e $HR
