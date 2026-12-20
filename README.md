# apriltag-bench

Reproducible speed and accuracy benchmark for [AprilRobotics/apriltag](https://github.com/AprilRobotics/apriltag).

`apriltag_bench` renders 43 deterministic synthetic scenes (VGA to 4K, 0 to 80 tags, tiny tags, uniform/gradient/cluttered/square-rich backgrounds, low contrast, blur, noise 0–40, under- and over-exposure, and all 9 AprilTag families). It uses `splitmix64`, integer arithmetic, IEEE-754 basic operations (`-ffp-contract=off`), and FNV-1a hashes so every scene is bit-identical across platforms.

It is built and run through `bench.sh` (Linux, macOS, WSL; needs `cmake`, a C compiler and `git`).

![The 43 synthetic scenes](doc/scenes.jpg)

Detections can be drawn over the scenes (`--draw`): green is a correct detection, red a false positive, yellow a ground-truth tag that was missed.

![Detections drawn over a few scenes](doc/detections.jpg)

## Usage

```sh
# Benchmark a local apriltag checkout
./bench.sh run ../apriltag
./bench.sh run ../apriltag -- -s many,4k -v

# Check the scene hashes and the reference detections
./bench.sh verify              # against AprilRobotics/apriltag master
./bench.sh verify ../apriltag  # against a local checkout

# Compare two local checkouts
./bench.sh compare ../apriltag-before ../apriltag-after
./bench.sh compare ../apriltag-before ../apriltag-after -- -r 5 -s 4k
```

A checkout can also be a git URL, with an optional `#<branch>`, `#<tag>` or `#<full commit hash>`; it is fetched again at each call:

```sh
./bench.sh compare https://github.com/AprilRobotics/apriltag ../apriltag
./bench.sh compare https://github.com/AprilRobotics/apriltag#v3.4.5 https://github.com/<you>/apriltag#my-branch
./bench.sh compare https://github.com/AprilRobotics/apriltag#v3.4.5 https://github.com/AprilRobotics/apriltag#4378acf10739a06785e599ff2eeb922471cf5963
```

To compare two local branches (or a GitHub PR) of one repository, check the other one out with `git worktree`:

```sh
git -C ../apriltag fetch origin pull/<PR>/head:pr-<PR>   # only for a PR
git -C ../apriltag worktree add ../apriltag-pr pr-<PR>
./bench.sh compare ../apriltag ../apriltag-pr
```

Builds, fetched sources and temporary outputs are stored under `.cache/` (rebuilt incrementally at each call); `./bench.sh clean` deletes it. `compare` runs 3 rounds (`-r 3`); change it with `-- -r <n>`.

The comparison ends with two summaries: `TOTAL` is the ratio of the summed times, dominated by the slowest scenes (4K); `GEOMEAN` is the geometric mean of the per-image speedups, where every scene weighs the same.

`compare` times the first checkout completely, then the second one: on a machine whose speed drifts (thermal throttling, background load), confirm small differences by swapping the two directories.

## `apriltag_bench` options

Everything after `--` is passed to `apriltag_bench`:

```sh
./bench.sh run ../apriltag -- --help               # all the options
./bench.sh run ../apriltag -- --list               # list scenes
./bench.sh run ../apriltag -- -s many,4k -v        # filter scenes and print per-stage timings
./bench.sh run ../apriltag -- -o scenes/ --draw    # dump scenes (.pgm/.txt) and detection overlays (.ppm/.txt)
./bench.sh run ../apriltag -- my_image.jpg -f tag16h5    # benchmark your own image(s)
```

A scene whose rendering differs from its reference hash is reported (with the hash it got) and marked `!`.

## Reference detections

`data/apriltag_bench_reference.txt` stores the reference detections checked by `./bench.sh verify` (same tags, same hamming distance, corners within 0.001 px). Lines starting with `#` are ignored by `--verify` / `--compare`, and the file header records the corresponding `AprilRobotics/apriltag` commit.

To regenerate it after an intentional detection change:

```sh
./bench.sh reference
```

Like `verify`, it uses `AprilRobotics/apriltag` master by default, so that the reference matches what the CI checks.

The file only changes when the detections do (each image is detected once, no times are written). Its header records the apriltag commit of the build (`-dirty` if the checkout has local changes).

## README images

`doc/scenes.jpg` and `doc/detections.jpg` are regenerated with (needs ImageMagick):

```sh
./bench.sh mosaic
```

## License

MIT — see [LICENSE](LICENSE).
