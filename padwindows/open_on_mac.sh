#!/bin/bash
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
source_dir="$here/../build/PadWindows/App"
edition="${1:-jit}"
mode="${2:-open}"
run=43942792696

if [[ "$mode" != open && "$mode" != --prepare-only ]] || [[ $# -gt 2 ]]; then
    printf 'Use bash PadWindows/open_on_mac.sh [jit|se] [--prepare-only]\n' >&2
    exit 1
fi

case "$edition" in
    jit) sysroot="ios-arm64" ;;
    se) sysroot="ios-tci-arm64" ;;
    *) printf 'Use bash PadWindows/open_on_mac.sh [jit|se]\n' >&2; exit 1 ;;
esac

if [[ "$(uname -s)" != Darwin ]]; then
    printf 'Run this script on the Mac with Xcode.\n' >&2
    exit 1
fi
command -v python3 >/dev/null
command -v git >/dev/null
xcrun --find swiftc >/dev/null
python3 "$here/prepare.py" --destination "$source_dir"

if [[ ! -d "$source_dir/sysroot-$sysroot/Frameworks" ]]; then
    command -v gh >/dev/null || {
        printf 'Install GitHub CLI with brew install gh, then run gh auth login.\n' >&2
        exit 1
    }
    gh auth status >/dev/null 2>&1 || {
        printf 'Authenticate GitHub CLI to download the UTM sysroot.\n' >&2
        exit 1
    }
    staging="$(mktemp -d -t padwindows-deps)"
    trap 'rm -rf -- "$staging"' EXIT
    gh run download "$run" --repo utmapp/UTM --name "Sysroot-$sysroot" --dir "$staging"
    tar -xzf "$staging/sysroot.tgz" -C "$staging"
    test -d "$staging/sysroot-$sysroot/Frameworks"
    mv "$staging/sysroot-$sysroot" "$source_dir/"
fi

if [[ "$mode" == --prepare-only ]]; then
    exit 0
fi

if [[ ! -f "$source_dir/CodeSigning.xcconfig" ]]; then
    cp "$source_dir/CodeSigning.xcconfig.sample" "$source_dir/CodeSigning.xcconfig"
fi
printf 'Edit CodeSigning.xcconfig with your Team ID and bundle prefix.\n'
if [[ "$edition" == jit ]]; then
    printf 'Select scheme iOS and the physical iPad. Run with Debug executable enabled.\n'
else
    printf 'Select scheme iOS-SE and the physical iPad, then Run.\n'
fi
open "$source_dir/CodeSigning.xcconfig"
open "$source_dir/UTM.xcodeproj"
