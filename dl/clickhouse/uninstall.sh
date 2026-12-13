#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

systemctl stop clickhouse-server
systemctl disable clickhouse-server
rm -rf /etc/systemd/system/clickhouse-server.service
systemctl daemon-reload
rm -rf ${setup_path}/server/clickhouse
rm -f /usr/local/bin/clickhouse /usr/local/bin/clickhouse-server /usr/local/bin/clickhouse-client

acepanel app remove clickhouse

echo -e $HR
echo "Uninstall successful"
echo -e $HR
