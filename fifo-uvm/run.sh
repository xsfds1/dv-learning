#!/usr/bin/env bash
# Standalone entry point for the saved FIFO UVM learning project.
set -euo pipefail

fail() { printf '[FIFO] ERROR: %s\n' "$*" >&2; exit 1; }
usage() {
    printf 'Usage: bash run.sh [run|report|wave] [seed] [fifo_test|fifo_smoke_test|fifo_write_test]\n'
}
if [[ "${1:-}" == -h || "${1:-}" == --help ]]; then
    usage
    exit 0
fi
(( $# <= 3 )) || { usage >&2; exit 2; }
mode="${1:-run}"
seed="${2:-1}"
test_name="${3:-fifo_test}"
case "$mode" in run|report|wave) ;; *) fail 'Unknown mode; use run, report or wave.' ;; esac
[[ "$seed" =~ ^[0-9]+$ ]] || fail 'Seed must contain decimal digits only.'
case "$test_name" in fifo_test|fifo_smoke_test|fifo_write_test) ;; *) fail 'Unknown FIFO test.' ;; esac

source_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
for file in fifo.sv tb_uvm_fifo.sv; do
    [[ -s "$source_dir/$file" ]] || fail "Missing source: $source_dir/$file"
done
command -v vcs >/dev/null 2>&1 || fail 'vcs is not on PATH; load your Linux simulator environment.'
if [[ "$mode" == report ]]; then
    command -v urg >/dev/null 2>&1 || fail 'urg is not on PATH.'
fi
if [[ "$mode" == wave ]]; then
    command -v verdi >/dev/null 2>&1 || fail 'verdi is not on PATH.'
fi

build_root="${FIFO_BUILD_ROOT:-$HOME/vcs_build/dv_learning/fifo_uvm}"
mkdir -p -- "$build_root"
build_root="$(cd -- "$build_root" && pwd -P)"
build_dir="$(mktemp -d "$build_root/${test_name}_seed_${seed}.XXXXXX")"
cd -- "$build_dir"
printf '[FIFO] Test=%s seed=%s mode=%s\n[FIFO] Build directory: %s\n' "$test_name" "$seed" "$mode" "$build_dir"

sources=("$source_dir/fifo.sv" "$source_dir/tb_uvm_fifo.sv")
compile_args=(-full64 -sverilog -timescale=1ns/1ps -ntb_opts uvm-1.2
    -top tb_uvm_fifo "+incdir+$source_dir")
sim_args=("+UVM_TESTNAME=$test_name" "+ntb_random_seed=$seed"
    "+UVM_VERBOSITY=${UVM_VERBOSITY:-UVM_MEDIUM}" -l sim.log)

if [[ "$mode" == report ]]; then
    cm='line+cond+fsm+tgl+branch+assert'
    compile_args+=(-cm "$cm" -cm_dir "$build_dir/simv.vdb")
    sim_args+=(-cm "$cm" -cm_dir "$build_dir/simv.vdb")
fi
if [[ "$mode" == wave ]]; then
    compile_args+=(-debug_access+all -kdb -top fifo_wave_dump)
    cat > fifo_wave_dump.sv <<'SV'
module fifo_wave_dump;
    initial begin
        $fsdbDumpfile("fifo.fsdb");
        $fsdbDumpvars(0, tb_uvm_fifo);
    end
endmodule
SV
    sources+=("$build_dir/fifo_wave_dump.sv")
fi

if ! vcs "${compile_args[@]}" "${sources[@]}" -o simv -l compile.log; then
    fail "Compilation failed; see $build_dir/compile.log"
fi
if ! ./simv "${sim_args[@]}"; then
    fail "Simulator returned failure; see $build_dir/sim.log"
fi
[[ -s sim.log ]] || fail 'Simulation log is missing or empty.'
if grep -Eq '\[SVA\]|^[[:space:]]*(Fatal:|Error:)|^[[:space:]]*UVM_(ERROR|FATAL)[[:space:]]+[^[:space:]:]' sim.log; then
    fail "Error message found; see $build_dir/sim.log"
fi
for severity in ERROR FATAL; do
    grep -Eq "^[[:space:]]*UVM_${severity}[[:space:]]*:[[:space:]]*0[[:space:]]*$" sim.log \
        || fail "Missing zero UVM_$severity summary; see $build_dir/sim.log"
    if grep -Eq "^[[:space:]]*UVM_${severity}[[:space:]]*:[[:space:]]*[1-9][0-9]*[[:space:]]*$" sim.log; then
        fail "Nonzero UVM_$severity summary; see $build_dir/sim.log"
    fi
done
grep -Fq '[SCB] DRAIN PASS' sim.log || fail "Drain check did not complete; see $build_dir/sim.log"
printf '[FIFO] PASS test=%s seed=%s\n[FIFO] Log: %s/sim.log\n' "$test_name" "$seed" "$build_dir"

if [[ "$mode" == report ]]; then
    urg -dir "$build_dir/simv.vdb" -report "$build_dir/cov_report" > urg.log 2>&1 \
        || fail "URG failed; see $build_dir/urg.log"
    report_file="$build_dir/cov_report/dashboard.html"
    [[ -s "$report_file" ]] || fail 'URG did not generate dashboard.html.'
    printf '[FIFO] Report: %s\n' "$report_file"
    if [[ -n "${DISPLAY:-}" ]] && command -v firefox >/dev/null 2>&1; then
        firefox "file://$report_file" > browser.log 2>&1 &
    fi
fi
if [[ "$mode" == wave ]]; then
    [[ -s fifo.fsdb ]] || fail 'No FSDB file; check the VCS/Verdi integration.'
    printf '[FIFO] Waveform: %s/fifo.fsdb\n' "$build_dir"
    verdi -dbdir "$build_dir/simv.daidir" -ssf "$build_dir/fifo.fsdb"
fi
