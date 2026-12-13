#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

grafana_path="${setup_path}/server/grafana"

systemctl stop grafana
systemctl disable grafana

rm -f /usr/local/bin/grafana
rm -rf ${grafana_path}
rm -f /etc/systemd/system/grafana.service
systemctl daemon-reload

acepanel app remove grafana
echo -e $HR
echo "Grafana uninstall successful"
echo -e $HR
