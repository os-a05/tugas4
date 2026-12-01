CC = gcc
SRCS = iolib.c banner.c workload.c
CFLAGS = -Wall -Wextra
MAIN = run
VARIANT = mini_fuse

FUSE_CFLAGS = $(shell pkg-config --cflags fuse3)
FUSE_LIBS = $(shell pkg-config --libs fuse3)
MOUNTPOINT = $(HOME)/mnt-mini-fuse
CACHE = direct_io

.PHONY: all mount smoke-test unmount clean

all : $(MAIN) $(VARIANT)

$(VARIANT): mini_fuse.c
	$(CC) $(CFLAGS) $(FUSE_CFLAGS) $< -o $@ $(FUSE_LIBS)

mount: $(VARIANT)
	mkdir -p "$(MOUNTPOINT)"
	./mini_fuse --cache "$(CACHE)" "$(MOUNTPOINT)" -f

smoke-test:
	ls -la "$(MOUNTPOINT)"
	cat "$(MOUNTPOINT)/hello.txt"
	head -c 64 "$(MOUNTPOINT)/random.bin" | od -An -tx1

unmount:
	fusermount3 -u "$(MOUNTPOINT)"

$(MAIN): $(SRCS)
	$(CC) $^ -o $@

clean:
	@echo "Cleaning Files: $(MAIN) $(VARIANT) "
	@rm -f $(MAIN) $(VARIANT)



