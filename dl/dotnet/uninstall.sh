#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

slug=${1}
dotnet_path="${setup_path}/server/dotnet/${slug}"

rm -rf ${dotnet_path}
rm -f /usr/local/bin/dotnet${slug}

if [ -L /usr/local/bin/dotnet ]; then
    link_path=$(readlink /usr/local/bin/dotnet)
    [ "${link_path}" == "${dotnet_path}/dotnet" ] && rm -f /usr/local/bin/dotnet
fi

echo -e $HR
echo "Uninstall successful"
echo -e $HR
