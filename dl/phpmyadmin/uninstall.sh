#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

phpmyadmin_path="${setup_path}/server/phpmyadmin"

rm -rf ${setup_path}/sites/phpmyadmin
rm -rf ${phpmyadmin_path}
acepanel app remove phpmyadmin
acepanel webserver reload

echo -e $HR
echo "Uninstall successful"
echo -e $HR
