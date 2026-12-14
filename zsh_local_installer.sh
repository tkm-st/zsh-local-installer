#!/bin/bash
#
# Install a chosen zsh version for the current user only, without root or a compiler.
# The zsh package comes from conda-forge via a temporary micromamba binary.
# No files are left outside --prefix and --bin-dir (parent directories may be created).

set -euo pipefail

DEFAULT_VERSION="5.9.2"
MICROMAMBA_VERSION="2.10.0-0"
VERSION="$DEFAULT_VERSION"
PREFIX=""
BIN_DIR="$HOME/.local/bin"

usage() {
    cat << USAGE
Usage: ${0##*/} [-v VERSION] [-p PREFIX] [-b BIN_DIR]

  -v, --version VERSION  zsh version to install (default: $DEFAULT_VERSION)
  -p, --prefix PREFIX    install directory (default: \$HOME/.local/share/zsh/VERSION)
  -b, --bin-dir BIN_DIR  directory that receives the 'zsh' symlink (default: \$HOME/.local/bin)
  -h, --help             show this help

Available versions: https://anaconda.org/conda-forge/zsh/files
USAGE
}

log() { echo "[INFO] $*" >&2; }
die() { echo "[ERROR] $*" >&2; exit 1; }

absolute() {
    case "$1" in
        /*) echo "$1" ;;
        *) echo "$PWD/${1#./}" ;;
    esac
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        -v|--version) [[ $# -ge 2 ]] || die "$1 needs a value"; VERSION="$2"; shift 2 ;;
        -p|--prefix) [[ $# -ge 2 ]] || die "$1 needs a value"; PREFIX="$2"; shift 2 ;;
        -b|--bin-dir) [[ $# -ge 2 ]] || die "$1 needs a value"; BIN_DIR="$2"; shift 2 ;;
        -h|--help) usage; exit 0 ;;
        *) usage >&2; die "unknown argument: $1" ;;
    esac
done

[[ "$VERSION" =~ ^[0-9]+(\.[0-9]+)*$ ]] || die "invalid version: $VERSION"
[[ -n "$PREFIX" ]] || PREFIX="$HOME/.local/share/zsh/$VERSION"
PREFIX=$(absolute "$PREFIX")
BIN_DIR=$(absolute "$BIN_DIR")
LINK="$BIN_DIR/zsh"
[[ "$PREFIX" != "$LINK" && "$PREFIX" != "$LINK"/* ]] || die "--prefix must not be $LINK or inside it"

[[ $EUID -ne 0 ]] || die "do not run as root: this installer is for a single user's environment"

case "$(uname -s)-$(uname -m)" in
    Linux-x86_64) PLATFORM="linux-64" ;;
    Linux-aarch64|Linux-arm64) PLATFORM="linux-aarch64" ;;
    *) die "unsupported platform: $(uname -s) $(uname -m)" ;;
esac

if command -v curl > /dev/null; then
    fetch() { curl -fsSL -o "$2" "$1"; }
elif command -v wget > /dev/null; then
    # HOME points at $WORK so that wget does not leave ~/.wget-hsts behind.
    fetch() { HOME="$WORK" wget -q -O "$2" "$1"; }
else
    die "curl or wget is required"
fi

# Fail before downloading anything if the link would replace a real file,
# the prefix is taken, or a directory cannot be created.
if [[ -e "$LINK" && ! -L "$LINK" ]]; then
    die "$LINK exists and is not a symlink; remove it or use --bin-dir"
fi
[[ ! -e "$PREFIX" && ! -L "$PREFIX" ]] || die "$PREFIX already exists; remove it or use --prefix"
mkdir -p "$BIN_DIR" || die "cannot create $BIN_DIR"
mkdir -p "$(dirname "$PREFIX")" || die "cannot create $(dirname "$PREFIX")"

# Work next to the prefix: the system temporary directory may be mounted noexec.
WORK=$(mktemp -d "$(dirname "$PREFIX")/.zsh-install.XXXXXX") || die "cannot write to $(dirname "$PREFIX")"
CLAIMED=false
INSTALLED=false
cleanup() {
    rm -rf "$WORK"
    if [[ "$CLAIMED" == true && "$INSTALLED" != true ]]; then
        rm -rf "$PREFIX"
    fi
}
trap cleanup EXIT

# mkdir is atomic: only the run that creates PREFIX may remove it on failure.
mkdir "$PREFIX" || die "cannot create $PREFIX"
CLAIMED=true

log "Downloading micromamba ($PLATFORM)..."
fetch "https://github.com/mamba-org/micromamba-releases/releases/download/$MICROMAMBA_VERSION/micromamba-$PLATFORM" "$WORK/micromamba"
chmod +x "$WORK/micromamba"

log "Installing zsh $VERSION into $PREFIX..."
# HOME, the root prefix and the caches are redirected into $WORK so that
# micromamba leaves no cache or environment registry in the user's home.
mkdir "$WORK/home"
if ! HOME="$WORK/home" XDG_CACHE_HOME="$WORK/cache" MAMBA_ROOT_PREFIX="$WORK/root" CONDA_PKGS_DIRS="$WORK/root/pkgs" \
    "$WORK/micromamba" create -y --no-rc -p "$PREFIX" -c conda-forge --override-channels "zsh==$VERSION" > "$WORK/log" 2>&1; then
    cat "$WORK/log" >&2
    die "micromamba failed (see above); versions available for $PLATFORM: https://anaconda.org/conda-forge/zsh/files"
fi

# shellcheck disable=SC2016  # $ZSH_VERSION and $1 are meant to be expanded by zsh
"$PREFIX/bin/zsh" -fc '[[ $ZSH_VERSION == "$1" ]] && zmodload zsh/zle' zsh "$VERSION" \
    || die "installed zsh does not run as version $VERSION"

ln -sfn "$PREFIX/bin/zsh" "$LINK"
INSTALLED=true

log "Installed zsh $VERSION: $PREFIX"
log "Symlink: $LINK -> $PREFIX/bin/zsh"
case ":$PATH:" in
    *":$BIN_DIR:"*) ;;
    *) log "Add $BIN_DIR to PATH to run 'zsh'." ;;
esac
log "Try it with: $LINK -l"
log "To uninstall: rm -rf '$PREFIX' (and remove '$LINK' if it points there)"
