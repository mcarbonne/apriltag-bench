#!/bin/sh
# Helper script to build and run apriltag_bench against apriltag checkouts.
#
#   ./bench.sh run <apriltag> [-- <apriltag_bench args>]
#   ./bench.sh compare <apriltag_a> <apriltag_b> [-- <apriltag_bench args>]
#   ./bench.sh verify [<apriltag>]     (check the scene hashes and the reference detections)
#   ./bench.sh reference [<apriltag>]  (regenerate the reference detections)
#   ./bench.sh mosaic [<apriltag>]     (regenerate the images of the README, needs ImageMagick)
#   ./bench.sh clean                   (delete .cache: builds and fetched sources)
#
# verify, reference and mosaic use AprilRobotics/apriltag master by default.
# <apriltag> is a local directory, or a git URL with an optional branch, tag or
# full commit hash (https://github.com/AprilRobotics/apriltag#v3.4.5), fetched
# again at each call. compare runs 3 rounds (-r 3); change it with -- -r <n>.
set -eu

ROOT=$(cd "$(dirname "$0")" && pwd)
CACHE="$ROOT/.cache"
REFERENCE="$ROOT/data/apriltag_bench_reference.txt"
UPSTREAM=https://github.com/AprilRobotics/apriltag
JOBS=$(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo 4)

usage() {
    sed -n '2,14p' "$0" | sed 's/^# \{0,1\}//'
    exit 1
}

die() {
    echo "error: $*" >&2
    exit 1
}

# Print the directory of apriltag checkout $1: itself, or a fresh shallow fetch
# under .cache/src if it is a git URL (url[#branch|tag|full-commit-hash]).
resolve() {
    case "$1" in
        *://*)
            url=${1%%#*}
            ref=HEAD
            case "$1" in *"#"*) ref=${1#*#} ;; esac
            dst="$CACHE/src/$(printf %s "$1" | tr -c 'A-Za-z0-9._-' '_')"
            echo "fetching $1..." >&2
            rm -rf "$dst"
            # init + fetch (rather than clone --branch) also accepts a commit hash
            git init -q "$dst" >&2
            git -C "$dst" fetch -q --depth 1 "$url" "$ref" >&2 || die "cannot fetch $1"
            git -C "$dst" -c advice.detachedHead=false checkout -q FETCH_HEAD >&2
            echo "$dst"
            ;;
        *)
            echo "$1"
            ;;
    esac
}

# Build apriltag_bench against the apriltag checkout $1, in build directory $2.
build_dir() {
    [ -d "$1" ] || die "directory not found: $1"
    src=$(cd "$1" && pwd)
    echo "building $1..." >&2
    cmake -S "$ROOT" -B "$2" -DCMAKE_BUILD_TYPE=Release -DAPRILTAG_SRC_DIR="$src" >/dev/null
    cmake --build "$2" -j"$JOBS" >/dev/null
}

[ $# -ge 1 ] || usage
cmd="$1"
shift
case "$cmd" in run|compare) [ $# -ge 1 ] || usage ;; esac

case "$cmd" in
    run)
        dir=$(resolve "$1"); shift
        [ $# -gt 0 ] && [ "$1" = "--" ] && shift
        bdir="$CACHE/build-run"
        build_dir "$dir" "$bdir"
        exec "$bdir/bin/apriltag_bench" "$@"
        ;;
    verify)
        bdir="$CACHE/build-run"
        dir=$(resolve "${1:-$UPSTREAM}")
        build_dir "$dir" "$bdir"
        exec "$bdir/bin/apriltag_bench" --verify "$REFERENCE"
        ;;
    compare)
        [ $# -ge 2 ] || usage
        name_a="$1"; name_b="$2"
        dir_a=$(resolve "$1"); dir_b=$(resolve "$2"); shift 2
        [ $# -gt 0 ] && [ "$1" = "--" ] && shift
        build_dir "$dir_a" "$CACHE/build-a"
        build_dir "$dir_b" "$CACHE/build-b"
        before="$CACHE/before.txt"
        echo "benchmarking before: $name_a" >&2
        "$CACHE/build-a/bin/apriltag_bench" -r 3 "$@" --save "$before" >/dev/null
        echo "benchmarking after:  $name_b" >&2
        exec "$CACHE/build-b/bin/apriltag_bench" -r 3 "$@" --compare "$before"
        ;;
    reference)
        dir=$(resolve "${1:-$UPSTREAM}")
        bdir="$CACHE/build-run"
        build_dir "$dir" "$bdir"
        exec "$bdir/bin/apriltag_bench" --save-reference "$REFERENCE"
        ;;
    mosaic)
        command -v montage >/dev/null || die "ImageMagick (montage) is required"
        dir=$(resolve "${1:-$UPSTREAM}")
        bdir="$CACHE/build-run"
        out="$CACHE/mosaic"
        build_dir "$dir" "$bdir"
        rm -rf "$out"
        "$bdir/bin/apriltag_bench" -i 1 -T 0 -o "$out" --draw >/dev/null
        mkdir -p "$ROOT/doc"
        # all the scenes
        montage -label '%t' "$out"/*.pgm -tile 6x -geometry 384x216+4+4 \
            -background '#222' -fill white -quality 85 "$ROOT/doc/scenes.jpg"
        # a few scenes with their detections drawn
        set --
        for n in many_tags_fhd tag16h5_fhd tiny_tags_fhd low_contrast_fhd dark25_noise16_fhd bright800_noise16_fhd; do
            set -- "$@" -label "$n" "$out/${n}_detections.ppm"
        done
        montage "$@" -tile 3x -geometry 640x360+4+4 \
            -background '#222' -fill white -quality 85 "$ROOT/doc/detections.jpg"
        echo "written: doc/scenes.jpg doc/detections.jpg"
        ;;
    clean)
        rm -rf "$CACHE"
        ;;
    *)
        usage
        ;;
esac
