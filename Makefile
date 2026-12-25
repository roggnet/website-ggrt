# Site builds. See README.md.

DOCS ?= ../ggrt/docs

.PHONY: build serve dev

# Build into public/ with the released docs.
build:
	./build.sh

# Preview at http://localhost:1313 with the released docs.
serve:
	./build.sh server

# Preview at http://localhost:1313 with a local ggrt checkout's docs.
dev:
	GGRT_DOCS=$(DOCS) ./build.sh server
