<div align="center">

<img src="../icon.svg" alt="Biblioteca do Vazio" width="72" />

# Biblioteca do Vazio

A tactile, diegetic 3D environment for browsing local archives, built in Godot 4.8 with lightweight procedural OpenGL 3.3 rendering.

[![Release v1.0.0](https://img.shields.io/badge/release-v1.0.0-b0824a?style=flat-square)](https://github.com/MKDV13/biblioteca-vazio/releases/latest)
[![Godot 4.8](https://img.shields.io/badge/Godot-4.8.stable-478cbf?style=flat-square)](https://godotengine.org/)
[![OpenGL 3.3](https://img.shields.io/badge/OpenGL-3.3%20%28gl__compatibility%29-3a5f4b?style=flat-square)](#technical-reference)
[![Windows x64](https://img.shields.io/badge/platform-Windows%20x64-2b3038?style=flat-square)](#quick-start-windows-x64)
[![10 Languages](https://img.shields.io/badge/languages-10-6b5a2e?style=flat-square)](#overview)
[![414/414 Tests](https://img.shields.io/badge/tests-414%2F414-2e6b4f?style=flat-square)](#technical-reference)

🇧🇷 [Português](../README.md) · 🇺🇸 **English**

[Overview](#overview) · [Quick Start](#quick-start-windows-x64) · [Controls](#controls--shortcuts) · [Technical Reference](#technical-reference) · [Credits & License](#credits--license)

</div>

<table>
  <tr>
    <td width="50%" align="center">
      <img src="screenshots/void_desk.png" alt="Lamp-lit desk with bookshelves emerging in Pure Void mode" width="100%" /><br />
      <sub><strong>Pure Void mode</strong> — lamp-lit desk with bookshelves emerging out of the open void.</sub>
    </td>
    <td width="50%" align="center">
      <img src="screenshots/hero_desk.png" alt="Lamp-lit desk with circular bookshelves and Taygeta gallery in the background" width="100%" /><br />
      <sub><strong>Taygeta Gallery</strong> — progressive circular architecture surrounding the desk.</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <img src="screenshots/clock_scroll.png" alt="Brass drum clock with retractable statistics scroll open" width="100%" /><br />
      <sub><strong>Brass drum clock</strong> — real-time system clock with a retractable parchment scroll of statistics.</sub>
    </td>
    <td width="50%" align="center">
      <img src="screenshots/reading_3d_or_2d.png" alt="Open apocryphal book on the desk with editorial typography and procedural diagram" width="100%" /><br />
      <sub><strong>3D desk reading</strong> — procedural pages with bitmap typography, diagrams, and physical sticky pads.</sub>
    </td>
  </tr>
</table>

---

## Overview

- **Tactile, diegetic 3D space:** on-demand bookshelves arranged on a circular floor plan (`ShelfBlock` via `MultiMeshInstance3D`), progressive architecture from *Pure Void* to the *Library of Taygeta* (2, 5, and 10 tiers), lamp lighting with filament thermal inertia, retractable reading lectern, physical Text/Image toggle switch, draggable sticky note pads, and a recent books stack.
- **3D Reading & 2D Reader:** bound 3D books on the desk and double-sided loose sheets (with animated page flip/swap), alongside the 2D Reader (`BookReaderPanel`) featuring three themes (*Ivory Paper*, *Sepia Night*, *High Contrast*), focus mode, page-turn foley, adjustable font/column width, and sticky notes exportable to `.md`.
- **Local archive & supported formats:** three-layer catalog (`sources` → `anchors` → pure dynamic shelf projections) with on-demand media loading for `.txt`, `.md`, `.csv`, `.json`, images (`.png`, `.jpg`, `.jpeg`, `.webp`), Notion `.zip` exports, and optional extraction of `.pdf`, `.docx`, `.xlsx`, `.xlsm`, and `.pptx` via the local Python `sidecar/`. First launch opens the read-only sample in `res://data/sample_library.json`; user changes persist to `user://library.json`.
- **Menger Sponge & Apocrypha:** procedural exploration mode (`MengerSpongeRig`) with an acoustic pulse, 5 anomaly types, and 8 relics (5 loose slips, brass tuning fork, amber loupe, and sub-archive codex) displayed on the desk/pedestal with 3D text. Includes a parallel catalog of 16 apocryphal books (8 built-in + 8 in `data/apocrypha_dreams.json`) with procedural diagrams, 3 psychological intensity levels, and 8 individual phobia/trigger toggles.
- **100% procedural PCM audio:** all sound is synthesized in real time by `VoidAudioPlayer` (`MIX_RATE = 22050`) with zero external `.wav` or `.ogg` assets — covering 3 atmospheric moods (*Amber Vigil*, *Cold Rain*, *Pure Silence*), desk and page foley, 3D footsteps, a brass tuning fork, and spatial clock ticking.
- **Real-time brass drum clock:** `DeskClockRig` tracks system time and unfurls a retractable side scroll showing total time spent, first-opened date, documents opened (total and unique), pages turned, sticky notes created, and Menger Sponge progress (`LibraryStatsStore`).
- **10 live languages:** instant switching in settings between `pt_br`, `en`, `es`, `de`, `fr`, `it`, `pl`, `ru`, `tr`, and `uk`, covering UI, catalog/media errors, relics, and all 16 apocryphal volumes.

---

## Quick Start (Windows x64)

1. Download `BibliotecaDoVazio-v1.0.0-win64.zip` and `SHA256SUMS.txt` from the [latest release (`v1.0.0`)](https://github.com/MKDV13/biblioteca-vazio/releases/latest).
2. Extract the `.zip` archive into any folder, keeping `BibliotecaDoVazio.exe` and `BibliotecaDoVazio.pck` together in the same directory.
3. Run `BibliotecaDoVazio.exe`.

> [!WARNING]
> **Windows SmartScreen & Integrity Check**
>
> The `v1.0.0` executable is not signed with a paid code-signing certificate, so Windows SmartScreen may show an unrecognized app warning. Before running it, verify the `.zip` SHA-256 hash in Windows CMD against the `SHA256SUMS.txt` file attached to the release:
>
> ```cmd
> certutil -hashfile BibliotecaDoVazio-v1.0.0-win64.zip SHA256
> type SHA256SUMS.txt
> ```
>
> Expected hash for `BibliotecaDoVazio-v1.0.0-win64.zip`:
> `08e47d84e62da669c43e8574199bc54a285f3c9e466f9e25a6f31e151b8c3f5b`

**Optional sidecar (PDF / Office):** to import and read `.pdf`, `.docx`, `.xlsx`, `.xlsm`, and `.pptx`, keep the `sidecar\` folder next to the executable with Python 3 installed and install `sidecar\requirements.txt`:

```cmd
pip install -r sidecar\requirements.txt
```

Declared dependencies: `pypdfium2`, `python-docx`, `openpyxl`, and `python-pptx`. `.txt`, `.md`, `.csv`, `.json`, images, and Notion `.zip` archives work natively without Python.

---

## Controls & Shortcuts

### 3D Exploration

| Key / Action | Function |
| :--- | :--- |
| `WASD` | Walk through the void / Menger Sponge corridors |
| `Tab` | Toggle look mode (captured aim) / free cursor |
| `Right Click` | Look around (cursor mode) / zoom (walk mode) |
| `Scroll` / `Z` | Gradual optical zoom (scroll) or hold (`Z`) |
| `Click` / `E` | Pick up book, place on desk, or interact |
| `Q` | Raise or retract bookshelves |
| `R` | Quickly return to the desk |
| `F` | Trigger acoustic pulse (inside the Menger Sponge) |
| `Ctrl+K` | Global search and quick actions (`/` commands, `#tag` filters) |
| `M` | Open Archive Manager |
| `Esc` | Close topmost modal / open Pause Menu |
| `F1` | Toggle help and shortcuts overlay |

### Reading Desk

| Key / Action | Function |
| :--- | :--- |
| `L` | Turn desk lamp on / off |
| `T` | Pull / push reading lectern |
| `Click pages` / `←` `→` | Turn page in the 3D book or swap loose sheet |
| `Center / crease` | Open current book in the 2D Reader |
| `Sticky tabs` | Jump directly to the marked page |
| `Color pads` | Click: arm note and open reader · Drag: reposition on desk |
| `Recent stack` | Reopen recently consulted books |
| `Brass drum clock` | Click / `E` to unfurl or retract the statistics scroll |

### 2D Reader

| Key / Action | Function |
| :--- | :--- |
| `PageUp` / `←` | Previous page |
| `PageDown` / `→` | Next page |
| `+` / `-` | Zoom in or out (image mode) |
| `F` | Toggle focus mode |
| `Ctrl+S` | Save selected sticky note |
| `Esc` | Cancel sticky-note drag or close reader |

---

## Technical Reference

<details>
<summary><strong>1. Architecture & Repository Structure</strong></summary>

The project enforces a strict **3-layer** data architecture: `sources` (closed origins) → `anchors` (`source_id` + `locator`, lowercase tags without `#`, `meta`) → pure dynamic shelf projections. Every script under `core/` extends `RefCounted` and never references `Node`, `SceneTree`, or UI controls; scenes and panels read exclusively through `CatalogRepository` (`schema_version: "1.0.0"`).

```text
biblioteca-vazio/
├── core/
│   ├── adapters/       # Importers (.txt/.md/.csv/.json, folders, Notion .zip, PDF/Office sidecar) & .md exporter
│   ├── data/           # CatalogRepository, atomic stores (reading, apocrypha, Menger, stats), Localization & on-demand loader
│   ├── queries/        # Pure shelf projections, search, camera micro-physics, atmosphere, Menger Sponge & Taygeta math
│   ├── render/         # Procedural mesh, texture, material, bitmap page, diagram factories & DeskShadowConfig
│   └── services/       # UpdateChecker (GitHub releases API check)
├── scenes/             # LibraryVoidScene, DeskBookRig, DeskClockRig, ShelfBlock, TaygetaArchitectureRig, MengerSpongeRig, VoidAudioPlayer
├── shaders/shadows/    # Analytical GL 3.3 shaders (desk_area_shadow.gdshaderinc, void_floor_shadow.gdshader, dais_shadow_multiply.gdshader)
├── ui/                 # DeskHud, BookReaderPanel, CommandPalette, LibraryManager, ImportDialog, Settings, Help, Pause, Preview
├── data/               # sample_library.json, sample_sources/, apocrypha_dreams.json & 10 locales in i18n/ (+ apocrypha/ overlays)
├── sidecar/            # extract_doc.py (optional Python daemon for PDF/DOCX/XLSX/XLSM/PPTX) & pytest suite
├── tests/              # test_runner.gd & headless test suites (414 tests)
└── docs/               # README.en.md & screenshots (docs/screenshots/)
```

| Core module | Responsibility |
| :--- | :--- |
| `core/data/catalog_repository.gd` | Schema `1.0.0` validation, tag normalization, and `.tmp`/`.bak` atomic writes. |
| `core/data/on_demand_media_loader.gd` | Paged on-demand loading (current page ±1 neighbor in the 2D Reader, released on close). |
| `core/render/desk_shadow_config.gd` | Packs up to `20` small desk analytical shadow casters for the shaders. |
| `scenes/desk_book_rig.gd` | Articulated 3D book (cover, spine, arched pages, tabs) and double-sided loose-sheet mode. |
| `scenes/desk_clock_rig.gd` | Real-time brass drum clock with hands and retractable `Label3D` parchment scroll. |
| `scenes/menger_sponge_rig.gd` | Recursive geometry, acoustic pulse shader, anomalies, and relic niches. |
| `scenes/void_audio_player.gd` | Real-time PCM synthesis engine with lazy caching and 3D spatial voice pool. |
| `core/adapters/sidecar_runner.gd` | On-demand communication with `sidecar/extract_doc.py` (local daemon and temp cleanup). |

</details>

<details>
<summary><strong>2. OpenGL 3.3 / Intel HD Graphics 4000 Engineering & PCM Audio</strong></summary>

- **Mandatory renderer:** `gl_compatibility` (OpenGL 3.3 / ANGLE D3D11) — no Vulkan, `Forward+`, `Mobile`, `SDFGI`, `VoxelGI`, `SSR`, `SSAO`, `SSIL`, `volumetric_fog_*`, or `ReflectionProbe`.
- **Lighting & instancing budget:** exactly **1** dynamic `OmniLight3D` (with lamp filament thermal inertia), books/spines/tabs/dust/architecture rendered via `MultiMeshInstance3D`, and traditional distance fog (`fog_enabled`).
- **Analytical shader shadows:** `shaders/shadows/desk_area_shadow.gdshaderinc`, `void_floor_shadow.gdshader`, and `dais_shadow_multiply.gdshader` cast soft desk/leg shadows (8-sample Vogel disk), cheap Contact AO, and up to `MAX_SMALL_DESK_CASTERS = 20` small tabletop casters (sticky pads, switch, clock, loose slips, codex, tuning fork, loupe, and letter).
- **Zero prohibited external assets:** 100% procedural (~1 MB of source/resources), no external TTF fonts (bitmap 3D page typography via `ProceduralPageComposer` / `BitmapTypography`), no external `.wav`/`.ogg` banks, and no `COMPRESS_S3TC` resources.
- **Procedural DSP (`VoidAudioPlayer`):** PCM synthesis at `MIX_RATE = 22050` using TPT SVF and anti-fatigue 2-pole lowpass filtering, `+6.0 dB` compensation gain (`MASTER_GAIN_BOOST_DB`), and a master `AudioEffectLimiter`.
- **Atomic persistence:** `CatalogRepository.write_text_file_atomic()` writes to `.tmp`, calls `flush()`, rotates a `.bak` backup, and promotes the target file, with automatic recovery from empty or corrupted JSON.

</details>

<details>
<summary><strong>3. Development, Testing (414/414) & Local Build</strong></summary>

Local requirements: **Godot `4.8.stable`** (console binary on Windows CMD) and optionally **Python 3** with `sidecar\requirements.txt` / `sidecar\requirements-dev.txt`.

```cmd
set "GODOT_BIN=C:\Users\Matheus\Desktop\Godot_v4.8-stable_win64_console.exe"

:: Reimport resources and class_name entries
"%GODOT_BIN%" --headless --path . --import

:: Full headless test suite (414/414)
"%GODOT_BIN%" --headless --path . --script res://tests/test_runner.gd
echo EXIT_CODE=%ERRORLEVEL%

:: OpenGL 3.3 smoke test (checks [BOOT_OK] and zero critical errors)
"%GODOT_BIN%" --path . --fixed-fps 60 --quit-after 180 res://scenes/main.tscn > _smoke_gl3.log 2>&1
findstr /C:"[BOOT_OK]" _smoke_gl3.log
findstr /C:"CrashHandlerException" /C:"SCRIPT ERROR" /C:"ERROR:" /C:"Parse Error" _smoke_gl3.log
del /f /q _smoke_gl3.log

:: Python sidecar tests (optional)
pytest sidecar\tests

:: Local Windows x64 export (uses export_presets.cfg)
"%GODOT_BIN%" --headless --path . --export-release "Windows Desktop" dist\windows\BibliotecaDoVazio.exe
```

The debug panel (`F9`) is locked in release builds; it is enabled only in debug builds, inside the editor, or explicitly via `-- --admin-panel`.

</details>

---

## Credits & License

Created by **Matheus Kennedy Duarte Vieira** ([MKDV13](https://github.com/MKDV13)) — [`MKDV13/biblioteca-vazio`](https://github.com/MKDV13/biblioteca-vazio) (`v1.0.0`).

Licensed under the [MIT License](../LICENSE).
