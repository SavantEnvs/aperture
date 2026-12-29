#!/usr/bin/env bash
#
# mayhem/build.sh — builds the go-fuzz libFuzzer harnesses (mayhem/harnesses/*) as ASan
# libFuzzer binaries (go-fuzz-build -libfuzzer + clang link) and the unit-test binaries that
# mayhem/test.sh runs. Air-gapped re-runnable: modules resolve from the in-image cache first
# (SPEC §6.5).
set -euo pipefail

[ -n "${SOURCE_DATE_EPOCH:-}" ] || unset SOURCE_DATE_EPOCH

: "${CC:=clang}" ; : "${CXX:=clang++}" ; : "${LIB_FUZZING_ENGINE:=-fsanitize=fuzzer}"
# OSS-Fuzz Go path is ASan-only for the libFuzzer link.
: "${SANITIZER_FLAGS=-fsanitize=address}"
: "${MAYHEM_JOBS:=$(nproc)}"
export CC CXX LIB_FUZZING_ENGINE SANITIZER_FLAGS MAYHEM_JOBS
: "${GO_DEBUG_FLAGS:=-g -gdwarf-3}"
: "${SRC:=/mayhem}"

export GOFLAGS="${GOFLAGS:--mod=mod}"
export GOPROXY="${GOPROXY:-file://$(go env GOMODCACHE)/cache/download,https://proxy.golang.org,direct}"

cd "$SRC"
go version
go get github.com/dvyukov/go-fuzz/go-fuzz-dep

# mayhem/build/ is gitignored by upstream's `build/` rule, so `git clean -ffdX` removes it.
OUT="$SRC/mayhem/build"
mkdir -p "$OUT"

# The pinned go-fuzz-build already emits LLVMFuzzerInitialize (waits for the Go runtime) in
# its archive, so the template shim go_runtime_ready.c would be a duplicate symbol. Instead a
# DWARF-3 anchor object is linked first (SPEC §6.2 item 10) and cgo C is built DWARF-3 too.
export CGO_CFLAGS="${CGO_CFLAGS:-} $GO_DEBUG_FLAGS"
ANCHOR_O="$OUT/dwarf_anchor.o"
$CC $GO_DEBUG_FLAGS -c "$SRC/mayhem/dwarf_anchor.c" -o "$ANCHOR_O"
LSAN_O="$OUT/lsan_off.o"
$CXX $SANITIZER_FLAGS $GO_DEBUG_FLAGS -c "$SRC/mayhem/lsan_off.cc" -o "$LSAN_O"

for TARGET in aperture policy_yaml classifier selector gob port_map checkhttp; do
  echo "=== building $TARGET (go-fuzz-build -libfuzzer) ==="
  (
    # -preserve: go-fuzz-build's stdlib instrumentation chokes on crypto/internal/bigmod (go>=1.22: "misplaced compiler directive")
    cd "$SRC/mayhem/harnesses/$TARGET"
    go-fuzz-build -libfuzzer -preserve=crypto/internal/bigmod -o "$OUT/$TARGET.a"
  )
  $CXX $SANITIZER_FLAGS $LIB_FUZZING_ENGINE $GO_DEBUG_FLAGS "$ANCHOR_O" "$LSAN_O" \
      "$OUT/$TARGET.a" -o "$SRC/$TARGET"
  # No `grep -q`: under pipefail nm would die of SIGPIPE.
  nm "$SRC/$TARGET" | grep ' T LLVMFuzzerInitialize$' >/dev/null \
    || { echo "build.sh: LLVMFuzzerInitialize missing from $SRC/$TARGET" >&2; exit 1; }
  echo "built $SRC/$TARGET"
done

# Functional suite, NORMAL flags (no sanitizers): pre-built test binaries that test.sh runs, one per
# package in mayhem/test-packages.txt (the offline unit-test packages under pkg/ and extensions/;
# operator/ is excluded: its suites need envtest's kube-apiserver/etcd).
echo "=== building unit-test binaries ==="
mkdir -p "$OUT/tests"
while read -r pkg; do
  case "$pkg" in ""|"#"*) continue;; esac
  # Named <dir>/<last element>.test like `go test` does: some suites derive env names from argv[0].
  go test -c -o "$OUT/tests/$pkg/$(basename "$pkg").test" "./$pkg"
done < "$SRC/mayhem/test-packages.txt"
echo "build.sh complete"
