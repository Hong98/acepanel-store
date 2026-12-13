#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

systemctl stop rsync
systemctl disable rsync
rm -f /etc/systemd/system/rsyncd.service
systemctl daemon-reload

if [ ${OS} == "rhel" ]; then
    dnf remove -y rsync
elif [ ${OS} == "debian" ] || [ ${OS} == "ubuntu" ]; then
    apt-get purge -y rsync
else
    error "Unsupported operating system"
fi

# 删除配置
rm -rf /etc/rsyncd.conf
rm -rf /etc/rsyncd.d

acepanel app remove rsync
