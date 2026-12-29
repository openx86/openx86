#!/usr/bin/env bash
# Install native GUI and CJK font dependencies for Linux / WSLg.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"
SUDO=""
if [[ "$(id -u)" -ne 0 ]]; then
    SUDO="sudo"
fi

INSTALL_TOOLCHAIN=1
for arg in "$@"; do
    case "${arg}" in
        --no-toolchain) INSTALL_TOOLCHAIN=0 ;;
        *) echo "Unknown option: ${arg}" >&2; exit 2 ;;
    esac
done

need_packages=()
if ! python3 -c 'import PyQt5' >/dev/null 2>&1; then
    need_packages+=(python3-pyqt5)
fi
if ! python3 -c 'import PIL' >/dev/null 2>&1; then
    need_packages+=(python3-pil)
fi
if ! command -v fc-list >/dev/null 2>&1 || [[ -z "$(fc-list :lang=zh 2>/dev/null)" ]]; then
    need_packages+=(fonts-noto-cjk fontconfig)
fi
if [[ "${INSTALL_TOOLCHAIN}" == "1" ]] && ! command -v verilator >/dev/null 2>&1; then
    need_packages+=(verilator build-essential)
fi
if [[ "${INSTALL_TOOLCHAIN}" == "1" ]] && [[ ! -r /usr/include/zlib.h ]]; then
    need_packages+=(zlib1g-dev)
fi

need_pip=()
if ! command -v ffmpeg >/dev/null 2>&1 && ! python3 -c 'import imageio_ffmpeg' >/dev/null 2>&1; then
    # imageio-ffmpeg bundles a static ffmpeg binary used for MP4 export.
    need_pip+=(imageio-ffmpeg)
fi

if [[ "${#need_packages[@]}" -eq 0 && "${#need_pip[@]}" -eq 0 ]]; then
    echo "[install_deps] all dependencies already satisfied."
    exit 0
fi

if [[ "${#need_packages[@]}" -gt 0 ]]; then
    echo "[install_deps] installing: ${need_packages[*]}"
    if [[ -n "${SUDO}" ]]; then
        echo "[install_deps] sudo may ask for your password."
    fi
    ${SUDO} apt-get update -qq
    DEBIAN_FRONTEND=noninteractive ${SUDO} apt-get install -y -qq "${need_packages[@]}"
fi
if [[ "${#need_pip[@]}" -gt 0 ]]; then
    echo "[install_deps] installing Python packages: ${need_pip[*]}"
    if ! python3 -m pip install --user --break-system-packages -q "${need_pip[@]}" 2>/dev/null; then
        python3 -m pip install --user -q "${need_pip[@]}"
    fi
fi
echo "[install_deps] done. Repository: ${ROOT_DIR}"
