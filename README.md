# ungoogled-chromium-portablelinux
Portable Linux (`.AppImage`) packaging for [ungoogled-chromium](https://github.com/ungoogled-software/ungoogled-chromium).

## Downloads
- [Download binaries from GitHub Releases](https://github.com/ungoogled-software/ungoogled-chromium-portablelinux/releases).
- [Download binaries from the Contributor Binaries website](https://ungoogled-software.github.io/ungoogled-chromium-binaries/).

## Building
To build the binary, run `scripts/docker-build.sh` from the repo root.

The `scripts/docker-build.sh` script will:
1. Create a Docker image of a Debian-based building environment with all required packages (llvm, nodejs and distro packages) included.
2. Run `scripts/build.sh` inside the Docker image to build ungoogled-chromium.

Running `scripts/build.sh` directly will not work unless you're running a Debian-based distro and have all necessary dependencies installed. This repo is designed to avoid having to configure the building environment on your Linux installation.

### Packaging
After building, run `scripts/package.sh`. Alternatively, you can run `package/docker-package.sh` to build inside a Docker image.

Either of these scripts will create `tar.xz` and `AppImage` files under `build/`.

### Development
By default, the build script uses tarball. If you need to use a source tree clone, you can run `scripts/docker-build.sh -c` instead. This may be useful if a tarball for a release isn't available yet.

## Build logs
#### How to run ninja -t locally without Chromium's source tree

1. Extract the archive into a dummy directory (simulating out/Default):
``` bash
mkdir -p ~/chromium_graph/out/Default
tar -xzvf chromium_build_log.tar.gz -C ~/chromium_graph/out/Default
```

(The archive contains build.ninja, toolchain.ninja, all obj/**/*.ninja files, .ninja_deps, and .ninja_log.)

2. Run any ninja -t inspection tool directly against that directory using a standard ninja binary:
```bash
cd ~/chromium_graph/out/Default


# Regenerate compile_commands.json (or target-scoped)
ninja -t compdb > compile_commands.json
ninja -t compdb-targets chrome > chrome_compdb.json

# Regenerate all targets, inputs, queries, and commands
ninja -t targets all > ninja_targets.txt

{
    echo "=== INPUTS FOR: chrome ==="
    ninja -t inputs chrome
    echo ""
    echo "=== INPUTS FOR: chromedriver ==="
    ninja -t inputs chromedriver
} > ninja_inputs.txt

# ninja -t query chrome > ninja_queries.txt
sed 's/: [^:]*$//' ./ninja_targets.txt | tr '\n' '\0' | xargs -0 ninja -t query > ninja_queries.txt

ninja -t commands chrome chromedriver > build_commands.txt

# Regenerate header dependencies from .ninja_deps
ninja -t deps > deps.txt
```


## License
BSD-3-Clause. See [LICENSE](LICENSE)
