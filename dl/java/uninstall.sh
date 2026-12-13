#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

slug=${1}
java_path="${setup_path}/server/java/${slug}"

rm -rf ${java_path}
rm -f /usr/local/bin/java${slug}
rm -f /usr/local/bin/javac${slug}

if [ -L /usr/local/bin/java ]; then
    link_path=$(readlink /usr/local/bin/java)
    [ "${link_path}" == "${java_path}/bin/java" ] && rm -f /usr/local/bin/java
fi
if [ -L /usr/local/bin/javac ]; then
    link_path=$(readlink /usr/local/bin/javac)
    [ "${link_path}" == "${java_path}/bin/javac" ] && rm -f /usr/local/bin/javac
fi

echo -e $HR
echo "Uninstall successful"
echo -e $HR
