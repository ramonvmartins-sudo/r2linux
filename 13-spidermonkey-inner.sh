#!/bin/bash
set -e
cd /sources

ln -sfn objdump /usr/bin/llvm-objdump

echo "===PKG: extraindo firefox (fonte do SpiderMonkey)==="
rm -rf firefox-115.14.0
tar -xf firefox-115.14.0esr.source.tar.xz || true
ls -d firefox-115.14.0* 2>&1

cd firefox-115.14.0
source /root/.cargo/env
mkdir obj
cd obj
../js/src/configure --prefix=/usr            \
                    --disable-debug-symbols  \
                    --disable-jemalloc       \
                    --enable-readline        \
                    --with-intl-api          \
                    --with-system-icu        \
                    --with-system-zlib
make

echo "===PKG: instalando SpiderMonkey==="
rm -fv /usr/lib/libmozjs-115.so || true
make install
rm -v /usr/lib/libjs_static.ajs || true
sed -i '/@NSPR_CFLAGS@/d' /usr/bin/js115-config || true

echo "===SPIDERMONKEY INSTALADO==="
