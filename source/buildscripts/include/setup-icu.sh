#!/bin/bash

set -e
mkdir -p build
cd build

# Build a version of ICU for the host so that it can use the tools during the cross-compilation
mkdir -p icu-host-build
cd icu-host-build

if [ ! -r release-70-1.zip ]; then
    wget https://github.com/unicode-org/icu/archive/refs/tags/release-70-1.zip
fi

ICU_SOURCE_DIR=./icu-release-70-1/icu4c/source

# Rebuild host tools if they are missing, even when the archive is already present.
if [ ! -x "${ICU_SOURCE_DIR}/bin/genrb" ] || [ ! -x "${ICU_SOURCE_DIR}/bin/gendict" ]; then
    rm -rf icu-release-70-1
    unzip -o release-70-1.zip
    (cd "${ICU_SOURCE_DIR}" && ./configure --disable-tests --disable-samples --disable-icuio --disable-extras CC="gcc" CXX="g++")
    make -C "${ICU_SOURCE_DIR}" -j $(nproc)
fi

# Provide a stable path for the cross-build so CMake does not depend on the archive name.
ln -sfn "icu-release-70-1/icu4c/source" icu-cross-build

cd ../..
