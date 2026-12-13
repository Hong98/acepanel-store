#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

channel=${1}
version=${2}
compose_version="5.8.0"

if [ ${OS} == "rhel" ]; then
    dnf makecache -y
    dnf update podman podman-compose podman-docker -y
elif [ ${OS} == "debian" ] || [ ${OS} == "ubuntu" ]; then
    apt-get update
    apt-get upgrade podman podman-compose podman-docker containers-storage -y
else
    error "Unsupported operating system"
fi

systemctl restart podman

# 需要安装 docker-compose，podman-compose 缺很多功能
cd /tmp
dl "/tmp" "/podman/docker-compose-${compose_version}-linux-${ARCH}.7z"

7z x docker-compose-${compose_version}-linux-${ARCH}.7z
rm -f docker-compose-${compose_version}-linux-${ARCH}.7z
mv -f docker-compose-linux-${ARCH} /usr/local/bin/docker-compose
chmod +x /usr/local/bin/docker-compose

acepanel app write podman ${channel} ${version}

echo -e ${HR}
echo "Upgrade successful"
echo -e ${HR}
