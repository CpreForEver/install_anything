# ia — Install Anything on Linux

One command to install any Linux app, regardless of format.

## Install

```bash
bash install.sh
```

This installs `ia` to `~/.local/bin/` and checks your system for required dependencies. Run with `--auto` to install missing ones automatically:

```bash
bash install.sh --auto
```

## Usage

```bash
ia <something>
```

That's it. Pass it an AppImage, a `.deb`, a URL, a tarball, a package name — anything.

### Examples

```bash
# AppImage
ia ~/Downloads/obsidian-1.0.AppImage

# .deb package
ia ~/Downloads/vscode.deb

# .rpm package
ia ~/Downloads/firefox.rpm

# .snap package
ia ~/Downloads/editor.snap

# .flatpak package
ia ~/Downloads/tool.flatpak

# Tarball (auto-extracts + symlinks binaries)
ia ~/Downloads/tool-2.0.tar.gz

# Download from URL and install
ia -u https://example.com/app.AppImage

# Search your system repos and install
ia firefox

# Rollback last install
ia -r
```

## What it does

`ia` doesn't just drop binaries somewhere — it makes apps appear in your system menu.

| Input | What happens |
|---|---|
| `.AppImage` | Copies to `~/.local/bin/`, creates a desktop entry with extracted icon, adds to your dock |
| `.tar.gz` / `.tar.xz` / etc. | Extracts, finds executables, symlinks to `~/.local/bin/`, copies any `.desktop` files into your app menu |
| `.deb` | Installs via `apt` (desktop entries handled by the package) |
| `.rpm` | Installs via `dnf` / `yum` / `rpm` (desktop entries handled by the package) |
| `.snap` | Installs via `snap` (desktop entries handled by snap) |
| `.flatpak` | Installs via `flatpak` (desktop entries handled by flatpak) |
| Source archive (with Makefile/CMake) | Builds and installs automatically, symlinks binaries |
| Package name | Searches your repos and installs the best match |
| URL (`-u` flag) | Downloads then installs |

For AppImages and tarballs, `ia` does the desktop integration work that you'd otherwise have to do by hand — extracting icons, generating `.desktop` files, and adding apps to your launch bar.

## Rollback

Every file `ia` installs is tracked. If something goes wrong:

```bash
# Undo the last installation
ia -r

# Undo everything after a timestamp
ia -s 1700000000
```

## Where things go

- **Binaries:** `~/.local/bin/`
- **Desktop entries:** `~/.local/share/applications/`
- **Icons:** `~/.local/share/icons/`
- **Rollback log:** `~/.local/share/ia-rollback.log`

## Options

```
ia [options] <input>

  -u, --url <URL>     Download from URL before installing
  -r, --rollback      Undo the last installation
  -s, --since <TS>    Undo installs after a timestamp
  -v, --verbose       Show what's happening
  -h, --help          Show help
```

## Supported distributions

Works on Ubuntu, Debian, Fedora, RHEL, Arch, Manjaro, openSUSE, Void, Alpine, Gentoo, and more. `ia` detects your distro and uses the right package manager automatically.
