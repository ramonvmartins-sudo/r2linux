#!/bin/bash
set -e
cd /sources/qtbase-everywhere-src-6.11.3/build
cmake --build . --parallel 8
cmake --install .
cd /sources
rm -rf qtbase-everywhere-src-6.11.3 qtbase-6.11.3.tar.xz
echo "===QTBASE OK==="
