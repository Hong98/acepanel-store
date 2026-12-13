#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

channel=${1}
version=${2}
memcached_path="${setup_path}/server/memcached"

# 预检查，手动停止的不算异常，更新后保持停止
check_service memcached && running=true || running=false

rm -rf ${memcached_path}
mkdir -p ${memcached_path}
cd ${memcached_path}

# 下载源码
dl "${memcached_path}" "/memcached/memcached-${version}.tar.gz"

tar -zxvf memcached-${version}.tar.gz
rm -f memcached-${version}.tar.gz
mv memcached-${version} src
cd src
chmod +x configure

# 自定义编译参数
run_custom_pre memcached
eval "custom_args=($(get_custom_args memcached))"

./configure --prefix=${memcached_path} --enable-tls --enable-sasl --enable-sasl-pwdb --enable-64bit "${custom_args[@]}"
if [ "$?" != "0" ]; then
    rm -rf ${memcached_path}
    error "Configuration failed"
fi

make -j${CORES}
if [ "$?" != "0" ]; then
    rm -rf ${memcached_path}
    error "Compilation failed"
fi

# 停止已有服务
systemctl stop memcached

make install
if [ ! -f "${memcached_path}/bin/memcached" ]; then
    rm -rf ${memcached_path}
    error "Installation failed"
fi

chown -R memcached:memcached ${memcached_path}
chmod -R 700 ${memcached_path}

systemctl daemon-reload
if [ "${running}" == "true" ]; then
    systemctl start memcached
fi

acepanel app write memcached ${channel} ${version}

echo -e $HR
echo "Upgrade successful"
echo -e $HR
