.PHONY: build prepare selftest test test-arm clean

build:
	bash scripts/build.sh

prepare:
	bash scripts/prepare-data.sh

selftest: build
	bash scripts/selftest.sh

test: build prepare
	bash scripts/test-local.sh

test-arm: build prepare
	bash scripts/test-local.sh --arm

clean:
	rm -rf dist package/x86_64 package/aarch64
