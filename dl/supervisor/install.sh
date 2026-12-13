#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

channel=${1}
version=${2}

if [ ${OS} == "rhel" ]; then
    dnf install -y supervisor
    sed -i 's#files = supervisord.d/\*.ini#files = supervisord.d/*.conf#g' /etc/supervisord.conf
    systemctl enable --now supervisord
elif [ ${OS} == "debian" ] || [ ${OS} == "ubuntu" ]; then
    apt-get install -y supervisor
    systemctl enable --now supervisor
else
    error "Unsupported operating system"
fi
if [ "$?" != "0" ]; then
    error "Installation failed"
fi

acepanel app write supervisor ${channel} ${version}
