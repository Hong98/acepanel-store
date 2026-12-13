#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

frp_path="${setup_path}/server/frp"

systemctl stop frps
systemctl stop frpc
systemctl disable frps
systemctl disable frpc

rm -rf ${frp_path}
rm -f /etc/systemd/system/frps.service
rm -f /etc/systemd/system/frpc.service
systemctl daemon-reload

acepanel app remove frp
echo -e $HR
echo "frp uninstall successful"
echo -e $HR
