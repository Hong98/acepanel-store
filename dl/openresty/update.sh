#!/bin/bash

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

channel=${1}
version=${2}
nginx_path="${setup_path}/server/nginx"
j=$(calculate_j)

# 预检查，手动停止的不算异常，更新后保持停止
check_service nginx && running=true || running=false

# 准备目录
cd ${nginx_path}
rm -rf src

# 下载源码
dl "${nginx_path}" "/openresty/openresty-${version}.tar.gz"

tar -zxvf openresty-${version}.tar.gz
rm -f openresty-${version}.tar.gz
mv openresty-${version} src
cd src

# tls library
dl "${nginx_path}/src" "/tls/aws-lc-5.15.0.tar.xz"
tar -Jxvf aws-lc-5.15.0.tar.xz
rm -f aws-lc-5.15.0.tar.xz
mv aws-lc-5.15.0 aws-lc
chmod -R 700 aws-lc
modprobe tls # 加载 tls 模块，ktls 需要
cmake ${nginx_path}/src/aws-lc -GNinja \
    -B${nginx_path}/src/aws-lc/build \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX=${nginx_path}/src/aws-lc/install \
    -DCMAKE_INSTALL_LIBDIR=lib \
    -DCMAKE_C_FLAGS="-march=native -mtune=native -flto=auto" \
    -DBUILD_TESTING=OFF \
    -DBUILD_TOOL=OFF \
    -DDISABLE_GO=ON \
    -DDISABLE_PERL=ON \
    -DBUILD_SHARED_LIBS=OFF
ninja -C ${nginx_path}/src/aws-lc/build
ninja -C ${nginx_path}/src/aws-lc/build install
if [ "$?" != "0" ]; then
    error "aws-lc compilation failed"
fi

# nginx patch for aws-lc
sed -i 's|^#ifdef OPENSSL_IS_BORINGSSL$|#if defined(OPENSSL_IS_BORINGSSL) \&\& !defined(OPENSSL_IS_AWSLC)|' ${nginx_path}/src/bundle/nginx-*/src/event/ngx_event_openssl.c

# pcre2
dl "${nginx_path}/src" "/nginx/pcre/pcre2-10.49.7z"

7z x pcre2-10.49.7z
rm -f pcre2-10.49.7z
mv pcre2-10.49 pcre2
chmod -R 700 pcre2

# ngx_cache_purge
dl "${nginx_path}/src" "/nginx/modules/ngx_cache_purge-4.0.2.tar.gz"

tar -zxvf ngx_cache_purge-4.0.2.tar.gz
rm -f ngx_cache_purge-4.0.2.tar.gz
mv ngx_cache_purge-4.0.2 ngx_cache_purge

# nginx-dav-ext-module
dl "${nginx_path}/src" "/nginx/modules/nginx-dav-ext-module-3.0.0.tar.gz"

tar -xvf nginx-dav-ext-module-3.0.0.tar.gz
rm -f nginx-dav-ext-module-3.0.0.tar.gz
mv nginx-dav-ext-module-3.0.0 nginx-dav-ext-module

# ngx_http_zstd_module
dl "${nginx_path}/src" "/nginx/modules/ngx_http_zstd_module.zip"
unzip -o ngx_http_zstd_module.zip
rm -f ngx_http_zstd_module.zip

# ngx_http_brotli_module
dl "${nginx_path}/src" "/nginx/modules/ngx_http_brotli_module.zip"
unzip -o ngx_http_brotli_module.zip
rm -f ngx_http_brotli_module.zip
cd ngx_http_brotli_module/deps/brotli
mkdir out && cd out
cmake -G Ninja \
    -DCMAKE_BUILD_TYPE=Release \
    -DBUILD_SHARED_LIBS=OFF \
    -DCMAKE_C_FLAGS="-O2 -march=native -mtune=native -flto=auto -ffunction-sections -fdata-sections -Wl,--gc-sections" \
    -DCMAKE_INSTALL_PREFIX=./installed \
    ..
cmake --build . --target brotlienc
if [ "$?" != "0" ]; then
    error "ngx_http_brotli_module compilation failed"
fi

cd ${nginx_path}/src
chmod +x configure

# 自定义编译参数
run_custom_pre openresty
eval "custom_args=($(get_custom_args openresty))"

./configure --user=www --group=www \
    --prefix=${nginx_path} --with-luajit \
    --with-pcre=${nginx_path}/src/pcre2 --with-pcre-jit \
    --with-cc-opt="-DOPENSSL_IS_BORINGSSL -I${nginx_path}/src/aws-lc/install/include \
      -march=native -mtune=native -flto=auto \
      -ffunction-sections -fdata-sections" \
    --with-ld-opt="-L${nginx_path}/src/aws-lc/install/lib \
      -flto=auto -Wl,-s -Wl,--gc-sections" \
    --with-luajit-xcflags="-DLUAJIT_NUMMODE=2 -DLUAJIT_ENABLE_LUA52COMPAT" \
    --with-file-aio \
    --with-threads \
    --with-compat \
    --with-http_v2_module --with-http_v3_module \
    --with-http_slice_module \
    --with-stream --with-stream_ssl_module --with-stream_realip_module --with-stream_ssl_preread_module \
    --with-http_stub_status_module \
    --with-http_ssl_module \
    --with-http_image_filter_module \
    --with-http_gzip_static_module --with-http_gunzip_module \
    --with-http_sub_module \
    --with-http_flv_module \
    --with-http_addition_module \
    --with-http_realip_module \
    --with-http_mp4_module \
    --with-http_auth_request_module \
    --with-http_secure_link_module \
    --with-http_random_index_module \
    --with-http_dav_module \
    --add-module=${nginx_path}/src/ngx_cache_purge \
    --add-module=${nginx_path}/src/nginx-dav-ext-module \
    --add-module=${nginx_path}/src/ngx_http_zstd_module \
    --add-module=${nginx_path}/src/ngx_http_brotli_module "${custom_args[@]}"
make "-j${j}"
if [ "$?" != "0" ]; then
    error "Compilation failed"
fi

# make install 会先把旧二进制改名为 nginx.old
make install
if [ ! -f "${nginx_path}/nginx/sbin/nginx" ]; then
    error "Installation failed"
fi

cd ${nginx_path}

# 处理文件权限
chmod -R 755 ${nginx_path}

# 新版有问题时换回旧版
rm -f ${nginx_path}/sbin/nginx.new
rollback() {
    mv -f ${nginx_path}/sbin/nginx ${nginx_path}/sbin/nginx.new
    mv -f ${nginx_path}/sbin/nginx.old ${nginx_path}/sbin/nginx
    if [ "${running}" == "true" ]; then
        systemctl is-active --quiet nginx || systemctl restart nginx
    fi
    error "$1, the new binary is kept at ${nginx_path}/sbin/nginx.new"
}

if ! ${nginx_path}/sbin/nginx -t -c ${nginx_path}/conf/nginx.conf; then
    rollback "New version failed the configuration test"
fi

# 平滑升级，手动停止的只做上面的配置测试，不启动
if [ "${running}" == "true" ]; then
    log_size=$(stat -c %s ${nginx_path}/nginx-error.log 2>/dev/null || echo 0)
    old_pid=$(systemctl show -p MainPID --value nginx)
    kill -USR2 ${old_pid}
    new_pid=""
    for i in $(seq 1 30); do
        sleep 1
        pid=$(cat ${nginx_path}/nginx.pid 2>/dev/null)
        if [ -n "${pid}" ] && [ "${pid}" != "${old_pid}" ] && pgrep -P ${pid} >/dev/null; then
            new_pid=${pid}
            break
        fi
    done

    # 跨版本可能无法平滑升级（如 1.31.7 改了 quic_bpf 的继承格式），改为重启，重启也失败才换回旧版
    if [ -z "${new_pid}" ]; then
        echo "Hot upgrade failed, restarting nginx instead:"
        tail -c +$((log_size + 1)) ${nginx_path}/nginx-error.log 2>/dev/null
        if ! systemctl restart nginx; then
            rollback "New version failed to start"
        fi
    else
        # 旧 master 优雅退出
        kill -QUIT ${old_pid}
        for i in $(seq 1 120); do
            kill -0 ${old_pid} 2>/dev/null || break
            sleep 1
        done
        if kill -0 ${old_pid} 2>/dev/null; then
            for pid in $(pgrep -P ${old_pid}); do
                [ "${pid}" != "${new_pid}" ] && kill -9 ${pid}
            done
            kill -9 ${old_pid}
            rm -f ${nginx_path}/nginx.pid.oldbin
        fi
    fi
fi

acepanel app write openresty ${channel} ${version}

echo -e $HR
echo "Upgrade successful"
echo -e $HR
