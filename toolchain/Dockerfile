FROM debian:trixie AS base

RUN apt update -y && apt upgrade -y 
RUN apt install -y libmpfr-dev libgmp-dev libmpc-dev make curl autoconf meson git wget autoconf2.69

RUN mkdir /src
WORKDIR /src

ARG TOOLCHAIN_DIR=$PWD/toolchain
ARG SYSROOT_DIR=$PWD/sysroot
ARG SYSROOT=$SYSROOT_DIR
ARG ZIG_VERSION=0.17.0
ARG TARGETARCH
ARG TARGET=i686-shadokos

FROM base AS zig

WORKDIR /

RUN case "$TARGETARCH" in \
      amd64) arch=x86_64 ;; \
      arm64) arch=aarch64 ;; \
      *) echo "unsupported arch: $TARGETARCH" >&2; exit 1 ;; \
    esac; \
    ZIG_ARCHIVE="zig-$arch-linux-$ZIG_VERSION"; \
    wget https://ziglang.org/download/$ZIG_VERSION/$ZIG_ARCHIVE.tar.xz; \
    tar xf $ZIG_ARCHIVE.tar.xz; \
    mv $ZIG_ARCHIVE zig

FROM base AS binutils

ARG BINUTILS_VERSION=2.47
ARG BINUTILS_URL="https://ftp.gnu.org/gnu/binutils/binutils-$BINUTILS_VERSION.tar.xz"
ARG BINUTILS_BASE="binutils-$BINUTILS_VERSION"
ARG BINUTILS_PATCH="patch_binutils.diff"

RUN curl $BINUTILS_URL -o $BINUTILS_BASE.tar.xz; \
    tar xf $BINUTILS_BASE.tar.xz $BINUTILS_BASE

COPY $BINUTILS_PATCH /src

RUN patch -p1 -d $BINUTILS_BASE < $BINUTILS_PATCH

RUN	cd $BINUTILS_BASE/; \
	mkdir build; \
	cd build; \
	../configure \
		--target=$TARGET \
		--prefix=/usr \
		--with-sysroot="${SYSROOT_DIR}" \
        --with-arch=i686 \
		--disable-werror \
		--enable-default-execstack=no; \
	make -j$(nproc); \
	DESTDIR="${TOOLCHAIN_DIR}" make install

FROM base AS mlibc-headers

COPY mlibc /src/mlibc
COPY shadokos-i686.cross Makefile  /src
RUN make libc-headers

FROM binutils AS gcc

ARG GCC_VERSION=16.2.0
ARG GCC_URL="https://ftp.gnu.org/gnu/gcc/gcc-$GCC_VERSION/gcc-$GCC_VERSION.tar.xz"
ARG GCC_BASE="gcc-$GCC_VERSION"
ARG GCC_PATCH="patch_gcc.diff"

RUN curl $GCC_URL -o $GCC_BASE.tar.xz; \
    tar xf $GCC_BASE.tar.xz $GCC_BASE

COPY $GCC_PATCH /src

RUN patch -p1 -d $GCC_BASE < $GCC_PATCH

COPY --from=mlibc-headers $SYSROOT $SYSROOT

ENV PATH=$TOOLCHAIN_DIR/usr/bin:$PATH

RUN --mount=type=cache,id=gcc-build,target=$GCC_BASE/build,sharing=locked \
    cd $GCC_BASE/build; \
    ../configure \
        --target=$TARGET \
        --prefix=/usr \
        --with-sysroot="${SYSROOT_DIR}" \
        --with-arch=i686 \
        --enable-languages=c,c++ \
        --enable-threads=posix \
        --disable-multilib \
        --enable-shared \
        --enable-host-shared; \
    make -j$(nproc) all-gcc all-target-libgcc; \
    DESTDIR="${TOOLCHAIN_DIR}" make install-gcc install-target-libgcc

FROM gcc AS libs

COPY --from=gcc "${TOOLCHAIN_DIR}" ${TOOLCHAIN_DIR}
COPY --from=zig /zig /zig
ENV PATH=/zig:$PATH

COPY --from=mlibc-headers /src/mlibc /src/mlibc
COPY --from=mlibc-headers /src/shadokos-i686.cross /src/Makefile  /src

RUN make libc

ARG GCC_VERSION=16.2.0
ARG GCC_URL="https://ftp.gnu.org/gnu/gcc/gcc-$GCC_VERSION/gcc-$GCC_VERSION.tar.xz"
ARG GCC_BASE="gcc-$GCC_VERSION"
ARG GCC_PATCH="patch_gcc.diff"

RUN --mount=type=cache,id=gcc-build,target=$GCC_BASE/build,sharing=locked \
    export PATH=$TOOLCHAIN_DIR/usr/bin:$PATH; \
	(cd $GCC_BASE/libstdc++-v3; autoconf2.69); \
	cd $GCC_BASE/build; \
	make -j$(nproc) all-target-libstdc++-v3; \
	DESTDIR="${TOOLCHAIN_DIR}" make install-target-libstdc++-v3

FROM base as hosted-binutils

ARG BINUTILS_VERSION=2.47
ARG BINUTILS_URL="https://ftp.gnu.org/gnu/binutils/binutils-$BINUTILS_VERSION.tar.xz"
ARG BINUTILS_BASE="binutils-$BINUTILS_VERSION"
ARG BINUTILS_PATCH="patch_binutils2.diff"

RUN curl $BINUTILS_URL -o $BINUTILS_BASE.tar.xz; \
    tar xf $BINUTILS_BASE.tar.xz $BINUTILS_BASE

COPY $BINUTILS_PATCH /src

COPY --from=libs ${TOOLCHAIN_DIR} ${TOOLCHAIN_DIR}
COPY --from=libs ${SYSROOT_DIR} ${SYSROOT_DIR}

RUN patch -p1 -d $BINUTILS_BASE < $BINUTILS_PATCH

ENV PATH=${TOOLCHAIN_DIR}/usr/bin:$PATH

RUN	cd $BINUTILS_BASE/; \
	mkdir build; \
	cd build; \
	../configure \
		--host=$TARGET \
		--target=$TARGET \
		--prefix=/usr \
		--with-sysroot=/ \
        --with-arch=i686 \
		--with-build-sysroot="${SYSROOT_DIR}" \
		--disable-werror \
		--enable-default-execstack=no; \
	make -j$(nproc); \
	DESTDIR="${SYSROOT_DIR}" make install-strip


FROM hosted-binutils AS hosted-gcc

ARG GCC_VERSION=16.2.0
ARG GCC_URL="https://ftp.gnu.org/gnu/gcc/gcc-$GCC_VERSION/gcc-$GCC_VERSION.tar.xz"
ARG GCC_BASE="gcc-$GCC_VERSION"
ARG GCC_PATCH="patch_gcc.diff"

RUN curl $GCC_URL -o $GCC_BASE.tar.xz; \
    tar xf $GCC_BASE.tar.xz $GCC_BASE

COPY $GCC_PATCH /src

RUN patch -p1 -d $GCC_BASE < $GCC_PATCH

ENV PATH=$TOOLCHAIN_DIR/usr/bin:$PATH

RUN (cd $GCC_BASE; ./contrib/download_prerequisites)

COPY patch_gcc2.diff /src
RUN patch -p1 -d $GCC_BASE < patch_gcc2.diff

RUN --mount=type=cache,id=hosted-gcc-build,target=$GCC_BASE/build,sharing=locked \
    cd $GCC_BASE/build && \
    export gcc_cv_func_mmap_file=no; ../configure  \
		--host=$TARGET \
        --target=$TARGET \
        --with-arch=i686 \
        --prefix=/usr  \
        --with-sysroot=/ \
        --with-build-sysroot="${SYSROOT_DIR}" \
        --enable-languages=c,c++ \
        --enable-threads=posix \
        --disable-multilib \
        --enable-shared \
        --enable-host-shared #&&

RUN --mount=type=cache,id=hosted-gcc-build,target=$GCC_BASE/build,sharing=locked \
        cd $GCC_BASE/build && export gcc_cv_func_mmap_file=no && make -j$(nproc) all-gcc all-target-libgcc # &&
RUN --mount=type=cache,id=hosted-gcc-build,target=$GCC_BASE/build,sharing=locked \
        cd $GCC_BASE/build && DESTDIR="${SYSROOT_DIR}" make install-strip-gcc install-strip-target-libgcc


FROM base
COPY --from=libs ${TOOLCHAIN_DIR} ${TOOLCHAIN_DIR}
COPY --from=libs ${SYSROOT_DIR} ${SYSROOT_DIR}
COPY --from=zig /zig /zig
ENV PATH=${TOOLCHAIN_DIR}/usr/bin:/zig:$PATH
RUN mkdir /mount
WORKDIR /mount
RUN apt install yacc
CMD i686-shadokos-gcc


