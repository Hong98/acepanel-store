#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

fail2ban-client unban --all
fail2ban-client stop
systemctl stop fail2ban
systemctl disable fail2ban

if [ ${OS} == "rhel" ]; then
    dnf remove -y fail2ban
elif [ ${OS} == "debian" ] || [ ${OS} == "ubuntu" ]; then
    apt-get purge -y fail2ban
else
    error "Unsupported operating system"
fi

rm -rf /etc/fail2ban

acepanel app remove fail2ban
