#!/usr/bin/env bash
# install.sh — Install ia (install_anything) and check system requirements
# Usage: bash install.sh [--auto] [--skip-checks]

set -euo pipefail

INSTALL_DIR="$HOME/.local/bin"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROLLBACK_LOG="${HOME}/.local/share/ia-rollback.log"

# Parse flags
AUTO_INSTALL=false
SKIP_CHECKS=false
for arg in "$@"; do
    case "$arg" in
        --auto)      AUTO_INSTALL=true ;;
        --skip-checks) SKIP_CHECKS=true ;;
        -h|--help)
            echo "Usage: bash install.sh [--auto] [--skip-checks]"
            echo "  --auto        Auto-install missing optional dependencies"
            echo "  --skip-checks Skip dependency checks"
            exit 0 ;;
    esac
done

# ---------------------------------------------------------------------------
# Color helpers
# ---------------------------------------------------------------------------
if [[ -t 2 ]]; then
    _RED='\033[0;31m'
    _GREEN='\033[0;32m'
    _YELLOW='\033[0;33m'
    _BLUE='\033[0;34m'
    _CYAN='\033[0;36m'
    _MAGENTA='\033[0;35m'
    _BOLD='\033[1m'
    _NC='\033[0m'
else
    _RED='' _GREEN='' _YELLOW='' _BLUE='' _CYAN='' _MAGENTA='' _BOLD='' _NC=''
fi

_info()  { echo -e "${_BLUE}[INFO]${_NC} $*" >&2; }
_ok()    { echo -e "${_GREEN}[OK]${_NC} $*" >&2; }
_warn()  { echo -e "${_YELLOW}[WARN]${_NC} $*" >&2; }
_err()   { echo -e "${_RED}[ERROR]${_NC} $*" >&2; }
_check() { echo -e "${_CYAN}[CHECK]${_NC} $*" >&2; }
_title() { echo -e "\n${_BOLD}${_MAGENTA}=== $* ===${_NC}" >&2; }

# ---------------------------------------------------------------------------
# Distro detection
# ---------------------------------------------------------------------------

_detect_distro() {
    local distro="unknown"
    if [[ -f /etc/os-release ]]; then
        # shellcheck source=/dev/null
        distro=$(source /etc/os-release && printf '%s' "${ID:-unknown}")
    elif command -v lsb_release &>/dev/null; then
        distro=$(lsb_release -si 2>/dev/null | tr '[:upper:]' '[:lower:]')
    elif [[ -f /etc/debian_version ]]; then
        distro="debian"
    fi
    printf '%s' "$distro"
}

_current_distro=$(_detect_distro)

_distro_family() {
    case "${_current_distro,,}" in
        ubuntu|debian|linuxmint|pop|zorin|elementary|neon|kali|parrot|deepin)
            echo "debian" ;;
        fedora|rhel|centos|rocky|almalinux|ol|amzn|scientific|virtuozzo|opensuse*|suse|sles|leap|tumbleweed)
            echo "rpm" ;;
        arch|manjaro|endeavouros|gar|artix|cachyos|blackarch|garuda|parabola)
            echo "arch" ;;
        gentoo) echo "gentoo" ;;
        void)   echo "void" ;;
        alpine) echo "alpine" ;;
        nixos)  echo "nixos" ;;
        *)      echo "unknown" ;;
    esac
}

_current_family=$(_distro_family)

# ---------------------------------------------------------------------------
# Dependency check infrastructure
# ---------------------------------------------------------------------------

declare -A MISSING_DEPS=()
declare -A OPTIONAL_DEPS=()
declare -A REQUIRED_DEPS=()

_check_command() {
    local name="$1"
    local desc="$2"
    local optional="${3:-false}"

    if command -v "$name" &>/dev/null; then
        _ok "$name found ($desc)"
        return 0
    else
        if [[ "$optional" == "true" ]]; then
            _warn "$name not found (optional — $desc)"
            OPTIONAL_DEPS["$name"]="$desc"
        else
            _err "$name not found (required — $desc)"
            MISSING_DEPS["$name"]="$desc"
        fi
        return 1
    fi
}

_install_package() {
    local pkg="$1"
    case "$_current_family" in
        debian) sudo apt-get install -y "$pkg" 2>&1 ;;
        rpm)
            if command -v dnf &>/dev/null; then sudo dnf install -y "$pkg" 2>&1
            elif command -v yum &>/dev/null; then sudo yum install -y "$pkg" 2>&1
            else sudo rpm -ivh "$pkg" 2>&1
            fi ;;
        arch) sudo pacman -S --noconfirm --needed "$pkg" 2>&1 ;;
        void) sudo xbps-install -Sy "$pkg" 2>&1 ;;
        alpine) sudo apk add "$pkg" 2>&1 ;;
        gentoo) sudo emerge "$pkg" 2>&1 ;;
        *) _err "Cannot auto-install on $_current_family" ; return 1 ;;
    esac
}

# ---------------------------------------------------------------------------
# 1. Check core requirements
# ---------------------------------------------------------------------------

_title "Checking core requirements"

# bash 4.0+ (arrays, [[ ]], etc.)
if [[ "${BASH_VERSINFO[0]:-0}" -ge 4 ]]; then
    _ok "bash ${BASH_VERSION} (required: 4.0+)"
else
    _err "bash 4.0+ required (found: ${BASH_VERSION:-none}). Please upgrade."
    exit 1
fi

# sudo
if [[ "$(id -u)" -eq 0 ]]; then
    _info "Running as root — sudo not needed"
else
    if command -v sudo &>/dev/null; then
        _ok "sudo found"
    else
        _err "sudo not found. ia needs sudo for system-wide installs."
        MISSING_DEPS["sudo"]="Required for system-wide package installs"
    fi
fi

# tar
_check_command "tar" "tarball extraction"

# find
_check_command "find" "binary scanning in tarballs"

# Standard text utilities (these are always present on any Linux system)
for cmd in grep sed sort cut basename dirname mktemp readlink realpath tr wc head tail nl awk; do
    _check_command "$cmd" "" true
done

# ---------------------------------------------------------------------------
# 2. Check package managers
# ---------------------------------------------------------------------------

_title "Checking package managers"

_pkg_found=false

case "$_current_family" in
    debian)
        if command -v apt-get &>/dev/null; then
            _ok "apt-get found (Debian-based)"
            _pkg_found=true
        else
            _err "apt-get not found. ia cannot manage packages on this system."
            MISSING_DEPS["apt-get"]="Package manager for Debian-based systems"
        fi
        ;;
    rpm)
        if command -v dnf &>/dev/null; then
            _ok "dnf found (RPM-based)"
            _pkg_found=true
        elif command -v yum &>/dev/null; then
            _ok "yum found (RPM-based)"
            _pkg_found=true
        elif command -v rpm &>/dev/null; then
            _warn "Only rpm found (no dnf/yum). Limited package management."
            OPTIONAL_DEPS["dnf"]="Better package management (dnf or yum)"
            _pkg_found=true
        else
            _err "No RPM package manager found."
            MISSING_DEPS["dnf"]="Required for .rpm package support"
        fi
        ;;
    arch)
        if command -v pacman &>/dev/null; then
            _ok "pacman found (Arch-based)"
            _pkg_found=true
        else
            _err "pacman not found."
            MISSING_DEPS["pacman"]="Package manager for Arch-based systems"
        fi
        ;;
    void)
        if command -v xbps-install &>/dev/null; then
            _ok "xbps-install found (Void Linux)"
            _pkg_found=true
        else
            _err "xbps-install not found."
            MISSING_DEPS["xbps-install"]="Package manager for Void Linux"
        fi
        ;;
    alpine)
        if command -v apk &>/dev/null; then
            _ok "apk found (Alpine Linux)"
            _pkg_found=true
        else
            _err "apk not found."
            MISSING_DEPS["apk"]="Package manager for Alpine Linux"
        fi
        ;;
    gentoo)
        if command -v emerge &>/dev/null; then
            _ok "emerge found (Gentoo)"
            _pkg_found=true
        else
            _err "emerge not found."
            MISSING_DEPS["emerge"]="Package manager for Gentoo"
        fi
        ;;
    nixos)
        _warn "NixOS detected — ia has limited package management support"
        ;;
    *)
        _warn "Unknown distribution family: $_current_family"
        ;;
esac

# ---------------------------------------------------------------------------
# 3. Check optional dependencies
# ---------------------------------------------------------------------------

_title "Checking optional dependencies"

# --- Download tools ---
if command -v curl &>/dev/null; then
    _ok "curl found (URL downloads)"
elif command -v wget &>/dev/null; then
    _ok "wget found (URL downloads, fallback)"
    OPTIONAL_DEPS["curl"]="Preferred download tool (wget is acceptable)"
else
    _err "Neither curl nor wget found. URL downloads will not work."
    MISSING_DEPS["curl"]="Required for -u/--url flag (or install wget)"
fi

# --- Compression tools ---
if command -v zstd &>/dev/null; then
    _ok "zstd found (.tar.zst support)"
else
    _warn "zstd not found (.tar.zst extraction unavailable)"
    OPTIONAL_DEPS["zstd"]="Required for .tar.zst archives"
fi

if command -v uncompress &>/dev/null || command -v gzip &>/dev/null; then
    _ok "gzip/uncompress found (.tar.Z support)"
else
    _warn "No decompressor for .tar.Z archives"
    OPTIONAL_DEPS["gzip"]="Required for legacy .tar.Z archives"
fi

# --- Build tools ---
if command -v make &>/dev/null; then
    _ok "make found (source builds)"
else
    _warn "make not found (source builds with Makefile will fail)"
    OPTIONAL_DEPS["make"]="Required for Makefile-based source builds"
fi

if command -v cmake &>/dev/null; then
    _ok "cmake found (CMake source builds)"
else
    _warn "cmake not found (CMake source builds will fail)"
    OPTIONAL_DEPS["cmake"]="Required for CMakeLists.txt-based source builds"
fi

if command -v nproc &>/dev/null; then
    _ok "nproc found (parallel build detection)"
else
    _warn "nproc not found (builds will use single core)"
    OPTIONAL_DEPS["nproc"]="Used for -j parallel build jobs"
fi

# --- AppImage / FUSE ---
if command -v fuse3 &>/dev/null || command -v fusermount &>/dev/null || [[ -e /dev/fuse ]]; then
    _ok "FUSE found (AppImage support)"
else
    _warn "FUSE not detected. AppImage extraction may not work."
    OPTIONAL_DEPS["fuse3"]="Required for AppImage --appimage-extract"
fi

# --- snap ---
if command -v snap &>/dev/null; then
    _ok "snap found (.snap support)"
else
    _warn "snap not found (.snap installation unavailable)"
    OPTIONAL_DEPS["snap"]="Required for .snap package support"
fi

# --- flatpak ---
if command -v flatpak &>/dev/null; then
    _ok "flatpak found (.flatpak support)"
else
    _warn "flatpak not found (.flatpak installation unavailable)"
    OPTIONAL_DEPS["flatpak"]="Required for .flatpak package support"
fi

# --- RPM tools ---
if command -v dnf &>/dev/null; then
    _ok "dnf found (.rpm install support)"
elif command -v yum &>/dev/null; then
    _ok "yum found (.rpm install support)"
elif command -v rpm &>/dev/null; then
    _ok "rpm found (basic .rpm install support)"
else
    _warn "No RPM tools found (.rpm installation unavailable)"
    OPTIONAL_DEPS["dnf"]="Required for .rpm package support"
fi

# --- Desktop integration ---
if command -v gsettings &>/dev/null; then
    _ok "gsettings found (GNOME dock integration)"
else
    _warn "gsettings not found (GNOME dock favorites unavailable)"
    OPTIONAL_DEPS["gsettings"]="Used to add apps to GNOME dock"
fi

if command -v update-desktop-database &>/dev/null; then
    _ok "update-desktop-database found (desktop entry updates)"
else
    _warn "update-desktop-database not found (desktop database won't be updated)"
    OPTIONAL_DEPS["update-desktop-database"]="Updates .desktop file database"
fi

# --- Distro detection fallback ---
if command -v lsb_release &>/dev/null; then
    _ok "lsb_release found (distro detection fallback)"
else
    _debug "lsb_release not found (using /etc/os-release)"
    OPTIONAL_DEPS["lsb_release"]="Fallback for distro detection"
fi

# ---------------------------------------------------------------------------
# 4. Summarize and offer fixes
# ---------------------------------------------------------------------------

_title "Summary"

echo "" >&2
echo "Distribution: ${_current_distro} (family: ${_current_family})" >&2
echo "Shell:        ${BASH_VERSION}" >&2
echo "" >&2

if [[ ${#MISSING_DEPS[@]} -gt 0 ]]; then
    echo -e "${_RED}${_BOLD}Missing required dependencies:${_NC}" >&2
    for dep in "${!MISSING_DEPS[@]}"; do
        echo -e "  ${_RED}✗${_NC} $dep — ${MISSING_DEPS[$dep]}" >&2
    done
    echo "" >&2

    if [[ "$AUTO_INSTALL" == "true" ]]; then
        echo -e "${_YELLOW}Auto-installing missing dependencies...${_NC}" >&2
        for dep in "${!MISSING_DEPS[@]}"; do
            echo -n "  Installing $dep... " >&2
            if _install_package "$dep" 2>&1; then
                _ok "installed"
            else
                _err "failed"
            fi
        done
        echo "" >&2
    else
        echo -e "${_YELLOW}Install them manually, or re-run with --auto:${_NC}" >&2
        echo "" >&2
        echo "  Debian/Ubuntu:  sudo apt-get install ${!MISSING_DEPS[*]}" >&2
        echo "  Fedora/RHEL:    sudo dnf install ${!MISSING_DEPS[*]}" >&2
        echo "  Arch:           sudo pacman -S ${!MISSING_DEPS[*]}" >&2
        echo "  Void:           sudo xbps-install ${!MISSING_DEPS[*]}" >&2
        echo "  Alpine:         sudo apk add ${!MISSING_DEPS[*]}" >&2
        echo "  Gentoo:         sudo emerge ${!MISSING_DEPS[*]}" >&2
        echo "" >&2
    fi
fi

if [[ ${#OPTIONAL_DEPS[@]} -gt 0 ]]; then
    echo -e "${_YELLOW}Optional dependencies not found (features may be limited):${_NC}" >&2
    for dep in "${!OPTIONAL_DEPS[@]}"; do
        echo -e "  ${_YELLOW}○${_NC} $dep — ${OPTIONAL_DEPS[$dep]}" >&2
    done
    echo "" >&2

    if [[ "$AUTO_INSTALL" == "true" ]]; then
        echo -e "${_YELLOW}Auto-installing optional dependencies...${_NC}" >&2
        for dep in "${!OPTIONAL_DEPS[@]}"; do
            echo -n "  Installing $dep... " >&2
            if _install_package "$dep" 2>&1; then
                _ok "installed"
            else
                _err "failed (skipped)"
            fi
        done
        echo "" >&2
    else
        echo -e "  Re-run with ${_BOLD}--auto${_NC} to install them automatically." >&2
        echo "" >&2
    fi
fi

# ---------------------------------------------------------------------------
# 5. Install ia itself
# ---------------------------------------------------------------------------

_title "Installing ia"

# Ensure ~/.local/bin exists and is in PATH
mkdir -p "$INSTALL_DIR"

if [[ ":$PATH:" != *":$INSTALL_DIR:"* ]]; then
    _info "Adding $INSTALL_DIR to PATH..."
    if [[ -n "${BASH_VERSION:-}" ]]; then
        shell_rc="$HOME/.bashrc"
    elif [[ -n "${ZSH_VERSION:-}" ]]; then
        shell_rc="$HOME/.zshrc"
    else
        shell_rc="$HOME/.bashrc"
    fi

    if ! grep -qF "$INSTALL_DIR" "$shell_rc" 2>/dev/null; then
        echo "" >> "$shell_rc"
        echo "# ia (install_anything)" >> "$shell_rc"
        echo "export PATH=\"$INSTALL_DIR:\$PATH\"" >> "$shell_rc"
        _ok "Added PATH entry to $shell_rc"
    else
        _info "PATH already contains $INSTALL_DIR"
    fi
fi

# Copy ia to ~/.local/bin
cp "$SCRIPT_DIR/ia" "$INSTALL_DIR/ia"
chmod +x "$INSTALL_DIR/ia"
_ok "ia installed at $INSTALL_DIR/ia"

# Create rollback log directory
mkdir -p "$(dirname "$ROLLBACK_LOG")"
touch "$ROLLBACK_LOG"
_ok "Rollback log ready at $ROLLBACK_LOG"

# ---------------------------------------------------------------------------
# 6. Per-distro quick-start guide
# ---------------------------------------------------------------------------

_title "Quick-start: installing common packages"

case "$_current_family" in
    debian)
        cat >&2 <<'EOF'

To install common dependencies for ia:

  # Download tools
  sudo apt install -y curl wget

  # Build tools (for source builds)
  sudo apt install -y make cmake build-essential

  # Compression
  sudo apt install -y zstd

  # AppImage / FUSE
  sudo apt install -y fuse3
  sudo sed -i 's/^#user_allow_other/user_allow_other/' /etc/fuse.conf

  # Package managers
  sudo apt install -y snapd flatpak

  # Desktop integration
  sudo apt install -y desktop-file-utils

EOF
        ;;
    rpm)
        cat >&2 <<'EOF'

To install common dependencies for ia:

  # Download tools
  sudo dnf install -y curl wget

  # Build tools (for source builds)
  sudo dnf install -y make cmake gcc gcc-c++

  # Compression
  sudo dnf install -y zstd

  # AppImage / FUSE
  sudo dnf install -y fuse3

  # Package managers
  sudo dnf install -y snapd flatpak

  # Desktop integration
  sudo dnf install -y desktop-file-utils

EOF
        ;;
    arch)
        cat >&2 <<'EOF'

To install common dependencies for ia:

  # Download tools
  sudo pacman -S curl wget

  # Build tools (for source builds)
  sudo pacman -S make cmake base-devel

  # Compression
  sudo pacman -S zstd

  # AppImage / FUSE
  sudo pacman -S fuse3

  # Package managers
  sudo pacman -S snapd flatpak

  # Desktop integration
  sudo pacman -S desktop-file-utils

EOF
        ;;
    void)
        cat >&2 <<'EOF'

To install common dependencies for ia:

  # Download tools
  sudo xbps-install curl wget

  # Build tools (for source builds)
  sudo xbps-install make cmake gcc

  # Compression
  sudo xbps-install zstd

  # AppImage / FUSE
  sudo xbps-install fuse3

  # Package managers
  sudo xbps-install snapd flatpak

  # Desktop integration
  sudo xbps-install desktop-file-utils

EOF
        ;;
    alpine)
        cat >&2 <<'EOF'

To install common dependencies for ia:

  # Download tools
  sudo apk add curl wget

  # Build tools (for source builds)
  sudo apk add make cmake gcc g++

  # Compression
  sudo apk add zstd

  # Desktop integration
  sudo apk add desktop-file-utils

EOF
        ;;
    gentoo)
        cat >&2 <<'EOF'

To install common dependencies for ia:

  # Download tools
  sudo emerge curl wget

  # Build tools (for source builds)
  sudo emerge make cmake

  # Compression
  sudo emerge zstd

  # Desktop integration
  sudo emerge desktop-file-utils

EOF
        ;;
    *)
        echo "  Install curl, wget, make, cmake, zstd, and fuse3 manually." >&2
        echo "  Use your distribution's package manager." >&2
        echo "" >&2
        ;;
esac

# ---------------------------------------------------------------------------
# Done
# ---------------------------------------------------------------------------

echo "" >&2
echo -e "${_GREEN}${_BOLD}Done!${_NC}" >&2
echo "" >&2
echo "  Run ia with:  ia <AppImage|deb|rpm|snap|flatpak|tarball|URL|package-name>" >&2
echo "  Get help:     ia --help" >&2
echo "" >&2

if [[ ${#MISSING_DEPS[@]} -gt 0 && "$AUTO_INSTALL" != "true" ]]; then
    echo -e "${_YELLOW}Some required dependencies are missing. Install them and re-run.${_NC}" >&2
    exit 1
fi

exit 0
