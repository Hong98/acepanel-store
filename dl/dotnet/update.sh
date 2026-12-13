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

# 预检查
if [ ! -f "${dotnet_path}/dotnet" ]; then
    error ".NET SDK ${slug} is not installed"
fi

# 架构映射
case ${ARCH} in
x86_64)
    DOTNET_ARCH="x64"
    ;;
aarch64)
    DOTNET_ARCH="arm64"
    ;;
esac

# 下载 .NET SDK
DOTNET_TARBALL="dotnet-sdk-${version}-linux-${DOTNET_ARCH}.tar.gz"
DOTNET_URL="https://builds.dotnet.microsoft.com/dotnet/Sdk/${version}/${DOTNET_TARBALL}"
echo "Downloading ${DOTNET_TARBALL} from Microsoft..."

cd ${dotnet_path}
aria2c -x8 \
    -U "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/144.0.0.0 Safari/537.36" \
    -o ${DOTNET_TARBALL} \
    ${DOTNET_URL}
if [ $? -ne 0 ]; then
    rm -f ${DOTNET_TARBALL}
    error "Failed to download .NET SDK ${version}"
fi

# 删除旧文件
find ${dotnet_path} -mindepth 1 ! -name "${DOTNET_TARBALL}" -exec rm -rf {} + 2>/dev/null

# 解压
tar -zxf ${DOTNET_TARBALL}
if [ $? -ne 0 ]; then
    rm -f ${DOTNET_TARBALL}
    error "Failed to extract .NET SDK ${version}"
fi

rm -f ${DOTNET_TARBALL}

# 验证安装
if [ ! -f "${dotnet_path}/dotnet" ]; then
    error ".NET SDK ${version} upgrade failed"
fi

echo -e $HR
echo "Upgrade successful"
echo -e $HR
