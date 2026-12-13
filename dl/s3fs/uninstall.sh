#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

if [ ${OS} == "rhel" ]; then
    dnf remove -y s3fs-fuse
elif [ ${OS} == "debian" ] || [ ${OS} == "ubuntu" ]; then
    apt-get purge -y s3fs
else
    error "Unsupported operating system"
fi

rm -f /usr/local/bin/s3fs
rm -f /usr/local/share/man/man1/s3fs.1

acepanel app remove s3fs
