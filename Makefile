BASE_DIR := $(abspath $(dir $(lastword $(MAKEFILE_LIST))))

CMAKE ?= cmake

# Build type of lsext itself: Debug, Release, RelWithDebInfo or MinSizeRel.
# Empty means "keep whatever build/ is configured with" (Release if unconfigured).
# The debug/release/release_dbg_info targets set it for you.
BUILD_TYPE ?=
CMAKE_BUILD_TYPES := Debug Release RelWithDebInfo MinSizeRel
ifneq ($(BUILD_TYPE),)
ifeq ($(filter $(BUILD_TYPE),$(CMAKE_BUILD_TYPES)),)
$(error BUILD_TYPE must be one of: $(CMAKE_BUILD_TYPES))
endif
endif

# The bundled libgit2 is third-party code, so it is always built optimised and
# does not follow BUILD_TYPE (switching lsext between debug and release then
# never rebuilds it). Override with e.g. `make LIBGIT2_BUILD_TYPE=Debug`.
LIBGIT2_BUILD_TYPE ?= Release

# Install prefix, applied at install time: `make install PREFIX=~/.local`.
# Unset means the prefix build/ was configured with (CMake default /usr/local).
PREFIX ?=

LIBGIT2_DIR   := externals/libgit2
LIBGIT2_BUILD := $(LIBGIT2_DIR)/build

# Reads CMAKE_BUILD_TYPE from a CMakeCache.txt (empty if missing).
cached_build_type = $$(sed -n 's/^CMAKE_BUILD_TYPE:[A-Z]*=//p' "$(1)/CMakeCache.txt" 2>/dev/null)

.PHONY: all build configure externals distclean clean release release_dbg_info debug install
.SILENT:

all: release

release:
	$(MAKE) build BUILD_TYPE=Release

debug:
	$(MAKE) build BUILD_TYPE=Debug

release_dbg_info:
	$(MAKE) build BUILD_TYPE=RelWithDebInfo

build: configure
	$(MAKE) -C build

# (Re)configure build/ only when it is missing or its build type differs.
configure: externals
	want="$(BUILD_TYPE)"; have="$(call cached_build_type,build)"; \
	[ -n "$$want" ] || want="$${have:-Release}"; \
	if [ ! -f build/Makefile ] || [ "$$want" != "$$have" ]; then \
		$(CMAKE) -S "$(BASE_DIR)/src" -B build \
			-DCMAKE_BUILD_TYPE="$$want" \
			-DCMAKE_EXPORT_COMPILE_COMMANDS=ON || exit 1; \
	fi

$(LIBGIT2_DIR)/CMakeLists.txt:
	git -C "$(BASE_DIR)" submodule update --init --recursive

externals: $(LIBGIT2_DIR)/CMakeLists.txt
	have="$(call cached_build_type,$(LIBGIT2_BUILD))"; \
	if [ ! -f "$(LIBGIT2_BUILD)/Makefile" ] || [ "$(LIBGIT2_BUILD_TYPE)" != "$$have" ]; then \
		$(CMAKE) -S "$(BASE_DIR)/$(LIBGIT2_DIR)" -B "$(LIBGIT2_BUILD)" \
			-DCMAKE_POLICY_VERSION_MINIMUM=3.10 \
			-DCMAKE_BUILD_TYPE=$(LIBGIT2_BUILD_TYPE) \
			-DBUILD_SHARED_LIBS=OFF \
			-DBUILD_CLAR=OFF \
			-DUSE_NSEC=OFF \
			-DUSE_SSH=OFF \
			-DUSE_HTTPS=OFF \
			-DUSE_NTLMCLIENT=OFF \
			-DUSE_ICONV=OFF \
			-DREGEX_BACKEND=builtin || exit 1; \
	fi
	$(MAKE) -C "$(LIBGIT2_BUILD)"

install: release
	$(CMAKE) --install build $(if $(PREFIX),--prefix "$(abspath $(PREFIX))")

clean:
	if [ -f "$(LIBGIT2_BUILD)/Makefile" ]; then $(MAKE) -C "$(LIBGIT2_BUILD)" clean; fi
	if [ -f build/Makefile ]; then $(MAKE) -C build clean; fi

distclean:
	rm -rf "$(LIBGIT2_BUILD)" build
