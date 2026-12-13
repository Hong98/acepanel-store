#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

systemctl stop podman-restart
systemctl stop podman.socket
systemctl stop podman
systemctl disable podman-restart
systemctl disable podman.socket
systemctl disable podman

[ -f /etc/containers/nodocker ] && rm -f /etc/containers/nodocker

if [ ${OS} == "rhel" ]; then
    dnf remove podman podman-compose podman-docker -y
elif [ ${OS} == "debian" ] || [ ${OS} == "ubuntu" ]; then
    apt-get remove podman podman-compose podman-docker containers-storage -y
else
    error "Unsupported operating system"
fi

acepanel app remove podman

echo -e $HR
echo "Uninstall successful"
echo -e $HR
