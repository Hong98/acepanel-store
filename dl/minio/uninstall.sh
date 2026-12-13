#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

minio_path="${setup_path}/server/minio"

systemctl stop minio
systemctl disable minio

rm -f /usr/local/bin/minio
rm -rf ${minio_path}
rm -f /etc/systemd/system/minio.service
systemctl daemon-reload

acepanel app remove minio
echo -e $HR
echo "minio uninstall successful"
echo -e $HR
