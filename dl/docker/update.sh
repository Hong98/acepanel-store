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
    dnf makecache -y
    dnf update docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin -y
elif [ ${OS} == "debian" ] || [ ${OS} == "ubuntu" ]; then
    apt-get update
    apt-get upgrade docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin -y
else
    error "Unsupported operating system"
fi

if [ $? -ne 0 ]; then
    error "Upgrade failed"
fi

sleep 5 # 不等久一点的话可能会报错启动太快
systemctl restart docker

acepanel app write docker ${channel} ${version}

echo -e ${HR}
echo "Upgrade successful"
echo -e ${HR}
