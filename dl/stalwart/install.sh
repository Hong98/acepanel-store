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

# 系统自带的 MTA 会占住 25 端口，Stalwart 起不来
for svc in postfix sendmail exim4 exim opensmtpd; do
    if systemctl is-active --quiet ${svc} 2>/dev/null; then
        echo "Stopping conflicting mail service ${svc}"
        systemctl disable --now ${svc}
    fi
done

# 准备目录
rm -rf ${stalwart_path}
mkdir -p ${stalwart_path}/{bin,etc,data,logs,resources}

# 下载二进制与离线资源（WebUI、反垃圾规则默认从 GitHub 拉取，国内机器拉不到）
dl "${stalwart_path}/bin" "/stalwart/${stalwart_file}"
cd ${stalwart_path}/bin
tar -zxf ${stalwart_file}
rm -f ${stalwart_file}
if [ ! -f "${stalwart_path}/bin/stalwart" ]; then
    rm -rf ${stalwart_path}
    error "Extraction failed"
fi
chmod +x ${stalwart_path}/bin/stalwart
dl "${stalwart_path}/resources" "/stalwart/webui.zip"
dl "${stalwart_path}/resources" "/stalwart/spam-filter-rules.json.gz"

# 运行用户，低端口靠 CAP_NET_BIND_SERVICE
if ! id stalwart >/dev/null 2>&1; then
    useradd -r -s /sbin/nologin -d ${stalwart_path} -M stalwart
fi

# 引导凭据：面板初始化时用它调用 Bootstrap 接口，完成后由面板删除
recovery_password=$(head -c 32 /dev/urandom | od -An -tx1 | tr -d ' \n')
cat >${stalwart_path}/etc/stalwart.env <<EOFENV
STALWART_RECOVERY_ADMIN=panel:${recovery_password}
EOFENV

chown -R stalwart:stalwart ${stalwart_path}
chmod 750 ${stalwart_path}
chmod 640 ${stalwart_path}/etc/stalwart.env

# 添加系统服务（不启动，由面板初始化向导启动）
cat >/etc/systemd/system/stalwart.service <<EOFUNIT
[Unit]
Description=Stalwart Mail Server
After=network-online.target
Wants=network-online.target
Conflicts=postfix.service sendmail.service exim4.service

[Service]
Type=simple
User=stalwart
Group=stalwart
WorkingDirectory=${stalwart_path}
EnvironmentFile=-${stalwart_path}/etc/stalwart.env
ExecStart=${stalwart_path}/bin/stalwart --config ${stalwart_path}/etc/config.json
Restart=on-failure
RestartSec=5s
LimitNOFILE=65536
AmbientCapabilities=CAP_NET_BIND_SERVICE
CapabilityBoundingSet=CAP_NET_BIND_SERVICE
NoNewPrivileges=true
TimeoutStopSec=60

[Install]
WantedBy=multi-user.target
EOFUNIT

chmod 644 /etc/systemd/system/stalwart.service
systemctl daemon-reload
systemctl enable stalwart

# 防火墙：IMAP/POP3 的 STARTTLS 端口按需在面板里开启
firewall_allow 25/tcp 465/tcp 587/tcp 993/tcp 995/tcp 4190/tcp

acepanel app write stalwart ${channel} ${version}

echo -e $HR
echo "Stalwart installation successful, please complete the initialization in the panel"
echo -e $HR
