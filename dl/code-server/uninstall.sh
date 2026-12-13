#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

code_server_path="${setup_path}/server/code-server"

systemctl stop code-server
systemctl disable code-server

rm -f /usr/local/bin/code-server
rm -rf ${code_server_path}
rm -f /etc/systemd/system/code-server.service
systemctl daemon-reload

acepanel app remove codeserver
echo -e $HR
echo "Uninstall successful"
echo -e $HR
