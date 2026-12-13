#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

channel=${1}
version=${2}
stalwart_path="${setup_path}/server/stalwart"

# 架构判断
if [ ${ARCH} == "x86_64" ]; then
    stalwart_file="stalwart-${version}-x86_64-unknown-linux-gnu.tar.gz"
elif [ ${ARCH} == "aarch64" ]; then
    stalwart_file="stalwart-${version}-aarch64-unknown-linux-gnu.tar.gz"
else
    error "Unsupported architecture"
fi

# 下载到临时目录，解压成功后再替换，避免中途失败留下残缺二进制
tmp_dir=$(mktemp -d)
dl "${tmp_dir}" "/stalwart/${stalwart_file}"
cd ${tmp_dir}
tar -zxf ${stalwart_file}
if [ ! -f "${tmp_dir}/stalwart" ]; then
    rm -rf ${tmp_dir}
    error "Extraction failed"
fi
dl "${tmp_dir}" "/stalwart/webui.zip"
dl "${tmp_dir}" "/stalwart/spam-filter-rules.json.gz"

systemctl stop stalwart
mv -f ${tmp_dir}/stalwart ${stalwart_path}/bin/stalwart
mv -f ${tmp_dir}/webui.zip ${stalwart_path}/resources/webui.zip
mv -f ${tmp_dir}/spam-filter-rules.json.gz ${stalwart_path}/resources/spam-filter-rules.json.gz
rm -rf ${tmp_dir}
chmod +x ${stalwart_path}/bin/stalwart
chown -R stalwart:stalwart ${stalwart_path}/bin ${stalwart_path}/resources
# 配置文件不存在说明还没初始化，不用启动
if [ -f "${stalwart_path}/etc/config.json" ]; then
    # 新版本可能新增权限，首次启动带上该变量补齐默认角色，变量只在启动时读取，之后删掉即可
    echo "STALWART_UPDATE_ROLE_PERMISSIONS=1" >>${stalwart_path}/etc/stalwart.env
    systemctl start stalwart
    sleep 5
    sed -i '/^STALWART_UPDATE_ROLE_PERMISSIONS=/d' ${stalwart_path}/etc/stalwart.env
fi

acepanel app write stalwart ${channel} ${version}

echo -e $HR
echo "Upgrade successful"
echo -e $HR
