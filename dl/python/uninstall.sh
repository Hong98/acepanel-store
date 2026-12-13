#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

slug=${1}
python_path="${setup_path}/server/python/${slug}"

rm -rf ${python_path}
rm -f /usr/local/bin/python${slug}
rm -f /usr/local/bin/pip${slug}

if [ -L /usr/local/bin/python3 ]; then
    link_path=$(readlink /usr/local/bin/python3)
    [ "${link_path}" == "${python_path}/bin/python3" ] && rm -f /usr/local/bin/python3
fi
if [ -L /usr/local/bin/pip3 ]; then
    link_path=$(readlink /usr/local/bin/pip3)
    [ "${link_path}" == "${python_path}/bin/pip3" ] && rm -f /usr/local/bin/pip3
fi

echo -e $HR
echo "Uninstall successful"
echo -e $HR
