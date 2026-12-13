#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

if [ ${OS} == "rhel" ]; then
    systemctl stop supervisord
    systemctl disable supervisord
    dnf remove -y supervisor
elif [ ${OS} == "debian" ] || [ ${OS} == "ubuntu" ]; then
    systemctl stop supervisor
    systemctl disable supervisor
    apt-get purge -y supervisor
else
    error "Unsupported operating system"
fi

acepanel app remove supervisor
