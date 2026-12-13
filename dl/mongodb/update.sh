#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

channel=${1}
version=${2}
mongo_path="${setup_path}/server/mongodb"
tmp_path="/tmp/mongodb-update"
mongosh_version="2.14.2"

# 预检查，手动停止的不算异常，更新后保持停止
check_service mongod && running=true || running=false

# 架构判断
if [ ${ARCH} == "x86_64" ]; then
    arch_name="x86_64"
    mongosh_arch="x64"
elif [ ${ARCH} == "aarch64" ]; then
    arch_name="aarch64"
    mongosh_arch="arm64"
else
    error "Unsupported architecture"
fi

# 发行版判断
if [ ${OS} == "ubuntu" ]; then
    if [ ${VERSION} -ge 24 ]; then
        distro="ubuntu2404"
    else
        distro="ubuntu2204"
    fi
elif [ ${OS} == "debian" ]; then
    if [ ${VERSION} -ge 12 ]; then
        distro="debian12"
    else
        distro="debian12"
    fi
elif [ ${OS} == "rhel" ]; then
    if [ ${VERSION} -ge 9 ]; then
        distro="rhel93"
    else
        distro="rhel93"
    fi
else
    error "Unsupported operating system for MongoDB"
fi

# 版本系列（主.次）不同即为跨系列升级，需要处理 featureCompatibilityVersion
current_version=$(${mongo_path}/bin/mongod --version 2>/dev/null | sed -n 's/^db version v\([0-9.]*\).*/\1/p')
if [ -z "${current_version}" ]; then
    error "Failed to detect the current MongoDB version"
fi
current_series=$(echo ${current_version} | cut -d. -f1,2)
target_series=$(echo ${version} | cut -d. -f1,2)
series_num() {
    echo $((${1%%.*} * 1000 + ${1#*.}))
}
if [ $(series_num ${target_series}) -lt $(series_num ${current_series}) ]; then
    error "Downgrading from ${current_series} to ${target_series} is not supported"
fi
cross_series=false
if [ "${target_series}" != "${current_series}" ]; then
    cross_series=true
fi
# 跨系列升级前后都要连上实例读写 FCV，停止状态下无法进行
if [ "${cross_series}" == "true" ] && [ "${running}" != "true" ]; then
    error "Upgrading from ${current_series} to ${target_series} requires MongoDB to be running, please start it first"
fi

mongo_port=$(sed -n 's/^[[:space:]]*port:[[:space:]]*\([0-9]*\).*/\1/p' ${mongo_path}/mongod.conf | head -n 1)
mongo_port=${mongo_port:-27017}
mongosh_bin="${tmp_path}/mongosh/bin/mongosh"
mongo_eval() {
    ${mongosh_bin} --quiet "mongodb://127.0.0.1:${mongo_port}/admin" -u admin -p "${admin_password}" --authenticationDatabase admin --eval "$1"
}

# 先下载并解压到临时目录，全部就绪后才停服，失败时旧安装保持可用
rm -rf ${tmp_path}
mkdir -p ${tmp_path}
cd ${tmp_path}

mongo_file="mongodb-linux-${arch_name}-${distro}-${version}.tgz"
dl "${tmp_path}" "https://fastdl.mongodb.org/linux/${mongo_file}"
dl "${tmp_path}" "https://fastdl.mongodb.org/linux/${mongo_file}.sha256"
sha256sum -c ${mongo_file}.sha256
if [ "$?" != "0" ]; then
    error "MongoDB checksum verification failed"
fi
tar -xzf ${mongo_file}
mongo_extracted="${tmp_path}/mongodb-linux-${arch_name}-${distro}-${version}"
if [ ! -f "${mongo_extracted}/bin/mongod" ]; then
    error "MongoDB binary not found after extraction"
fi

# 服务端包不含 mongosh，旧版升级脚本会把它连同 bin 一起删掉，这里一并补装
mongosh_file="mongosh-${mongosh_version}-${mongosh_arch}.7z"
dl "${tmp_path}" "/mongodb/${mongosh_file}"
7z x ${mongosh_file}
if [ ! -f "${mongosh_bin}" ]; then
    error "mongosh extraction failed"
fi
cp -f ${mongosh_bin} ${mongo_extracted}/bin/

# 跨系列升级要求 FCV 等于当前系列（如 8.3 升 9.0 需 FCV 为 8.3），落后则先补齐
if [ "${cross_series}" == "true" ]; then
    admin_password=$(acepanel setting get mongodb_admin_password)
    if [ -z "${admin_password}" ]; then
        error "MongoDB admin password not found"
    fi
    fcv=$(mongo_eval 'db.adminCommand({ getParameter: 1, featureCompatibilityVersion: 1 }).featureCompatibilityVersion.version')
    if [ -z "${fcv}" ]; then
        error "Failed to read featureCompatibilityVersion"
    fi
    if [ "${fcv}" != "${current_series}" ]; then
        result=$(mongo_eval "db.adminCommand({ setFeatureCompatibilityVersion: '${current_series}', confirm: true }).ok")
        if [ "${result}" != "1" ]; then
            error "Failed to set featureCompatibilityVersion to ${current_series}"
        fi
    fi
fi

# 停服替换二进制，保留旧 bin 以便启动失败时回滚；数据目录不动
systemctl stop mongod
rm -rf ${mongo_path}/bin.bak
mv ${mongo_path}/bin ${mongo_path}/bin.bak
cp -a ${mongo_extracted}/. ${mongo_path}/
chown -R mongod:mongod ${mongo_path}/bin
chmod -R 700 ${mongo_path}/bin

if [ "${running}" == "true" ]; then
    systemctl start mongod
    if [ "$?" != "0" ]; then
        systemctl stop mongod
        rm -rf ${mongo_path}/bin
        mv ${mongo_path}/bin.bak ${mongo_path}/bin
        systemctl start mongod
        rm -rf ${tmp_path}
        error "MongoDB ${version} startup failed, rolled back to ${current_version}"
    fi
fi
rm -rf ${mongo_path}/bin.bak

# 设置软链接
ln -sf ${mongo_path}/bin/mongod /usr/local/bin/
ln -sf ${mongo_path}/bin/mongosh /usr/local/bin/

acepanel app write mongodb ${channel} ${version}

# 跨系列升级成功后提升 FCV 以启用新版本特性，否则下一次跨系列升级会被拒绝
if [ "${cross_series}" == "true" ]; then
    for i in 1 2 3; do
        result=$(mongo_eval "db.adminCommand({ setFeatureCompatibilityVersion: '${target_series}', confirm: true }).ok")
        [ "${result}" == "1" ] && break
        sleep 5
    done
    if [ "${result}" != "1" ]; then
        rm -rf ${tmp_path}
        error "MongoDB ${version} is running, but setting featureCompatibilityVersion to ${target_series} failed, please run it manually"
    fi
fi

cd /
rm -rf ${tmp_path}

echo -e $HR
echo "Upgrade successful"
echo -e $HR
