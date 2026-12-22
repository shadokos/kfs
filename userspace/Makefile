
DOCKER=docker run -v .:/mount -it shadokos-toolchain

BIN_DIR=bin

BINS=$(patsubst %.c,$(BIN_DIR)/%,$(wildcard *.c))

all: $(BIN_DIR) bin/bash bin/dash bin/make $(BINS) busybox

dash/Makefile:
	$(DOCKER) bash -c "cd dash; ./autogen.sh ; CC=/toolchain/usr/bin/i686-shadokos-gcc ./configure --host=/toolchain/usr/bin/i686-shadokos-gcc"

dash/src/dash: dash/Makefile
	$(DOCKER) bash -c "cd dash; make"
	$(DOCKER) strip $@

bin/dash: dash/src/dash
	cp $< $@


make/Makefile:
	$(DOCKER) bash -c "cd make; ./autogen.sh ; CC=/toolchain/usr/bin/i686-shadokos-gcc ./configure --host=i686-shadokos"

make/make: make/Makefile
	$(DOCKER) bash -c "cd make; make"
	$(DOCKER) strip $@

bin/make: make/make
	cp $< $@


bash/Makefile:
	$(DOCKER) bash -c "cd bash; ./autogen.sh ; CC=/toolchain/usr/bin/i686-shadokos-gcc ./configure --host=i686-shadokos --without-bash-malloc bash_cv_getcwd_malloc=yes bash_cv_getenv_redef=no    CFLAGS=\"-g -O2 -DNEED_EXTERN_PC\" bash_cv_func_strchrnul_works=yes ac_cv_func_pselect=no ac_cv_func_select=no"

bash/bash: bash/Makefile
	$(DOCKER) bash -c "cd bash; make"
	$(DOCKER) strip $@

bin/bash: bash/bash
	cp $< $@

bin/%: %.c
	$(DOCKER) i686-shadokos-gcc $< -o $@
	$(DOCKER) strip $@

.PHONY: busybox
busybox:
	$(DOCKER) make -B -C busybox install
	

$(BIN_DIR):
	mkdir $@
