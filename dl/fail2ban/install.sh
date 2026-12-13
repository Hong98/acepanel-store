#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

channel=${1}
version=${2}

if [ ${OS} == "rhel" ]; then
    dnf install -y fail2ban python3-systemd
elif [ ${OS} == "debian" ] || [ ${OS} == "ubuntu" ]; then
    apt-get install -y fail2ban python3-systemd
else
    error "Unsupported operating system"
fi

if [ "$?" != "0" ]; then
    error "Installation failed"
fi

BAN_ACTION="firewallcmd-rich-rules"
command -v ufw &>/dev/null && BAN_ACTION="ufw"

# jail.local 只放全局项，规则一条一个文件放在 jail.d 下由面板管理
cat >/etc/fail2ban/jail.local <<EOF
[DEFAULT]
backend = systemd
logtarget = SYSTEMD-JOURNAL
ignoreip = 127.0.0.1/8
bantime = 600
findtime = 300
maxretry = 5
banaction = ${BAN_ACTION}
banaction_allports = ${BAN_ACTION}
EOF

ssh=$(cat /etc/ssh/sshd_config | grep 'Port ' | awk '{print $2}' | paste -sd ',')
if [ "${ssh}" == "" ]; then
    ssh="22"
fi

# .local 后缀在 jail.d 里读取优先级最高
mkdir -p /etc/fail2ban/jail.d
cat >/etc/fail2ban/jail.d/ssh.local <<EOF
[ssh]
enabled = true
filter = sshd
port = ${ssh}
maxretry = 5
findtime = 300
bantime = 86400
EOF

# Debian/Ubuntu 的 apt 装完就用默认配置启动了 fail2ban，enable --now 不会重读上面的配置
systemctl daemon-reload
systemctl unmask fail2ban
systemctl enable fail2ban
systemctl restart fail2ban

acepanel app write fail2ban ${channel} ${version}
