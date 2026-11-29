#!/usr/bin/env bash
# Quickshell's QML (config/quickshell), on a copy of it: the imports (qml_imports.py), then every file compiled
# by Quickshell itself. Nothing is shown or started: the types are only loaded. Compiling needs the desktop
# (Quickshell has no panels without Wayland): skipped elsewhere.

set -uo pipefail

dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo="$(cd "$dir/../.." && pwd)"

work=$(mktemp -d)
pid=""
cleanup() {
    [[ -n $pid ]] && kill "$pid" 2>/dev/null && wait "$pid" 2>/dev/null
    rm -rf "$work"
}
trap cleanup EXIT

status=0
python3 -I "$dir/qml_imports.py" "$repo/config/quickshell" || status=1

if [[ -z ${WAYLAND_DISPLAY:-} ]] || ! command -v qs >/dev/null; then
    echo "  compiling skipped: no Wayland session, or no Quickshell"
    exit $status
fi

cp -a "$repo/config/quickshell" "$work/shell"
cd "$work/shell" || exit 1

# a root that imports every folder (Quickshell only registers those its root reaches) and compiles every file
mapfile -t files < <(find . -name '*.qml' -printf '%P\n' | sort)
{
    echo "import Quickshell"
    echo "import QtQuick"
    for f in "${files[@]}"; do
        [[ $f == */* ]] && dirname "$f" | tr / .
    done | sort -u | sed 's/^/import qs./'
    echo "ShellRoot {"
    echo "    Component.onCompleted: {"
    printf '        const files = [%s];\n' "$(printf '"%s",' "${files[@]}")"
    cat <<'EOF'
        let failed = 0;
        for (const f of files) {
            const c = Qt.createComponent(Qt.resolvedUrl(f));
            if (c.status === Component.Error) {
                failed++;
                console.log("COMPILE", c.errorString());
            }
        }
        console.log("COMPILED", files.length, "FAILED", failed);
    }
}
EOF
} >zz-compile.qml

# its own state and cache folders, so none is left in the home for this path
XDG_STATE_HOME="$work/state" XDG_CACHE_HOME="$work/cache" qs -p "$PWD/zz-compile.qml" >"$work/log" 2>&1 &
pid=$!
for ((i = 0; i < 150; i++)); do
    grep -qE 'COMPILED|Failed to load configuration' "$work/log" && break
    kill -0 "$pid" 2>/dev/null || break
    sleep 0.2
done

if ! grep -q "COMPILED ${#files[@]} FAILED 0" "$work/log"; then
    grep -E 'COMPILE|ERROR|caused by' "$work/log" || cat "$work/log"
    status=1
fi
exit $status
