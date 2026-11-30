#!/bin/sh
# The clipboard panel's image previews (services/capture/ClipHistory.qml), in the cache folder given, which only the
# user can read: they show what was copied.
#
#   clip-thumbs.sh make <folder> <id> <ext>   the preview of an entry, <folder>/<id>.thumb.<ext>
#   clip-thumbs.sh prune <folder> [id...]     deletes everything but the previews of these entries

set -eu
umask 077

action=$1 cache=$2
shift 2
mkdir -p "$cache"
chmod 700 "$cache"

case $action in
    make)
        thumb="$cache/$1.thumb.$2"
        [ -s "$thumb" ] && exit 0
        original="$cache/$1.original.$2"
        trap 'rm -f "$original"' EXIT
        clipvault get "$1" >"$original"
        # without ImageMagick, the image itself
        magick "$original" -thumbnail '256x256>' "$thumb" 2>/dev/null || cp -f "$original" "$thumb"
        ;;
    prune)
        for f in "$cache"/*; do
            name=${f##*/}
            case $name in
                # a preview, or one being made
                *.thumb.* | *.original.*)
                    case " $* " in *" ${name%%.*} "*) continue ;; esac
                    ;;
            esac
            rm -f -- "$f"
        done
        ;;
esac
