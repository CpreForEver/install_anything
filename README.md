# ia (install_anything)

A CLI tool for installing Linux desktop applications, starting with AppImage support.

## Quick Start

### Install an AppImage

```bash
bash ia ~/apps/SomeApp-1.0.0-x86_64.AppImage
```

The tool will:
1. Validate the AppImage file
2. Check if a newer version is already installed (skip if same or older)
3. Copy the AppImage to `~/.local/bin/`
4. Extract metadata (name, icon, categories) from the AppImage
5. Ask for confirmation before creating the desktop entry
6. Add the app to the Ubuntu launch bar (GNOME dock favorites)

### Install a .deb package

```bash
bash ia ~/downloads/some-app_1.0_amd64.deb
```

The tool will:
1. Validate the .deb file
2. Ask for confirmation (requires sudo)
3. Run `sudo apt install ./file.deb`
4. Report success or failure

## Requirements

- **Shell:** bash or zsh (fish not yet supported)
- **OS:** Ubuntu only (other distributions not yet supported)

## AppImage FUSE Setup (Ubuntu)

AppImages require FUSE to run. On modern Ubuntu (24.04+), FUSE is pre-installed but needs a small configuration tweak:

### 1. Ensure FUSE is installed

```bash
sudo apt install -y fuse
```

### 2. Enable `user_allow_other`

Edit `/etc/fuse.conf` and uncomment the `user_allow_other` line:

```bash
sudo sed -i 's/^#user_allow_other/user_allow_other/' /etc/fuse.conf
```

### 3. No fuse group needed

On Ubuntu 24.04+, the `/dev/fuse` device is already world-readable (`crw-rw-rw-`), so **no fuse group is required**. Just log out and back in after installing FUSE.

### Verify

```bash
~/apps/SomeApp.AppImage --version
```

If it runs without a FUSE error, you're good.

## Usage

### Install an AppImage

```bash
bash ia ~/path/to/AppName-1.0.0-x86_64.AppImage
```

### Version Detection

`ia` checks `~/.local/bin/` for existing installations of the same app:

| Scenario | Behavior |
|---|---|
| Same version already installed | Skips installation |
| Older version already installed | Skips installation |
| Newer version | Upgrades the installation |
| No existing installation | Fresh install |

### Desktop Entry Confirmation

Before creating a `.desktop` file and adding the app to the launch bar, `ia` displays the app details and asks for confirmation:

```
--- Desktop Entry ---
  Name:    AnycubicSlicer
  Version: 1.3.9.4
  Icon:    anycubicslicer-1.3.9.4-x86_64.png

Create desktop entry and add to launch bar? [Y/n]
```

## File Locations

| Item | Path |
|---|---|
| AppImage binary | `~/.local/bin/<filename>.AppImage` |
| Desktop entry | `~/.local/share/applications/<app_id>.desktop` |
| Icon | `~/.local/share/icons/<app_id>.png` |

## Architecture

```
ia
├── Shell detection (bash, zsh)
├── Distro detection (Ubuntu only)
├── AppImage validation
├── Version checking
│   └── Extracts version from filename (e.g., "1.3.9.4")
│   └── Compares against existing installations in ~/.local/bin/
├── AppImage extraction
│   └── Uses --appimage-extract to get .desktop file and icon
├── Desktop entry generation
│   └── Parses Name, Icon, Comment, Categories from extracted .desktop
│   └── Falls back to filename-based defaults
├── Icon extraction
│   └── Searches squashfs-root for icon files
│   └── Copies to ~/.local/share/icons/
└── Launch bar integration
    └── Uses gsettings to add to org.gnome.shell favorite-apps
├── .deb installation
    └── Validates .deb file
    └── Asks for confirmation
    └── Runs sudo apt install ./file.deb
```

## Development

```bash
# Syntax check
bash -n ia

# Run
bash ia <AppImage-path>
```

### Testing

Run the test suite:

```bash
bash tests/test_bash.sh
```

Key areas covered:

- Shell detection (bash, zsh, fish)
- Distro detection (Ubuntu, Debian, Fedora, etc.)
- Version extraction and comparison
- AppImage validation
- Icon extraction logic
- Desktop entry generation
- Launch bar integration

## Future Plans

- [x] Support for zsh
- [ ] Support for fish
- [ ] Support for other Linux distributions (Debian, Fedora, Arch, etc.)
- [x] Support for `.deb` packages (sudo apt install)
- [ ] Support for `.tar.gz` / source builds
- [ ] Batch installation mode
- [ ] Uninstall support
- [ ] AppImage icon preview in confirmation prompt
- [ ] Unit tests for bash script
- [ ] CI pipeline
