#!/bin/bash
set -euxo pipefail

clone=false
use_gentoo_source_tar=false
if [[ "${1:-}" == "-c" ]]; then
    clone=true && shift
elif [[ "${1:-}" == "-g" ]]; then
    use_gentoo_source_tar=true && shift
fi
crubit_rev="${1:-""}"

. "/repo/scripts/shared.sh"

setup_paths

if [ "$_prepare_only" = true ]; then
    fetch_sources "$clone" "$use_gentoo_source_tar" "$crubit_rev"
    apply_patches
    apply_domsub
    install_rustup
    write_gn_args
    fix_tool_downloading
    setup_toolchain
    gn_gen
else
    _task_timeout=18000
    export RUSTC_BOOTSTRAP=1
    export RUSTFLAGS+=' -Clink-args=-Wl,-z,origin -Clink-args=-Wl,-rpath,$ORIGIN/../lib'

    cd "$_src_dir"

    set +e
    # Run Ninja build with maximum verbosity, explain logs, and preserved .rsp files
    NINJA_STATUS="[%f/%t | %e s | %p] " timeout -k 5m -s INT "${_task_timeout}"s ninja -v -d explain -d keeprsp -C out/Default chrome chromedriver 2>&1 | tee -a out/Default/ninja_build.log
    rc=$?
    set -e

    if [ "$rc" -eq 0 ]; then
        # Dump GN build graph (default toolchain) and evaluated GN args
        ./out/Default/gn desc out/Default "*" --format=json > out/Default/gn_desc.json
        ./out/Default/gn args out/Default --list > out/Default/gn_args_list.txt

        # Dump the static command list
        ninja -C out/Default -t commands chrome chromedriver > out/Default/build_commands.txt
        ninja -C out/Default -t deps > out/Default/deps.txt

        # Dump all targets and generate compilation database
        ninja -C out/Default -t targets all > out/Default/ninja_targets.txt
        ninja -C out/Default -t compdb > out/Default/compile_commands.json

        # Export the complete transitive input graph for chrome and chromedriver
        {
            echo "=== INPUTS FOR: chrome ==="
            ninja -C out/Default -t inputs chrome
            echo ""
            echo "=== INPUTS FOR: chromedriver ==="
            ninja -C out/Default -t inputs chromedriver
        } > out/Default/ninja_inputs.txt

        # Dump -t query for every target in the build graph
        sed 's/: [^:]*$//' out/Default/ninja_targets.txt | tr '\n' '\0' | xargs -0 ninja -C out/Default -t query > out/Default/ninja_queries.txt

        # Recursively list all generated build files inside out/Default
        ls -lahR out/Default > /tmp/build_files_list.txt
        mv /tmp/build_files_list.txt out/Default/build_files_list.txt
        
        
        # Write all filenames to a list first (avoids ARG_MAX limit)
        (cd out/Default && find * -name "*.ninja" -o -name "*.rsp") > out/Default/archive_files.txt

        # Archive everything together using -T
        tar -czvf "${_out_dir}/chromium_build_log.tar.gz" \
            -C out/Default \
            -T out/Default/archive_files.txt \
            gn_desc.json \
            gn_args_list.txt \
            gn_gen.log \
            gn_trace.json \
            ninja_build.log \
            build_commands.txt \
            deps.txt \
            ninja_targets.txt \
            compile_commands.json \
            ninja_inputs.txt \
            ninja_queries.txt \
            build_files_list.txt \
            args.gn \
            build.ninja.d \
            .ninja_log \
            .ninja_deps
            
            
     
       

        # Remove uncompressed dump files after archiving to free runner disk space
        rm -f out/Default/gn_desc.json \
              out/Default/gn_args_list.txt \
              out/Default/gn_gen.log \
              out/Default/gn_trace.json \
              out/Default/ninja_build.log \
              out/Default/build_commands.txt \
              out/Default/deps.txt \
              out/Default/ninja_targets.txt \
              out/Default/compile_commands.json \
              out/Default/ninja_inputs.txt \
              out/Default/build_files_list.txt \
              out/Default/ninja_queries.txt \
              out/Default/archive_files.txt
    fi

    if [ "${_gha_final}" != "true" ] && [ "$rc" -eq 124 ]; then
        echo "Task timed out after ${_task_timeout}s; continuing in next run."
        echo "status=running" >> "$GITHUB_OUTPUT"
        exit 0
    elif [ "$rc" -eq 0 ] && [ -x "${_out_dir}/chrome" ] && [ -x "${_out_dir}/chromedriver" ]; then
        echo "status=completed" >> "$GITHUB_OUTPUT"
    fi

    exit "$rc"
fi
