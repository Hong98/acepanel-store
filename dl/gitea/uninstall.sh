#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

gitea_path="${setup_path}/server/gitea"

systemctl stop gitea
systemctl disable gitea

rm -f /usr/local/bin/gitea
rm -rf ${gitea_path}
rm -f /etc/systemd/system/gitea.service
systemctl daemon-reload

acepanel app remove gitea
echo -e $HR
echo "gitea uninstall successful, database may need to be deleted manually"
echo -e $HR
