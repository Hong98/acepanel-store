#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

systemctl stop docker
systemctl disable docker

if [ ${OS} == "rhel" ]; then
    dnf remove -y docker* containerd.io podman* runc
elif [ ${OS} == "debian" ] || [ ${OS} == "ubuntu" ]; then
    apt-get remove -y docker* containerd.io podman* runc
    apt-get autoremove -y
else
    error "Unsupported operating system"
fi

acepanel app remove docker

echo -e $HR
echo "Uninstall successful"
echo -e $HR
