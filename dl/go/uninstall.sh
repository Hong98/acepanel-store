#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

slug=${1}
go_path="${setup_path}/server/go/${slug}"

rm -rf ${go_path}
rm -f /usr/local/bin/go${slug}
rm -f /usr/local/bin/gofmt${slug}

if [ -L /usr/local/bin/go ]; then
    link_path=$(readlink /usr/local/bin/go)
    [ "${link_path}" == "${go_path}/bin/go" ] && rm -f /usr/local/bin/go
fi
if [ -L /usr/local/bin/gofmt ]; then
    link_path=$(readlink /usr/local/bin/gofmt)
    [ "${link_path}" == "${go_path}/bin/gofmt" ] && rm -f /usr/local/bin/gofmt
fi

echo -e $HR
echo "Uninstall successful"
echo -e $HR
