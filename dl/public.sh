#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH
export LC_ALL=C

export HR="+----------------------------------------------------"
export ARCH=$(uname -m)

# alinux Alibaba Cloud Linux
# hce Huawei Cloud EulerOS
# openEuler openEuler
export OS=$(source /etc/os-release && {
    if [[ "$ID" == "ubuntu" ]]; then
        echo "ubuntu"
    elif [[ "$ID" == "debian" ]]; then
        echo "debian"
    elif [[ "$ID" == "rhel" ]] || [[ "$ID" == "almalinux" ]] || [[ "$ID" == "rocky" ]] || [[ "$ID" == "alinux" ]] || [[ "$ID" == "tencentos" ]] || [[ "$ID" == "opencloudos" ]]; then
        echo "rhel"
    elif [[ "$ID_LIKE" =~ "ubuntu" ]]; then
        echo "ubuntu"
    elif [[ "$ID_LIKE" =~ "debian" ]]; then
        echo "debian"
    elif [[ "$ID_LIKE" =~ "rhel" ]]; then
        echo "rhel"
    else
        echo "unknown"
    fi
})
export VERSION=$(source /etc/os-release && {
    if [[ -n "$VERSION_ID" ]]; then
        echo "$VERSION_ID" | cut -d'.' -f1
    elif [[ -n "$VERSION" ]]; then
        echo "$VERSION" | grep -oE '[0-9]+(\.[0-9]+)*' | head -1 | cut -d'.' -f1
    else
        echo "0"
    fi
})
export CORES=$(nproc)
export MEM=$(LC_ALL=C free -m | grep Mem | awk '{print $2}')
export SWAP=$(LC_ALL=C free -m | grep Swap | awk '{print $2}')

# Debian/Ubuntu 非交互模式
if [[ "$OS" == "ubuntu" || "$OS" == "debian" ]]; then
    export DEBIAN_FRONTEND=noninteractive
    export NEEDRESTART_SUSPEND=1
fi

# 防火墙类型检测
if command -v firewall-cmd >/dev/null 2>&1 && systemctl is-active --quiet firewalld 2>/dev/null; then
    export FIREWALL="firewalld"
elif command -v ufw >/dev/null 2>&1 && ufw status 2>/dev/null | grep -q "Status: active"; then
    export FIREWALL="ufw"
else
    export FIREWALL=""
fi

export download_endpoint="https://dl.acepanel.net"
export setup_path="/opt/ace"

if ! id -u www >/dev/null 2>&1; then
    groupadd -f www >/dev/null 2>&1 || true
    useradd -r -s /sbin/nologin -g www www >/dev/null 2>&1 || true
fi

if ! command -v 7z >/dev/null 2>&1; then
    if command -v apt-get >/dev/null 2>&1; then
        apt-get update -y && apt-get install -y p7zip-full
    elif command -v dnf >/dev/null 2>&1; then
        dnf install -y p7zip p7zip-plugins
    elif command -v yum >/dev/null 2>&1; then
        yum install -y p7zip p7zip-plugins
    fi
fi

# 从配置文件中读取 setup_path
if [ -f /opt/ace/panel/storage/config.yml ]; then
    cfg_download_endpoint="https://$(grep download_endpoint /opt/ace/panel/storage/config.yml | awk '{gsub(/["'\'']/, "", $2); print $2}')"
    if [[ "$cfg_download_endpoint" != *"raw.githubusercontent.com/Hong98/acepanel-store"* ]]; then
        download_endpoint="$cfg_download_endpoint"
    fi
    setup_path=$(grep root /opt/ace/panel/storage/config.yml | awk '{gsub(/["'\'']/, "", $2); print $2}')
fi

# 计算 j 值（通用）
calculate_j() {
    total=$((MEM + SWAP))
    j_value=$((total / 1024))

    [ "$j_value" -eq 0 ] && j_value=1
    [ "$j_value" -gt "$CORES" ] && j_value=$CORES
    [ "$j_value" -gt 1 ] && j_value=$((j_value - 1)) # 大于1则减1

    echo "$j_value"
}

# 计算 j 值（2倍内存）
calculate_j2() {
    total=$((MEM + SWAP))
    j_value=$((total / 2024))

    [ "$j_value" -eq 0 ] && j_value=1
    [ "$j_value" -gt "$CORES" ] && j_value=$CORES
    [ "$j_value" -gt 1 ] && j_value=$((j_value - 1)) # 大于1则减1

    echo "$j_value"
}

# 系统信息
sys_info() {
    dir=$(pwd)
    cd /tmp || cd /

    if [ -f /etc/os-release ]; then
        system_version=$(grep PRETTY_NAME /etc/os-release | awk -F '"' '{print $2}')
    else
        system_version="unknown"
    fi

    kernel_version=$(uname -srm)
    bitness=$(getconf LONG_BIT)-bit
    cpu_name=$(lscpu | grep "^Model name:" | awk -F: '{print $2}' | sed 's/^[ \t]*//')
    cpu_flags=$(lscpu | grep "^Flags:" | awk -F: '{print $2}' | sed 's/^[ \t]*//' | sed 's/ /,/g')
    disk_info=$(df -h /opt/ace 2>/dev/null | sed '1d' | awk '{print $4" free on "$6}')

    if command -v gcc >/dev/null 2>&1; then
        gcc_version=$(gcc -v 2>&1 | tail -n1 | awk '{print $3}')
    else
        gcc_version="no gcc"
    fi
    if command -v cmake >/dev/null 2>&1; then
        cmake_version=$(cmake --version | head -n1 | awk '{print $3}')
    else
        cmake_version="no cmake"
    fi
    if command -v ld >/dev/null 2>&1; then
        ld_version=$(ld --version | head -n1 | awk '{print $NF}')
    else
        ld_version="no ld"
    fi
    if command -v ninja >/dev/null 2>&1; then
        ninja_version=$(ninja --version)
    else
        ninja_version="no ninja"
    fi

    libc_version=$(getconf GNU_LIBC_VERSION 2>/dev/null | awk '{print $2}')

    echo -e $HR
    echo -e "| Kernel: $kernel_version | Bit: $bitness"
    echo -e "| CPU: $cpu_name | Core: $CORES | Mem: ${MEM}MB | Swap: ${SWAP}MB | Disk: $disk_info"
    echo -e "| OS: $system_version | gcc: $gcc_version | cmake: $cmake_version | ld: $ld_version | ninja: $ninja_version | libc: $libc_version"
    echo -e $HR

    [ -d "$dir" ] && cd "$dir"
}

# 下载及校验
# 参数1：本地保存目录
# 参数2：服务器文件路径
# 参数3：本地保存文件名（可选，默认从 URL 中获取）
dl() {
    local current="$(pwd)"
    local save_dir="$1"
    local skip_verify=false

    # 如果第二个参数是完整 URL，直接使用；否则拼接面板下载域名
    if [[ "$2" == http://* ]] || [[ "$2" == https://* ]]; then
        local url="$2"
        skip_verify=true
    else
        local url="${download_endpoint}$2"
    fi

    local url_no_q="${url%%\?*}"
    local filename="${3:-$(basename "$url_no_q")}"

    [[ -z "$save_dir" || -z "$url" ]] && { error "dl function parameter error"; }

    mkdir -p "$save_dir"

    # 检测可用的下载工具
    local downloader=""
    if command -v aria2c >/dev/null 2>&1; then
        downloader="aria2"
    elif command -v wget >/dev/null 2>&1; then
        downloader="wget"
    elif command -v curl >/dev/null 2>&1; then
        downloader="curl"
    else
        error "No download tool found. Please install aria2, wget or curl."
    fi

    case "$downloader" in
    aria2)
        local aria2_opts=(
            -c
            --file-allocation=falloc
            --allow-overwrite=true
            --auto-file-renaming=false
            --console-log-level=notice
            --summary-interval=2
            --retry-wait=5
            --max-tries=5
            -x 16
            -s 16
            -k 1M
        )
        aria2c "${aria2_opts[@]}" \
            -d "$save_dir" \
            -o "$filename" \
            "$url" || { error "Failed to download ${url}"; }
        if [ "$skip_verify" != true ]; then
            aria2c "${aria2_opts[@]}" \
                -d "$save_dir" \
                -o "${filename}.sha256" \
                "${url}.sha256" || { error "Failed to download ${url}.sha256"; }
        fi
        ;;
    wget)
        wget -c -t 5 -T 30 -O "${save_dir}/${filename}" "$url" || { error "Failed to download ${url}"; }
        if [ "$skip_verify" != true ]; then
            wget -c -t 5 -T 30 -O "${save_dir}/${filename}.sha256" "${url}.sha256" || { error "Failed to download ${url}.sha256"; }
        fi
        ;;
    curl)
        local code
        code=$(curl -L -C - --retry 5 --retry-delay 5 -w '%{http_code}' -o "${save_dir}/${filename}" "$url") || { error "Failed to download ${url}"; }
        if [[ "$code" != 2* && "$code" != 416 ]]; then
            rm -f "${save_dir}/${filename}"
            error "Failed to download ${url} (HTTP ${code})"
        fi
        if [ "$skip_verify" != true ]; then
            code=$(curl -L -C - --retry 5 --retry-delay 5 -w '%{http_code}' -o "${save_dir}/${filename}.sha256" "${url}.sha256") || { error "Failed to download ${url}.sha256"; }
            if [[ "$code" != 2* && "$code" != 416 ]]; then
                rm -f "${save_dir}/${filename}.sha256"
                error "Failed to download ${url}.sha256 (HTTP ${code})"
            fi
        fi
        ;;
    esac

    if [ "$skip_verify" != true ]; then
        cd "$save_dir"

        local expected_hash=$(awk '{print $1}' "${filename}.sha256")
        local actual_hash=$(sha256sum "${filename}" | awk '{print $1}')
        if [ -z "${expected_hash}" ] || [ "${expected_hash}" != "${actual_hash}" ]; then
            rm -f "${filename}" "${filename}.sha256"
            cd "$current"
            error "Failed to verify ${save_dir}/${filename}"
        fi

        rm -f "${filename}.sha256"
        cd "$current"
    fi
}

# 放行防火墙端口
# 用法：firewall_allow 9090/tcp 9093/tcp 39000-40000/tcp
firewall_allow() {
    case "$FIREWALL" in
    firewalld)
        for port in "$@"; do
            firewall-cmd --zone=public --add-port="$port" --permanent
        done
        firewall-cmd --reload
        ;;
    ufw)
        for port in "$@"; do
            # ufw 端口范围使用冒号分隔
            ufw allow "${port//-/:}"
        done
        ;;
    esac
}

# 运行自定义编译前置脚本（面板保存在 storage 中，configure 前调用）
# 用法：run_custom_pre nginx
run_custom_pre() {
    local pre_file="${setup_path}/panel/storage/customize/$1/pre.sh"
    if [ -f "$pre_file" ]; then
        echo "Running custom pre-script for $1..."
        bash "$pre_file" || error "Custom pre-script for $1 failed"
    fi
}

# 读取自定义编译参数（过滤注释与空行，输出为单行）
# 用法：eval "custom_args=($(get_custom_args nginx))" 后将 "${custom_args[@]}" 追加到 configure
get_custom_args() {
    local args_file="${setup_path}/panel/storage/customize/$1/args"
    if [ -f "$args_file" ]; then
        grep -vE '^[[:space:]]*(#|$)' "$args_file" | tr '\n' ' '
    fi
}

# 重载 PHP：php-fpm 在运行就重载；OLS 走 LSAPI 时 lsphp 是 OLS 的子进程，重载 OLS 即平滑重启
# 用法：reload_php 85
reload_php() {
    if systemctl is-active --quiet php-fpm-$1; then
        systemctl reload php-fpm-$1
    fi
    if systemctl is-active --quiet openlitespeed; then
        systemctl reload openlitespeed
    fi
}

# 更新前检查服务状态：运行中返回 0，手动停止返回 1，启动失败、崩溃、反复重启等异常直接报错退出
# JVM 收到 SIGTERM 会以 143 退出，unit 未配 SuccessExitStatus=143 时手动停止也会被记为 failed，同样视为手动停止
# 用法：check_service redis && running=true || running=false
check_service() {
    if [ "$(systemctl show -p LoadState --value "$1")" != "loaded" ]; then
        error "Application is not running properly"
    fi
    case "$(systemctl show -p ActiveState --value "$1")" in
    active | reloading)
        return 0
        ;;
    inactive)
        return 1
        ;;
    failed)
        if [ "$(systemctl show -p Result --value "$1")" == "exit-code" ] && [ "$(systemctl show -p ExecMainStatus --value "$1")" == "143" ]; then
            return 1
        fi
        ;;
    esac
    error "Application is not running properly"
}

# 错误输出
error() {
    echo -e $HR
    echo -e "| Error: $1"
    echo -e "| Take a screenshot of the error message for help, or contact the panel official support."
    echo -e "| 可截图错误信息寻求帮助，或者联系面板官方支持。"
    sys_info
    exit 1
}
