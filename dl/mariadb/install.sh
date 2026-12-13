#!/bin/bash

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

dl "/tmp" "/mysql/main.sh"
bash /tmp/main.sh install mariadb "$1" "$2"
rm -f /tmp/main.sh
