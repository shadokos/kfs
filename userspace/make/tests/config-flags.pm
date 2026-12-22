# This is a -*-perl-*- script
#
# Set variables that were defined by configure, in case we need them
# during the tests.

%CONFIG_FLAGS = (
    AM_LDFLAGS      => '-Wl,--export-dynamic',
    AR              => 'i686-shadokos-ar',
    CC              => '/toolchain/usr/bin/i686-shadokos-gcc',
    CFLAGS          => '-g -O2',
    CPP             => '/toolchain/usr/bin/i686-shadokos-gcc -E',
    CPPFLAGS        => '',
    GUILE_CFLAGS    => '',
    GUILE_LIBS      => '',
    LDFLAGS         => '',
    LIBS            => '',
    USE_SYSTEM_GLOB => 'no'
);

1;
