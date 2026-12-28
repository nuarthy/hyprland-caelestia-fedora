#!/usr/bin/env bash
# Build the Hyprspace plugin against the currently installed Hyprland.
#
# Requirements (installed by install.sh):
#   hyprland-devel, lua-devel, glslang-devel, gcc-c++, make, git, pkgconf-pkg-config
#   pixman-devel, libdrm-devel, pango-devel, cairo-devel, libinput-devel,
#   systemd-devel, wayland-devel, libxkbcommon-devel
#
# Override the source/ref if needed:
#   HYPRSPACE_REPO=https://github.com/you/Hyprspace.git HYPRSPACE_REF=main ./build.sh
#   HYPRSPACE_SRC=/path/to/local/Hyprspace ./build.sh

set -euo pipefail

repo_root="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
state_dir="${HYPRSPACE_STATE_DIR:-$HOME/.local/share/hyprspace}"
src_dir="${HYPRSPACE_SRC:-$state_dir/src}"
so_path="$state_dir/Hyprspace.so"
stamp_file="$state_dir/.built-version"

HYPRSPACE_REPO="${HYPRSPACE_REPO:-https://github.com/KZDKM/Hyprspace.git}"
# Last upstream commit tested with Hyprland 0.57.x (Lua config era).
HYPRSPACE_REF="${HYPRSPACE_REF:-8345bf6f623d486ca3f87f416ccf1412416eef08}"

die() { printf 'error: %s\n' "$*" >&2; exit 1; }

command -v git  >/dev/null 2>&1 || die "git is required"
command -v make >/dev/null 2>&1 || die "make is required"
command -v g++  >/dev/null 2>&1 || die "g++ is required (sudo dnf install gcc-c++)"
command -v pkg-config >/dev/null 2>&1 || die "pkg-config is required (sudo dnf install pkgconf-pkg-config)"
command -v rpm >/dev/null 2>&1 || true

missing=()
for mod in pixman-1 libdrm hyprland pangocairo libinput libudev wayland-server xkbcommon lua; do
    pkg-config --exists "$mod" 2>/dev/null || missing+=("$mod")
done
if [ "${#missing[@]}" -gt 0 ]; then
    cat >&2 <<EOF
error: missing development headers/pkg-config modules: ${missing[*]}

On Fedora install:
  sudo dnf install -y gcc-c++ make git pkgconf-pkg-config \\
    pixman-devel libdrm-devel pango-devel cairo-devel libinput-devel \\
    systemd-devel wayland-devel libxkbcommon-devel glslang-devel lua-devel \\
    hyprland-devel
EOF
    exit 1
fi

mkdir -p "$state_dir"

if [ ! -d "$src_dir/.git" ]; then
    echo "==> Cloning Hyprspace source"
    rm -rf "$src_dir"
    git clone "$HYPRSPACE_REPO" "$src_dir"
fi

if ! git -C "$src_dir" cat-file -e "${HYPRSPACE_REF}^{commit}" 2>/dev/null; then
    echo "==> Fetching Hyprspace source"
    git -C "$src_dir" fetch origin "$HYPRSPACE_REF" 2>/dev/null || git -C "$src_dir" fetch origin
fi

if git -C "$src_dir" cat-file -e "${HYPRSPACE_REF}^{commit}" 2>/dev/null; then
    git -C "$src_dir" checkout -f --detach "$HYPRSPACE_REF" >/dev/null 2>&1 || die "Could not check out $HYPRSPACE_REF"
else
    echo "warning: could not resolve $HYPRSPACE_REF; building current HEAD" >&2
fi

for patch_file in "$repo_root"/hyprspace/patches/*.patch; do
    [ -f "$patch_file" ] || continue
    echo "==> Applying $(basename "$patch_file")"
    git -C "$src_dir" apply "$patch_file" || die "Could not apply $(basename "$patch_file")"
done

echo "==> Building Hyprspace.so"
make -C "$src_dir" clean >/dev/null 2>&1 || true
make -C "$src_dir"

[ -f "$src_dir/Hyprspace.so" ] || die "build finished but Hyprspace.so was not produced"

install -m 0755 "$src_dir/Hyprspace.so" "$so_path.new"
mv -f "$so_path.new" "$so_path"

hypr_ver="$(rpm -q --qf '%{VERSION}-%{RELEASE}' hyprland 2>/dev/null || true)"
printf '%s' "${hypr_ver:-unknown}" > "$stamp_file"

commit="$(git -C "$src_dir" rev-parse --short HEAD 2>/dev/null || echo unknown)"
echo "==> Installed $so_path (Hyprland ${hypr_ver:-unknown}, Hyprspace $commit)"
echo "    Reload Hyprland (hyprctl reload) or log out/in if Hyprspace was already loaded."
