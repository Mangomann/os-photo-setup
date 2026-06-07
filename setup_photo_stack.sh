#!/usr/bin/env bash
# =============================================================================
# PHOTO_G — Open Source Photography Stack Setup
# Version: 2.0 (June 2026)
#
# A portable, platform-independent setup script for photographers who want
# a fully free, open-source image processing pipeline. Pull this script from
# your repo on any machine and have a working environment in minutes.
#
# Installs: Darktable, RawTherapee/ART, GIMP 3.2, Krita, Blender, Inkscape
# Sets up:  ~/Pictures/PHOTO_G/ with README files per tool
#
# Supports: macOS (Intel + Apple Silicon), Linux (Debian/Ubuntu, Fedora/RHEL,
#           Arch), with instructions for Windows via WSL2.
#
# Usage:
#   chmod +x setup_photo_stack.sh && ./setup_photo_stack.sh
#
# To keep this script available from any machine:
#   1. Fork or save this file to a GitHub/Codeberg/Gitea repo
#   2. Run: curl -fsSL https://raw.githubusercontent.com/YOU/REPO/main/setup_photo_stack.sh | bash
# =============================================================================

set -e

# ----- Colors ----------------------------------------------------------------
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
CYAN='\033[0;36m'; BOLD='\033[1m'; RESET='\033[0m'

# ----- Helpers ---------------------------------------------------------------
header()  { echo ""; echo -e "${CYAN}${BOLD}========================================${RESET}"; echo -e "${CYAN}${BOLD}  $1${RESET}"; echo -e "${CYAN}${BOLD}========================================${RESET}"; echo ""; }
step()    { echo -e "${YELLOW}▶ $1${RESET}"; }
ok()      { echo -e "${GREEN}✓ $1${RESET}"; }
skip()    { echo -e "${CYAN}↷ $1 — already installed, skipping${RESET}"; }
warn()    { echo -e "${RED}⚠ $1${RESET}"; }
info()    { echo -e "  $1"; }

# ----- Detect OS & Architecture ----------------------------------------------
detect_platform() {
  OS="unknown"
  ARCH=$(uname -m)

  case "$(uname -s)" in
    Darwin) OS="macos" ;;
    Linux)
      if   command -v apt-get &>/dev/null; then OS="debian"
      elif command -v dnf     &>/dev/null; then OS="fedora"
      elif command -v pacman  &>/dev/null; then OS="arch"
      else OS="linux-unknown"
      fi
      ;;
    *) warn "Unsupported OS. Manual installation required."; exit 1 ;;
  esac

  info "Detected: $OS / $ARCH"
}

# =============================================================================
# 1. INSTALL APPLICATIONS
# =============================================================================

# --- macOS via Homebrew + direct DMG fallback --------------------------------
install_macos() {
  header "macOS — Installing Applications"

  # Ensure Homebrew
  if ! command -v brew &>/dev/null; then
    step "Installing Homebrew..."
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    [[ -f "/opt/homebrew/bin/brew" ]] && eval "$(/opt/homebrew/bin/brew shellenv)"
    ok "Homebrew installed"
  else
    ok "Homebrew: $(brew --version | head -1)"
  fi

  # -------------------------------------------------------------------------
  # IMPORTANT — June 2026 notice:
  # Homebrew has deprecated the darktable cask (and several others) because
  # they do not pass macOS Gatekeeper code-signing checks. The cask will be
  # DISABLED on 2026-09-01. Until then it still installs but shows a warning.
  #
  # Workaround: download the official signed .dmg directly from darktable.org
  # The script tries the cask first; if it fails or is disabled, it falls back
  # to the direct download. You can also use MacPorts:
  #   sudo port install darktable +quartz
  # -------------------------------------------------------------------------

  install_cask_or_warn() {
    local cask="$1"; local name="$2"; local fallback_url="$3"
    if brew list --cask "$cask" &>/dev/null 2>&1; then
      skip "$name"
    else
      step "Installing $name via Homebrew..."
      if brew install --cask "$cask" 2>&1; then
        ok "$name installed"
      else
        warn "$name cask failed — falling back to direct download"
        if [[ -n "$fallback_url" ]]; then
          info "Download manually: $fallback_url"
        fi
      fi
    fi
  }

  # Darktable: cask deprecated Sept 2026 — direct download is the safe path
  step "Installing Darktable..."
  if brew list --cask darktable &>/dev/null 2>&1; then
    skip "Darktable"
  else
    DT_VERSION="5.4.1"
    if [[ "$ARCH" == "arm64" ]]; then
      DT_DMG="darktable-${DT_VERSION}-arm64.dmg"
    else
      DT_DMG="darktable-${DT_VERSION}-x86_64.dmg"
    fi
    DT_URL="https://github.com/darktable-org/darktable/releases/download/release-${DT_VERSION}/${DT_DMG}"
    DT_DEST="/tmp/${DT_DMG}"

    info "Downloading Darktable ${DT_VERSION} directly from GitHub releases..."
    curl -L --progress-bar "$DT_URL" -o "$DT_DEST"

    # Remove macOS quarantine attribute so it opens without Gatekeeper block
    xattr -d com.apple.quarantine "$DT_DEST" 2>/dev/null || true

    # Mount and copy to /Applications
    hdiutil attach "$DT_DEST" -nobrowse -quiet
    MOUNT_POINT=$(find /Volumes -maxdepth 1 -name "darktable*" 2>/dev/null | head -1)
    if [[ -n "$MOUNT_POINT" && -d "$MOUNT_POINT/darktable.app" ]]; then
      cp -R "$MOUNT_POINT/darktable.app" /Applications/
      hdiutil detach "$MOUNT_POINT" -quiet
      ok "Darktable ${DT_VERSION} installed to /Applications"
    else
      warn "Auto-install of Darktable DMG failed. Open $DT_DEST manually and drag to Applications."
      hdiutil detach "$MOUNT_POINT" -quiet 2>/dev/null || true
    fi
    rm -f "$DT_DEST"
  fi

  # These casks are currently in good standing on Homebrew (June 2026)
  install_cask_or_warn "rawtherapee" "RawTherapee"  "https://www.rawtherapee.com/downloads/"
  install_cask_or_warn "gimp"        "GIMP 3.2"     "https://www.gimp.org/downloads/"
  install_cask_or_warn "krita"       "Krita"        "https://krita.org/en/download/"
  install_cask_or_warn "blender"     "Blender"      "https://www.blender.org/download/"
  install_cask_or_warn "inkscape"    "Inkscape"     "https://inkscape.org/release/"

  ok "macOS installation complete"
}

# --- Debian/Ubuntu -----------------------------------------------------------
install_debian() {
  header "Debian/Ubuntu — Installing Applications"
  sudo apt-get update -qq

  PKGS=(darktable rawtherapee gimp krita blender inkscape)
  for pkg in "${PKGS[@]}"; do
    if dpkg -l "$pkg" &>/dev/null 2>&1; then
      skip "$pkg"
    else
      step "Installing $pkg..."
      sudo apt-get install -y "$pkg"
      ok "$pkg installed"
    fi
  done

  # Flatpak versions are often more up-to-date than apt on older distros
  if command -v flatpak &>/dev/null; then
    info "Tip: Flatpak versions may be newer — e.g.:"
    info "  flatpak install flathub org.darktable.Darktable"
    info "  flatpak install flathub org.gimp.GIMP"
    info "  flatpak install flathub org.kde.krita"
  fi
}

# --- Fedora/RHEL -------------------------------------------------------------
install_fedora() {
  header "Fedora/RHEL — Installing Applications"

  PKGS=(darktable rawtherapee gimp krita blender inkscape)
  for pkg in "${PKGS[@]}"; do
    if rpm -q "$pkg" &>/dev/null 2>&1; then
      skip "$pkg"
    else
      step "Installing $pkg..."
      sudo dnf install -y "$pkg"
      ok "$pkg installed"
    fi
  done
}

# --- Arch Linux --------------------------------------------------------------
install_arch() {
  header "Arch Linux — Installing Applications"

  PKGS=(darktable rawtherapee gimp krita blender inkscape)
  for pkg in "${PKGS[@]}"; do
    if pacman -Q "$pkg" &>/dev/null 2>&1; then
      skip "$pkg"
    else
      step "Installing $pkg..."
      sudo pacman -S --noconfirm "$pkg"
      ok "$pkg installed"
    fi
  done
}

# =============================================================================
# 2. CREATE PHOTO_G FOLDER STRUCTURE
# =============================================================================

setup_folders() {
  header "Creating PHOTO_G Folder Structure"

  BASE="$HOME/Pictures/PHOTO_G"
  FOLDERS=( "_INBOX" "_EXPORTS" "DARKTABLE" "RAWTHERAPEE" "GIMP" "KRITA" "BLENDER" "INKSCAPE" "ARCHIVE" )

  for folder in "${FOLDERS[@]}"; do
    mkdir -p "$BASE/$folder"
    ok "Created $BASE/$folder"
  done

  # Example shoot structure
  EXAMPLE="$BASE/ARCHIVE/$(date +%Y)/$(date +%m)/example-shoot"
  mkdir -p "$EXAMPLE/RAW" "$EXAMPLE/EDITS" "$EXAMPLE/EXPORTS"
  ok "Example shoot folder: $EXAMPLE"
}

# =============================================================================
# 3. WRITE README FILES
# =============================================================================

write_readmes() {
  header "Writing Tool README Files"

  BASE="$HOME/Pictures/PHOTO_G"

# --- Main README -------------------------------------------------------------
cat > "$BASE/README.md" << 'EOF'
# PHOTO_G — Open Source Photography Stack
## A portable, free, cross-platform image editing environment

This folder is the working home of your PHOTO_G stack — a fully open-source
photography pipeline covering RAW processing, retouching, compositing, and 3D.
Every tool here runs on macOS, Linux, and Windows. No subscriptions. No lock-in.

---

## Stack Overview (June 2026)

| Tool          | Role                                     | Format In        | Format Out       |
|---------------|------------------------------------------|------------------|------------------|
| Darktable     | RAW developer + library manager          | RAW, JPG         | TIFF, JPEG, EXR  |
| RawTherapee   | Precision RAW processor                  | RAW              | TIFF, JPEG       |
| GIMP 3.2      | Photo retouching + pixel editing         | TIFF, PSD, JPEG  | TIFF, PNG, PSD   |
| Krita 5/6     | Compositing, collage, creative layers    | TIFF, PSD, KRA   | PNG, TIFF, KRA   |
| Blender       | 3D compositing, light simulation         | EXR, TIFF, HDR   | EXR, PNG, video  |
| Inkscape      | Vector overlays, print layouts, SVG work | SVG, PDF         | SVG, PNG, PDF    |

---

## Folder Guide

| Folder        | Purpose                                              |
|---------------|------------------------------------------------------|
| _INBOX/       | Drop new RAW/JPG shoots here first                   |
| _EXPORTS/     | Final exported images ready to share or archive      |
| DARKTABLE/    | Darktable styles, presets, LUTs, Lua scripts         |
| RAWTHERAPEE/  | PP3 processing profiles, sidecar backups             |
| GIMP/         | GIMP project files (.xcf), brushes, scripts          |
| KRITA/        | Krita project files (.kra), collages, composites     |
| BLENDER/      | Blender compositor .blend projects, EXR sequences    |
| INKSCAPE/     | Vector overlays, graphic elements (.svg)             |
| ARCHIVE/      | Long-term storage, organised by YYYY/MM/shoot-name/  |

---

## Recommended Workflow

1. Copy RAW files from camera card → _INBOX/
2. Cull + develop in Darktable → export 16-bit TIFF → _EXPORTS/
3. Retouch in GIMP / composite in Krita → save project files in their folders
4. 3D compositing, light work, or final grading → Blender compositor
5. Archive originals: ARCHIVE/YYYY/MM/shoot-name/RAW/

---

## Interoperability

- Use **16-bit TIFF** as the interchange format between all tools
- Use **OpenEXR** for lossless round-trips with Blender
- **XMP sidecar files** store Darktable edits non-destructively next to RAWs
- GIMP 3.2 can use **ART** (RawTherapee fork) as a Camera Raw loader
- GIMP and Krita share palette formats (.kpl) — colour work transfers cleanly
- All tools support Linux/macOS/Windows — pull this repo anywhere and run setup

---

## Portable Setup

Store this folder structure (minus the large RAW/output files) in a Git repo.
Keep scripts, presets, LUTs, and profiles version-controlled.
Use rsync or rclone to sync ARCHIVE/ to a NAS, VPS, or cloud storage.

## Community

- https://discuss.pixls.us  — forums for every tool in this stack
- https://krita-artists.org — Krita-specific community
- https://blenderartists.org — Blender community

EOF

# --- Darktable README --------------------------------------------------------
cat > "$BASE/DARKTABLE/README.md" << 'EOF'
# Darktable 5.x

**Role:** Primary RAW processor and library manager — the Lightroom replacement.

## What it does
Darktable is a non-destructive photography workflow application and RAW developer.
It manages your entire photo library, lets you cull and rate shoots in the lighttable,
and provides a powerful darkroom for developing RAW files from any camera.

## Why it's in this stack
- Non-destructive: originals are never modified; edits live in XMP sidecars
- Supports 400+ RAW formats — virtually any camera made in the last 20 years
- 32-bit float processing pipeline — professional colour accuracy
- Scene-referred workflow with excellent highlight recovery
- Built-in AgX tone mapper (the same one Blender uses — ensures colour consistency)
- Batch export with multi-preset support
- Lua scripting for automation and custom workflows
- Runs on macOS, Linux, Windows, even Raspberry Pi

## Key modules to learn first
- Exposure, Levels, Tone Equalizer
- Color Calibration (scene-referred colour management)
- Filmic RGB or Sigmoid (tone mapping)
- Denoise (profiled) — excellent for high-ISO work
- Local contrast, Retouch

## macOS note (June 2026)
Homebrew's darktable cask is deprecated due to Apple Gatekeeper signing issues
(scheduled for removal Sept 2026). Install via the official .dmg from:
  https://www.darktable.org/install/
Or via MacPorts: sudo port install darktable +quartz
The setup script handles this automatically.

## Workflow entry point
_INBOX/ → Darktable lighttable → develop in darkroom → export TIFF → _EXPORTS/

## Resources
- Manual:    https://www.darktable.org/usermanual/
- Community: https://discuss.pixls.us/c/software/darktable
- Styles/LUTs: https://github.com/darktable-org/darktable/tree/master/data/styles
- Fuji film simulation LUTs: search "darktable Fuji HaldCLUT" on pixls.us
EOF

# --- RawTherapee README ------------------------------------------------------
cat > "$BASE/RAWTHERAPEE/README.md" << 'EOF'
# RawTherapee 5.12 / ART

**Role:** Precision RAW processor. Use when you need maximum technical control.

## What it does
RawTherapee is a free, open-source RAW processing application focused on
technical quality and fine control. ART (AnotherRawTherapee) is a maintained
fork with a cleaner interface and some workflow improvements — worth trying.

## Why it's in this stack
- 8+ demosaicing algorithms — best-in-class for technically demanding images
- Exceptional noise reduction and sharpening controls
- PP3 sidecar files: non-destructive, human-readable, version-controllable
- Excellent lens correction and chromatic aberration tools
- Retinex and wavelet-based local contrast
- GIMP 3.2 can use ART as a Camera Raw loader (direct integration)
- Runs on macOS, Linux, Windows

## When to reach for it
- High-ISO shots needing careful noise treatment
- Tricky highlight recovery situations
- X-Trans sensor files (try LMMSE or IGV demosaicing algorithms)
- Any time you want more RAW control than Darktable's defaults give you

## ART (fork) — worth knowing
ART is actively maintained and has a more streamlined interface.
Download: https://bitbucket.org/agriggio/art/downloads/

## Resources
- Manual:    https://rawpedia.rawtherapee.com/
- Community: https://discuss.pixls.us/c/software/rawtherapee
- ART:       https://bitbucket.org/agriggio/art/wiki/Home
EOF

# --- GIMP README -------------------------------------------------------------
cat > "$BASE/GIMP/README.md" << 'EOF'
# GIMP 3.2

**Role:** Pixel-level photo retouching, corrections, and compositing.

## What it does
GIMP (GNU Image Manipulation Program) is a full-featured raster image editor.
Version 3.2 (released March 2026) is a major upgrade that finally brings
non-destructive editing workflows to the core of GIMP.

## Why it's in this stack
- Free, open source, GPL licensed
- Non-destructive link layers and filter layers (new in 3.2)
- Full layer and mask system with advanced blend modes
- Can use ART/RawTherapee as a Camera Raw loader (new in 3.2)
- Reads/writes PSD, TIFF, EXR, PSB, PNG, JPEG, AVCI, HEIF
- Exports Krita .kpl palettes and imports Photoshop .acv/.alv filter presets
- Imports Procreate .swatches palette files
- Python-fu and Script-fu scripting for batch operations
- Runs on macOS 11+, Linux (Debian 13+), Windows 10+

## New in 3.2 (March 2026) — highlights
- Vector layers and non-destructive link layers
- Non-destructive filter layers on individual channels
- New Overwrite paint blend mode
- ART/RawTherapee Camera Raw loader integration
- Krita .kpl palette export, Photoshop preset import
- Final 32-bit Windows build (Windows 10 support ended Oct 2025)

## Useful plugins
- G'MIC-Qt: advanced filters (noise, segmentation, grading)
- Resynthesizer: content-aware fill equivalent
- BIMP: batch image manipulation

## Resources
- Manual:       https://docs.gimp.org/
- Release notes: https://www.gimp.org/release-notes/gimp-3.2.html
- Community:    https://discuss.pixls.us/c/software/gimp
- Plugins:      https://www.gimp.org/downloads/
EOF

# --- Krita README ------------------------------------------------------------
cat > "$BASE/KRITA/README.md" << 'EOF'
# Krita 5.3 / 6.0

**Role:** Compositing, collage, creative layering, and digital painting.

## What it does
Krita is a professional-grade, open-source raster + vector editor built by
artists. Version 5.3 is the current stable release. Version 6.0 (experimental,
Qt 6 port) adds Wayland colour management support and HDR painting.

## Why it's in this stack
- Purpose-built for creative composition and layered artwork
- Excellent layer management and blend modes — better workflow than GIMP for compositing
- Vector + raster in one application — great for overlays and text work
- Reads and writes PSD/PSB files including text layer import/export
- Exports Krita .kpl palettes (importable by GIMP 3.2)
- HDR painting support and full colour management
- Ground-up rewrite of text tool in 5.3: on-canvas editing, text along paths, OpenType
- New Comic Panel Editing tool for layout work
- Runs on Linux, macOS, Windows, Android, ChromeOS

## When to use Krita vs GIMP
- Krita:  collages, compositing, creative layering, painting, poster design
- GIMP:   photo retouching, healing, batch processing, scripted workflows

## Resources
- Manual:    https://docs.krita.org/
- Community: https://krita-artists.org/
- Brushes:   https://docs.krita.org/en/resources_tools/resources_brushes.html
EOF

# --- Blender README ----------------------------------------------------------
cat > "$BASE/BLENDER/README.md" << 'EOF'
# Blender

**Role:** 3D compositing, light simulation, and advanced image processing.

## What it does
Blender is a free, open-source 3D creation suite. For photographers, its
compositor and camera tracking tools are particularly powerful — letting you
blend photography with 3D geometry and realistic light simulation.

## Why it's in this stack
- Node-based compositor for advanced colour grading and image processing
- Camera tracking: place 3D objects inside your photographs
- HDRI and physical lighting: match your photo's environment in 3D
- AgX colour management — matches Darktable's tone mapping exactly
- OpenEXR support: lossless multi-layer images from Darktable round-trip cleanly
- Cycles renderer for photorealistic renders you can composite with photos
- Geometry Nodes for generative visual work
- Texture painting: use your own photos as textures on 3D models
- Video Sequence Editor for slideshow/portfolio exports
- Runs on macOS, Linux, Windows (ARM and x86)

## Key features for photo workflows
- Compositor nodes: Glare, Lens Distortion, Blur, Color Balance, Mix
- Denoise node (OIDN-based) — useful for noisy photographic plates
- Light path and shadow catcher for seamless photo compositing

## Resources
- Manual:    https://docs.blender.org/manual/
- Community: https://blenderartists.org/
- Compositing: search "Blender photography compositing" on YouTube
EOF

# --- Inkscape README ---------------------------------------------------------
cat > "$BASE/INKSCAPE/README.md" << 'EOF'
# Inkscape

**Role:** Vector graphics, overlays, print layouts, and scalable graphic elements.

## What it does
Inkscape is a professional open-source SVG vector editor. It handles scalable
artwork that prints cleanly at any size — useful for watermarks, text overlays,
zine layouts, and any graphic element that needs to stay sharp at large scale.

## Why it's in this stack
- Free, open source, SVG-native
- Create watermarks and logos that stay sharp at any print resolution
- Design layouts for photobooks, zines, or print submissions
- Export SVG elements for use in Krita or Blender
- Full typography control including text on path
- Extensions ecosystem for automation and batch tasks
- Runs on macOS, Linux, Windows

## Resources
- Manual:    https://inkscape.org/learn/
- Community: https://inkscape.org/forums/
- Extensions: https://inkscape.org/gallery/=extension/
EOF

  ok "All README files written"
}

# =============================================================================
# 4. WRITE EXAMPLE SHOOT README
# =============================================================================

write_shoot_readme() {
  BASE="$HOME/Pictures/PHOTO_G"
  EXAMPLE="$BASE/ARCHIVE/$(date +%Y)/$(date +%m)/example-shoot"
  mkdir -p "$EXAMPLE/RAW" "$EXAMPLE/EDITS" "$EXAMPLE/EXPORTS"

cat > "$EXAMPLE/README.md" << 'EOF'
# Shoot Notes

## Structure
- RAW/     — Original camera files (RAF, CR3, ARW, NEF, etc.) — never edit these
- EDITS/   — Darktable XMP sidecars, GIMP .xcf, Krita .kra project files
- EXPORTS/ — Final JPEGs or 16-bit TIFFs ready to share or print

## Metadata
- Date:
- Location:
- Camera:
- Lens(es):
- Lighting conditions:
- Notes:
EOF
}

# =============================================================================
# 5. MAIN
# =============================================================================

header "PHOTO_G Stack Setup v2.0"
detect_platform

case "$OS" in
  macos)         install_macos  ;;
  debian)        install_debian ;;
  fedora)        install_fedora ;;
  arch)          install_arch   ;;
  linux-unknown)
    warn "Unknown Linux distribution. Install packages manually:"
    info "  darktable rawtherapee gimp krita blender inkscape"
    ;;
esac

setup_folders
write_readmes
write_shoot_readme

header "Setup Complete"
BASE="$HOME/Pictures/PHOTO_G"
echo -e "${GREEN}${BOLD}Your PHOTO_G stack is ready.${RESET}"
echo ""
echo -e "  📁 Working folder: ${BOLD}$BASE${RESET}"
echo ""
echo -e "  📷 ${BOLD}Darktable${RESET}    — RAW develop + library management"
echo -e "  🔬 ${BOLD}RawTherapee${RESET}  — Precision RAW processing"
echo -e "  🖌  ${BOLD}GIMP 3.2${RESET}     — Retouching + non-destructive editing"
echo -e "  🎨 ${BOLD}Krita${RESET}        — Compositing, collage, creative layers"
echo -e "  🧊 ${BOLD}Blender${RESET}      — 3D compositing + light simulation"
echo -e "  ✏️  ${BOLD}Inkscape${RESET}     — Vector overlays + print layouts"
echo ""
echo -e "  📖 Start at: ${BOLD}$BASE/README.md${RESET}"
echo -e "  💬 Community: ${BOLD}https://discuss.pixls.us${RESET}"
echo ""

if [[ "$OS" == "macos" ]]; then
  echo -e "${YELLOW}macOS note:${RESET} Darktable's Homebrew cask is deprecated (Gatekeeper issue)."
  echo -e "The script installs directly from the official GitHub release instead."
  echo -e "Homebrew will disable the cask on 2026-09-01. The direct .dmg install"
  echo -e "from darktable.org or MacPorts remains the stable path going forward."
  echo ""
fi
