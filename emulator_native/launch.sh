#!/usr/bin/env bash
# Launch the OpenX86 native Qt GUI in Linux / WSLg, with dependency auto-check.
set -euo pipefail

NATIVE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT_DIR="${NATIVE_DIR}/scripts"
ROOT_DIR="$(cd "${NATIVE_DIR}/.." && pwd)"

DISTRO=""
DO_INSTALL=0
AUTO_INSTALL=1
FORWARD=()
while [[ $# -gt 0 ]]; do
    case "$1" in
        --distro)
            DISTRO="${2:-}"
            shift 2
            ;;
        --install)
            DO_INSTALL=1
            shift
            ;;
        --no-install)
            AUTO_INSTALL=0
            shift
            ;;
        *)
            FORWARD+=("$1")
            shift
            ;;
    esac
done

# When invoked from Windows with an explicit distro, re-enter the requested WSL distro.
if [[ -n "${DISTRO}" ]] && command -v wsl.exe >/dev/null 2>&1 && [[ -z "${WSL_DISTRO_NAME:-}" ]]; then
    WSL_ROOT="$(wsl.exe -e wslpath -a -u "${ROOT_DIR}" | tr -d '\r')"
    exec wsl.exe -d "${DISTRO}" -e bash -lc "cd $(printf '%q' "${WSL_ROOT}") && exec ./emulator_native/launch.sh $(printf '%q ' "${FORWARD[@]}")"
fi

if [[ "${DO_INSTALL}" == "1" ]]; then
    exec bash "${SCRIPT_DIR}/install_deps.sh"
fi

# Prefer WSLg display when inside WSL and DISPLAY is unset.
if [[ -z "${DISPLAY:-}" && -z "${WAYLAND_DISPLAY:-}" && -S /tmp/.X11-unix/X0 ]]; then
    export DISPLAY=:0
fi

if [[ -z "${DISPLAY:-}" && -z "${WAYLAND_DISPLAY:-}" ]]; then
    echo "[launch] ERROR: no GUI display detected." >&2
    echo "  - Windows 11: enable WSLg (wsl --update) and open from Windows via launch_wsl.bat" >&2
    echo "  - Linux: run inside a desktop session, or start Xvfb / an X server and set DISPLAY" >&2
    exit 2
fi

if ! python3 -c 'import PyQt5, PIL' >/dev/null 2>&1; then
    if [[ "${AUTO_INSTALL}" == "1" ]] && command -v apt-get >/dev/null 2>&1; then
        echo "[launch] PyQt5 / Pillow missing; installing native GUI dependencies..."
        bash "${SCRIPT_DIR}/install_deps.sh" --no-toolchain
    else
        echo "[launch] ERROR: PyQt5 / Pillow missing. Run: ./emulator_native/scripts/install_deps.sh" >&2
        exit 2
    fi
fi

if ! command -v ffmpeg >/dev/null 2>&1 && ! python3 -c 'import imageio_ffmpeg' >/dev/null 2>&1; then
    if [[ "${AUTO_INSTALL}" == "1" ]]; then
        echo "[launch] MP4 encoder missing; installing imageio-ffmpeg..."
        bash "${SCRIPT_DIR}/install_deps.sh" --no-toolchain || true
    else
        echo "[launch] WARNING: no ffmpeg/imageio-ffmpeg; MP4 export may be unavailable." >&2
    fi
fi

# Ensure Chinese labels render on freshly provisioned WSL distros.
if command -v fc-list >/dev/null 2>&1 && [[ -z "$(fc-list :lang=zh 2>/dev/null)" ]] && [[ "${AUTO_INSTALL}" == "1" ]]; then
    echo "[launch] installing CJK fonts for the Chinese UI..."
    bash "${SCRIPT_DIR}/install_deps.sh" --no-toolchain >/dev/null
fi

if ! command -v verilator >/dev/null 2>&1; then
    echo "[launch] WARNING: Verilator not found; playback works, but new simulations need toolchain." >&2
fi

case "${FORWARD[0]:-}" in
    gui|doctor|list|run|rebuild|wsl)
        exec python3 "${NATIVE_DIR}/emulator_native.py" "${FORWARD[@]}"
        ;;
    *)
        exec python3 "${NATIVE_DIR}/emulator_native.py" gui "${FORWARD[@]}"
        ;;
esac
