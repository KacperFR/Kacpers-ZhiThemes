#!/usr/bin/env bash
# Builds Kacpers-ZhiThemes.elf -> release/Kacpers-ZhiThemes.elf
# (and optionally Kacpers-ZhiThemes-diag.elf with --diag)
#
# Needs (see docs/BUILDING.md): the PS5 payload SDK (PS5_PAYLOAD_SDK,
# default /opt/ps5-payload-sdk, built from ps5-payload-dev/sdk main with
# 14.23 support), LLVM/clang 18, cmake, ninja, python3.
#
#   ./scripts/build_zhithemes.sh            configure once, then build
#   ./scripts/build_zhithemes.sh --clean    start from an empty build folder
#   ./scripts/build_zhithemes.sh --diag     build the diagnostic ELF
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="${ROOT}/src"
THEME="${ROOT}/theme"
export PS5_PAYLOAD_SDK="${PS5_PAYLOAD_SDK:-/opt/ps5-payload-sdk}"
export PATH="${PS5_PAYLOAD_SDK}/bin:/usr/lib/llvm-18/bin:${PATH}"
export LLVM_CONFIG="${LLVM_CONFIG:-/usr/lib/llvm-18/bin/llvm-config}"

CLEAN=0
DIAG=0
for arg in "$@"; do
  case "${arg}" in
    --clean) CLEAN=1 ;;
    --diag) DIAG=1 ;;
  esac
done

BUILD_SUBDIR="build"
OUT_ELF="Kacpers-ZhiThemes.elf"
CMAKE_EXTRA=()
if [[ "${DIAG}" -eq 1 ]]; then
  BUILD_SUBDIR="build-diag"
  OUT_ELF="Kacpers-ZhiThemes-diag.elf"
  CMAKE_EXTRA=(-DZT_DIAG=ON)
fi

[[ "${CLEAN}" -eq 1 ]] && rm -rf "${SRC}/${BUILD_SUBDIR}"

# 1) the stock theme (every field at its PS5 value), the editor page and the
#    particle textures,
#    built into the module as C++ byte arrays
python3 "${THEME}/make_factory.py" "${THEME}/theme.js" "${THEME}/theme_factory.js"
python3 "${THEME}/gen_theme_header.py" "${THEME}/theme_factory.js" \
  "${SRC}/source/shellui/include/theme_default_js.hpp" kThemeDefaultJs
python3 "${THEME}/gen_theme_header.py" "${THEME}/editor.html" \
  "${SRC}/source/shellui/include/theme_web_page.hpp" kThemeWebPage
# the textures of the built-in particle styles (theme/particles, from AniketosHEN)
# and the white controller buttons btn_*.png (theme/make_button_icons.py)
python3 "${THEME}/gen_particles_header.py" "${THEME}/particles" "${SRC}/source/shellui/include/zt_particle_textures.hpp"

# 2) configure once (OnionHEN's pipeline, skipping kstuff sync), 3) build only the zhithemes target
cd "${SRC}"
if [[ ! -f "${BUILD_SUBDIR}/build.ninja" ]]; then
  BUILD_DIR="${SRC}/${BUILD_SUBDIR}" ./scripts/build.sh --release --configure-only --skip-dependency-sync
  if [[ "${DIAG}" -eq 1 ]]; then
    "${PS5_PAYLOAD_SDK}/bin/prospero-cmake" -S "${SRC}/source" -B "${SRC}/${BUILD_SUBDIR}" "${CMAKE_EXTRA[@]}"
  fi
fi
cmake --build "${BUILD_SUBDIR}" --target zhithemes

mkdir -p "${ROOT}/release"
cp "${BUILD_SUBDIR}/bin/${OUT_ELF}" "${ROOT}/release/${OUT_ELF}"
ls -la "${ROOT}/release/${OUT_ELF}"
