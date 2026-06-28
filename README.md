# ia (install_anything)

A universal CLI tool for installing Linux desktop applications across all major distributions and package formats.

## Quick Start

```bash
# Install the script
bash install.sh

# Or run directly
bash ia <input>
```

## Supported Formats

| Format | Extension | Method |
|---|---|---|
| AppImage | `.AppImage` | Extracts to `~/.local/bin/`, creates desktop entry |
| Debian package | `.deb` | `apt install` |
| RPM package | `.rpm` | `dnf` / `yum` / `rpm` |
| Snap package | `.snap` | `snap install --dangerous` |
| Flatpak package | `.flatpak` | `flatpak install` (auto-adds Flathub) |
| Tarballs | `.tar.gz`, `.tar.xz`, `.tar.bz2`, `.tar.zst` | Extracts, detects binaries, symlinks to `~/.local/bin/` |
| Source builds | (detected) | Auto-runs `make` / `cmake` + `make install` |
| Repository packages | (package name) | Queries native package manager |
| URLs | (any URL) | Downloads via `curl`/`wget`, then installs |

## Usage

```bash
# Install an AppImage
ia ~/apps/SomeApp-1.0.0-x86_64.AppImage

# Install a .deb package
ia ~/downloads/some-app_1.0_amd64.deb

# Install an .rpm package
ia ~/downloads/some-app.rpm

# Install a .snap package
ia ~/downloads/editor.snap

# Install a .flatpak package
ia ~/downloads/tool.flatpak

# Install from a tarball (auto-extracts + symlinks binaries)
ia ~/downloads/tool-2.0.tar.gz

# Download from URL and install
ia -u https://example.com/app.AppImage

# Search and install from system repositories
ia firefox

# Rollback last installation
ia -r

# Uninstall everything after a timestamp
ia -s 1700000000
```

### Options

| Flag | Description |
|---|---|
| `-u, --url <URL>` | Download from URL before installing |
| `-d, --dir <DIR>` | Custom download directory |
| `-r, --rollback` | Undo the last installation |
| `-s, --since <TS>` | Uninstall files installed after timestamp |
| `-v, --verbose` | Verbose output |
| `--dry-run` | Show what would be done |
| `-h, --help` | Show help |

## Multi-Distro Support

`ia` auto-detects your distribution and uses the native package manager:

| Family | Distributions | Package Manager |
|---|---|---|
| Debian-based | Ubuntu, Debian, Mint, Pop!_OS, Zorin, elementary, Kali | `apt` / `apt-get` |
| RPM-based | Fedora, RHEL, CentOS, Rocky, AlmaLinux, openSUSE | `dnf` / `yum` |
| Arch-based | Arch, Manjaro, EndeavourOS, Garuda | `pacman` |
| Void | Void Linux | `xbps-install` |
| Alpine | Alpine Linux | `apk` |
| Gentoo | Gentoo | `emerge` |

## Features

### AppImage Installation
1. Validates the AppImage file
2. Checks for existing versions (skips if same or older)
3. Copies to `~/.local/bin/`
4. Extracts metadata (name, icon, categories)
5. Creates `.desktop` entry (with user confirmation)
6. Adds to GNOME dock favorites (if applicable)

### Tarball Extraction
- Supports `.tar.gz`, `.tar.bz2`, `.tar.xz`, `.tar.zst`
- Auto-detects wrapper directories
- Scans for executable binaries and symlinks them to `~/.local/bin/`
- Copies `.desktop` files to `~/.local/share/applications/`

### Source Build Support
- Detects `Makefile` or `CMakeLists.txt` in extracted archives
- Runs `make` or `cmake` + `make` automatically
- Prompts before `make install` (requires sudo)
- Symlinks newly installed binaries to `~/.local/bin/`

### Repository Fallback
- If a file isn't found, treats the input as a package name
- Queries the native package manager (apt-cache, dnf, pacman, etc.)
- Lets you pick from search results

### Rollback / Uninstall
- Every file installed by `ia` is logged to `~/.local/share/ia-rollback.log`
- `ia -r` undoes the last installation
- `ia -s <timestamp>` undoes everything after a given Unix timestamp

### Desktop Integration
- AppImages: full `.desktop` file with extracted icon and categories
- Tarballs: symlinks binaries + copies any `.desktop` files found
- All installations tracked for clean rollback

## File Locations

| Item | Path |
|---|---|
| AppImage binary | `~/.local/bin/<filename>.AppImage` |
| Desktop entries | `~/.local/share/applications/*.desktop` |
| Icons | `~/.local/share/icons/<app_id>.png` |
| Rollback log | `~/.local/share/ia-rollback.log` |
| Downloads | `~/.local/share/ia-downloads/` |

## Architecture

```
ia
├── Shell detection (bash, zsh)
├── Distro detection & family mapping
│   ├── debian → apt/apt-get
│   ├── rpm → dnf/yum/rpm
│   ├── arch → pacman
│   ├── void → xbps-install
│   ├── alpine → apk
│   └── gentoo → emerge
├── Package manager abstraction layer
│   ├── _pkg_install    — install by name
│   ├── _pkg_search     — search repositories
│   └── _pkg_query_provides — find which package provides a file
├── Installers
│   ├── _install_appimage   — AppImage with desktop integration
│   ├── _install_deb        — .deb via apt
│   ├── _install_rpm        — .rpm via dnf/yum/rpm
│   ├── _install_snap       — .snap via snap
│   ├── _install_flatpak    — .flatpak via flatpak (auto-adds Flathub)
│   ├── _install_tarball    — extract + binary detection + symlink
│   ├── _build_from_source  — Make/CMake automation
│   └── _install_from_repo  — repository search & install
├── URL downloading (curl/wget)
├── Rollback tracking
│   └── ~/.local/share/ia-rollback.log
└── CLI options (-u, -r, -s, -v, --dry-run)
```

## Development

```bash
# Syntax check
bash -n ia

# Verbose mode
ia -v <input>

# Dry run
ia --dry-run <input>
```

### Testing

```bash
bash tests/test_bash.sh
```

## Requirements

- **Shell:** bash or zsh
- **OS:** Any modern Linux distribution
- **Privileges:** sudo for system-wide installations (.deb, .rpm, source builds)
- **Optional:** `curl` or `wget` (for URL downloads), `zstd` (for .tar.zst), `cmake` (for CMake builds)

## License

See [LICENSE](LICENSE).
