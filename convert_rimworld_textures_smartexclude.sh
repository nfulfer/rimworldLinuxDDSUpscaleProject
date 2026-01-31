#!/bin/bash

COMPRESSONATOR="$HOME/compressonatorcli/compressonatorcli"

# --- Steam autodetect ---
if [[ -d "$HOME/.steam/debian-installation/steamapps/workshop/content/294100" ]]; then
    BASE="$HOME/.steam/debian-installation/steamapps/workshop/content/294100"
elif [[ -d "$HOME/.steam/steam/steamapps/workshop/content/294100" ]]; then
    BASE="$HOME/.steam/steam/steamapps/workshop/content/294100"
elif [[ -d "$HOME/.var/app/com.valvesoftware.Steam/data/Steam/steamapps/workshop/content/294100" ]]; then
    BASE="$HOME/.var/app/com.valvesoftware.Steam/data/Steam/steamapps/workshop/content/294100"
else
    echo "ERROR: RimWorld Workshop not found"
    exit 1
fi

if [[ ! -x "$COMPRESSONATOR" ]]; then
    echo "ERROR: CompressonatorCLI not found"
    exit 1
fi

export COMPRESSONATOR BASE

# --- Error logging ---
ERROR_LOG="$BASE/convert_errors.log"
: > "$ERROR_LOG"
export ERROR_LOG

# --- ImageMagick command detection ---
if command -v magick >/dev/null 2>&1; then
    IM_CMD="magick"
elif command -v convert >/dev/null 2>&1; then
    IM_CMD="convert"
else
    echo "ERROR: ImageMagick not found (need magick or convert)"
    exit 1
fi

export IM_CMD

# --- GPU detection ---
GPU=$(lspci | grep -Ei "vga|3d")
if echo "$GPU" | grep -qi amd; then GPU_VENDOR="AMD"
elif echo "$GPU" | grep -qi nvidia; then GPU_VENDOR="NVIDIA"
else GPU_VENDOR="NONE"; fi

# --- VRAM ---
VRAM_MB=$(cat /sys/class/drm/card*/device/mem_info_vram_total 2>/dev/null | head -n1 | awk '{print int($1/1024/1024)}')
VRAM_MB=${VRAM_MB:-0}

# --- GPU capability test ---
GPU_OK=0
TEST_PNG=$(find "$BASE" -type f -iname "*.png" -size +512k | head -n1)

if [[ -n "$TEST_PNG" ]]; then
    "$COMPRESSONATOR" -EncodeWith GPU -fd BC7 -nomipmap \
        "$TEST_PNG" /tmp/.compressonator_gpu_test.dds \
        >/dev/null 2>&1 && GPU_OK=1
    rm -f /tmp/.compressonator_gpu_test.dds
fi

# --- Decide mode ---
if [[ "$GPU_VENDOR" != "NONE" && "$GPU_OK" -eq 1 && "$VRAM_MB" -ge 8000 ]]; then
    MODE="HYBRID"
elif [[ "$GPU_VENDOR" != "NONE" && "$GPU_OK" -eq 1 ]]; then
    MODE="GPU"
else
    MODE="CPU"
fi

echo "GPU: $GPU_VENDOR"
echo "VRAM: $VRAM_MB MB"
echo "Mode: $MODE"
echo

# --- Collect PNGs ---
mapfile -t ALL_FILES < <(find "$BASE" -type f -iname "*.png")
FILES=()

for file in "${ALL_FILES[@]}"; do
    size=$(stat -c %s "$file" 2>/dev/null || echo 0)

    # Path exclusions
    [[ "$file" =~ /(UI|Icons|Fonts|Atlas)/ ]] && continue

    # Name exclusions
    [[ "$file" =~ (mask|Mask|normal|Normal|_n\.png) ]] && continue

    # Size exclusion
    (( size < 8192 )) && continue

    FILES+=("$file")
done

TOTAL=${#FILES[@]}
echo "Total textures: $TOTAL"
echo

# --- Progress counter ---
COUNTER=$(mktemp)
echo 0 > "$COUNTER"
trap "rm -f $COUNTER" EXIT
export COUNTER TOTAL

progress() {
    flock "$COUNTER" bash -c '
        n=$(cat "$COUNTER")
        n=$((n+1))
        echo "$n" > "$COUNTER"
        pct=$((100*n/TOTAL))
        printf "\rProgress: %d / %d (%d%%)" "$n" "$TOTAL" "$pct"
    '
}
export -f progress

# --- HYBRID ---
if [[ "$MODE" == "HYBRID" ]]; then
BIG=()
SMALL=()

for file in "${FILES[@]}"; do
    size=$(stat -c %s "$file")

    if (( size > 524288 )); then   # > 512 KB
        BIG+=("$file")
    else
        SMALL+=("$file")
    fi
done

    echo "GPU textures: ${#BIG[@]}"
    echo "CPU textures: ${#SMALL[@]}"
    echo

    # GPU (sequential)
    for file in "${BIG[@]}"; do
        rel="${file#$BASE/}"
        out="$BASE/${rel%.*}.dds"
        mkdir -p "$(dirname "$out")"
        [[ -f "$out" ]] && continue

        tmp=$(mktemp --suffix=.png)

        "$IM_CMD" "$file" -strip -flip "$tmp" && \
        "$COMPRESSONATOR" -EncodeWith GPU -fd BC7 -nomipmap "$tmp" "$out" && \
            progress

        rm -f "$tmp"
    done

    # CPU (parallel)
    printf "%s\0" "${SMALL[@]}" | \
    xargs -0 -P "$(nproc)" -n 1 bash -c '
    file="$1"
    rel="${file#$BASE/}"
    out="$BASE/${rel%.*}.dds"
    mkdir -p "$(dirname "$out")"
    [[ -f "$out" ]] && exit 0

        tmp=$(mktemp --suffix=.png)

        if "$IM_CMD" "$file" -strip -flip "$tmp" && \
           "$COMPRESSONATOR" -EncodeWith CPU -fd BC7 -nomipmap "$tmp" "$out" >/dev/null 2>&1; then
            progress
        else
            echo "[SKIP] $rel" >> "$BASE/convert_errors.log"
            progress
        fi

        rm -f "$tmp"
        exit 0
    ' _

# --- GPU only ---
elif [[ "$MODE" == "GPU" ]]; then
    for file in "${FILES[@]}"; do
        rel="${file#$BASE/}"
        out="$BASE/${rel%.*}.dds"
        mkdir -p "$(dirname "$out")"
        [[ -f "$out" ]] && continue

        tmp=$(mktemp --suffix=.png)

        if "$IM_CMD" "$file" -strip -flip "$tmp" "$tmp" && \
           "$COMPRESSONATOR" -EncodeWith GPU -fd BC7 -nomipmap "$tmp" "$out" >/dev/null 2>&1
        then
            progress
        else
            echo "[GPU SKIP] $rel" >> "$ERROR_LOG"
            progress
        fi

        rm -f "$tmp"
    done

# --- CPU only ---
else
    printf "%s\0" "${FILES[@]}" | \
    xargs -0 -P "$(nproc)" -n 1 bash -c '
        file="$1"
        rel="${file#$BASE/}"
        out="$BASE/${rel%.*}.dds"
        mkdir -p "$(dirname "$out")"
        [[ -f "$out" ]] && exit 0

        tmp=$(mktemp --suffix=.png)

        if "$IM_CMD" "$file" -strip -flip "$tmp" && \
           "$COMPRESSONATOR" -EncodeWith CPU -fd BC7 -nomipmap "$tmp" "$out" >/dev/null 2>&1
        then
            progress
        else
            echo "[SKIP] $rel" >> "$BASE/convert_errors.log"
            progress
        fi

        rm -f "$tmp"
        exit 0
    ' _
fi

echo -e "\nDone."