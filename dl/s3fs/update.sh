#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

channel=${1}
version=${2}

cd /tmp
rm -rf s3fs-fuse-${version}
dl "/tmp" "/s3fs/s3fs-fuse-${version}.zip"

unzip -o s3fs-fuse-${version}.zip
rm -f s3fs-fuse-${version}.zip
cd s3fs-fuse-${version}
./autogen.sh
# 自定义编译参数
run_custom_pre s3fs
eval "custom_args=($(get_custom_args s3fs))"

./configure --with-openssl "${custom_args[@]}"

make "-j${j}"
if [ "$?" != "0" ]; then
    rm -rf /tmp/s3fs-fuse-${version}
    error "Compilation failed"
fi

make install
if [ "$?" != "0" ]; then
    rm -rf /tmp/s3fs-fuse-${version}
    error "Installation failed"
fi

rm -rf /tmp/s3fs-fuse-${version}

acepanel app write s3fs ${channel} ${version}
