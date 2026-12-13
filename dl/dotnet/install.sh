#!/bin/bash
export PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:$PATH

source <(curl -f -s --connect-timeout 10 --retry 3 https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh)
if [ $? -ne 0 ]; then
    echo "Download public.sh failed, please check the network or try again later."
    exit 1
fi

slug=${1}
version=${2}
dotnet_path="${setup_path}/server/dotnet/${slug}"

# 架构映射
case ${ARCH} in
x86_64)
    DOTNET_ARCH="x64"
    ;;
aarch64)
    DOTNET_ARCH="arm64"
    ;;
esac

# 准备安装目录
rm -rf ${dotnet_path}
mkdir -p ${dotnet_path}
cd ${dotnet_path}

# 下载 .NET SDK
DOTNET_TARBALL="dotnet-sdk-${version}-linux-${DOTNET_ARCH}.tar.gz"
DOTNET_URL="https://builds.dotnet.microsoft.com/dotnet/Sdk/${version}/${DOTNET_TARBALL}"
echo "Downloading ${DOTNET_TARBALL} from Microsoft..."

aria2c -x8 \
    -U "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/144.0.0.0 Safari/537.36" \
    -o ${DOTNET_TARBALL} \
    ${DOTNET_URL}
if [ $? -ne 0 ]; then
    rm -rf ${dotnet_path}
    error "Failed to download .NET SDK ${version}"
fi

# 解压（.NET SDK 解压后文件直接在当前目录）
tar -zxf ${DOTNET_TARBALL}
if [ $? -ne 0 ]; then
    rm -rf ${dotnet_path}
    error "Failed to extract .NET SDK ${version}"
fi

rm -f ${DOTNET_TARBALL}

# 验证安装
if [ ! -f "${dotnet_path}/dotnet" ]; then
    rm -rf ${dotnet_path}
    error ".NET SDK ${version} installation failed"
fi

# 设置软链接
ln -sf ${dotnet_path}/dotnet /usr/local/bin/dotnet${slug}
[ ! -f /usr/local/bin/dotnet ] && ln -sf ${dotnet_path}/dotnet /usr/local/bin/dotnet

# 创建环境变量配置
cat >${dotnet_path}/env.sh <<EOF
export DOTNET_ROOT=${dotnet_path}
export PATH=\$DOTNET_ROOT:\$PATH
export DOTNET_CLI_TELEMETRY_OPTOUT=1
EOF
chmod 644 ${dotnet_path}/env.sh

echo -e $HR
echo ".NET SDK ${version} installation successful"
echo ".NET path: ${dotnet_path}"
echo "To use this version, run: source ${dotnet_path}/env.sh"
echo -e $HR
