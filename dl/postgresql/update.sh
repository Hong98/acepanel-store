#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

channel=${1}
version=${2}
postgresql_path="${setup_path}/server/postgresql"

# 预检查，手动停止的不算异常，更新后保持停止
check_service postgresql && running=true || running=false

# 准备目录
cd ${postgresql_path}
rm -rf src

# 下载源码
dl "${postgresql_path}" "/postgresql/postgresql-${version}.7z"

7z x postgresql-${version}.7z
rm -f postgresql-${version}.7z
mv postgresql-${version} src

# 编译
cd src
meson setup build --buildtype=release --prefix=${postgresql_path} -Dnls=enabled -Dlz4=enabled -Dzstd=enabled -Dssl=openssl -Dsystemd=enabled -Dlibcurl=enabled -Dliburing=enabled -Dlibxml=enabled -Dlibxslt=enabled -Dplperl=disabled -Dplpython=disabled -Dpltcl=disabled
if [ "$?" != "0" ]; then
    error "Compilation initialization failed"
fi
cd build
ninja
if [ "$?" != "0" ]; then
    error "Compilation failed"
fi

# 停止已有服务
systemctl stop postgresql

ninja install
if [ "$?" != "0" ]; then
    error "Installation failed"
fi

cd ${postgresql_path}
rm -rf ${postgresql_path}/src

# 重装已安装的扩展
for item in pgvector:vector pg_repack:pg_repack pg_cron:pg_cron pg_partman:pg_partman zhparser:zhparser pgaudit:pgaudit pg_hint_plan:pg_hint_plan pg_ivm:pg_ivm hypopg:hypopg timescaledb:timescaledb postgis:postgis pgmq:pgmq orafce:orafce http:http pg_stat_monitor:pg_stat_monitor; do
    slug=${item%%:*}
    extname=${item##*:}
    if [ -f "${postgresql_path}/share/extension/${extname}.control" ]; then
        curl -sSLm 10 --retry 3 "${download_endpoint}/postgresql/extensions/${slug}.sh" | bash -s -- install
        if [ "$?" != "0" ]; then
            error "Failed to reinstall extension ${slug}"
        fi
    fi
done

# 配置
usermod -s /sbin/nologin postgres
chown -R postgres:postgres ${postgresql_path}
chmod -R 700 ${postgresql_path}

# 启动服务
systemctl daemon-reload
if [ "${running}" == "true" ]; then
    systemctl start postgresql
fi

# 等待服务就绪
for i in $(seq 1 30); do
    su -s /bin/bash - postgres -c "${postgresql_path}/bin/pg_isready -q" && break
    sleep 1
done

# 同步扩展的 SQL 定义
# 每个扩展单独开一个会话：timescaledb 要求 ALTER EXTENSION UPDATE 是会话的第一条语句，
# 而且放在同一个事务里时任一扩展失败都会回滚整个库的更新
# template0 不允许连接，排除
dbs=$(su -s /bin/bash - postgres -c "${postgresql_path}/bin/psql -tAX -d postgres -c 'SELECT datname FROM pg_database WHERE datallowconn'")
for db in ${dbs}; do
    exts=$(su -s /bin/bash - postgres -c "${postgresql_path}/bin/psql -tAX -d ${db} -c \"SELECT extname FROM pg_extension WHERE extname <> 'plpgsql' ORDER BY oid\"")
    for ext in ${exts}; do
        su -s /bin/bash - postgres -c "${postgresql_path}/bin/psql -qX -d ${db} -c 'ALTER EXTENSION \"${ext}\" UPDATE'"
        if [ "$?" != "0" ]; then
            echo "Warning: failed to update extension ${ext} in ${db}"
        fi
    done
done

acepanel app write postgresql ${channel} ${version}

echo -e $HR
echo "Upgrade successful"
echo -e $HR
