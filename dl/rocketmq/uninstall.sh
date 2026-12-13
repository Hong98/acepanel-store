#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

systemctl stop rocketmq-broker
systemctl stop rocketmq-namesrv
systemctl disable rocketmq-broker
systemctl disable rocketmq-namesrv
rm -rf /etc/systemd/system/rocketmq-broker.service
rm -rf /etc/systemd/system/rocketmq-namesrv.service
systemctl daemon-reload
rm -rf ${setup_path}/server/rocketmq

acepanel app remove rocketmq

echo -e $HR
echo "Uninstall successful"
echo -e $HR
