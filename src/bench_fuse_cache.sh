#!/usr/bin/env bash

set -e

usage() {
    echo "Cara Pemakaian: $0 -p <program_fuse> -m <mountpoint_fuse> -a <dir_media_a> -n <iterasi_io>";
    exit 1
}

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG="$SCRIPT_DIR/../logs/operation.log"
FUSE_PROGRAM=""
FUSE_MOUNTPOINT=""
MEDIA_A=""
IO_ITERATION=1

while getopts ":p:m:a:n:h" opt; do
    case "$opt" in 
        p) FUSE_PROGRAM="$OPTARG" ;;
        m) FUSE_MOUNTPOINT="$OPTARG" ;;
        a) MEDIA_A="$OPTARG" ;;
        n) IO_ITERATION="$OPTARG" ;;
        h) usage ;;
        :) echo "Error: Opsi $OPTARG membutuhkan argumen";
           usage ;;
        \?) echo "Error: Opsi $OPTARG tidak dikenali";
            usage;;
    esac
done

if [ -z "$FUSE_PROGRAM" ] || [ -z "$FUSE_MOUNTPOINT" ] || [ -z "$MEDIA_A" ]; then
    echo "Error: opsi -p, -m, dan -a harus diisi";
    usage
fi

if [ ! -f "$FUSE_PROGRAM" ]; then
    echo "Error: Program FUSE tidak ditemukan";
    exit 1
fi

if [ ! -d "$FUSE_MOUNTPOINT" ]; then
    echo "Error: Direktori untuk memasang FUSE tidak ditemukan";
    exit 1
fi

if ! [[ "$IO_ITERATION" =~ ^[0-9]+$ ]] || [ "$IO_ITERATION" -lt 1 ]; then
    echo "Error: nilai -n harus bilangan bulat positif (diberikan: '$IO_ITERATION').";
    exit 1
fi

# ----------------------------------
# Penyiapan File untuk I/O Operation
# ----------------------------------
measure_latency() {
    local path="$1"
    local total_ns
    local total_ms average_ms

    local start end
    start=$(date +%s%N)
    for ((i = 1; i<=$IO_ITERATION; i++)); do
        cat "$path" > /dev/null
    done
    end=$(date +%s%N)

    total_ns=$(( end-start ))

    total_ms=$(awk "BEGIN {
        printf \"%.2f\", $total_ns / 1000000
    }")

    average_ms=$(awk "BEGIN {
        printf \"%.2f\", $total_ns / $IO_ITERATION / 1000000
    }")

    echo "Total latency (ms): ${total_ms} ms"
    echo "Average latency (ms): ${average_ms} ms"
}

count_callback() {
    local total_callback=$(grep -c "CALLBACK read path=$2 " "$1" || true)
    echo "Total callback .read: $total_callback kali dari $IO_ITERATION kali iterasi operasi I/O"
}


# -----------------------
# Melakukan I/O pada FUSE
# -----------------------
io_benchmark_fuse() {
    local mode="$1"

    mkdir -p "$(dirname "$LOG")"
    : > "$LOG"

    "$FUSE_PROGRAM" --cache "$mode" "$FUSE_MOUNTPOINT" -f >> "$LOG" 2>&1 &
    local pid="$!"
    
    for _ in $(seq 1 50); do
        mountpoint -q "$FUSE_MOUNTPOINT" && break
        sleep 0.1
    done
    mountpoint -q "$FUSE_MOUNTPOINT" || { echo "Error: mount gagal"; exit 1; }

    mkdir -p "$MEDIA_A"
    for f in hello.txt random.bin; do
        [ -f "$MEDIA_A/$f" ] || cp "$FUSE_MOUNTPOINT/$f" "$MEDIA_A/$f"  
    done

    : > "$LOG"

    # File hello.txt
    echo "File: hello.txt"
    measure_latency $FUSE_MOUNTPOINT/hello.txt
    count_callback $LOG "/hello.txt"

    echo

    # File random.bin
    echo "File: random.bin"
    measure_latency $FUSE_MOUNTPOINT/random.bin
    count_callback $LOG "/random.bin"

    fusermount -u "$FUSE_MOUNTPOINT"
    wait "$pid" 2>/dev/null || true
}


# --------------------------
# Melakukan I/O pada Media A
# --------------------------
io_benchmark_media_a() {
    for f in hello.txt random.bin; do
        echo "File: $f"
        measure_latency "$MEDIA_A/$f"
        echo
    done
}


# ------------------
# Memulai Eksperimen
# ------------------
echo "========== DIRECT IO =========="
io_benchmark_fuse direct_io

echo
echo "========== KERNEL CACHE =========="
io_benchmark_fuse kernel_cache

echo
echo "========== MEDIA A =========="
io_benchmark_media_a