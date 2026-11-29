# Smart Cleaner

A native macOS cleaner (SwiftUI, macOS 13+, Apple Silicon and Intel), with a spinning neon orb that crackles with electricity.

## Tabs
| Tab | What it does |
|---|---|
| **Smart Scan** | One click finds junk and measures your Home folder. Shows last scan, junk, memory and large files. The orb spins faster while scanning. |
| **Cleanup** | User caches, logs, Xcode junk, old installers in Downloads, and the Trash, each with its size. Pick items and clean them; everything goes to the Trash (except items already in the Trash). |
| **Storage** | What's taking space on your disk: used/free space, a breakdown **by file type** (videos, audio, photos, documents, archives, apps, developer, caches, other) with file counts and %, a **by location** folder browser you can drill into, and the **largest files** (filter by type). Scan Home, the whole disk, or any folder. |
| **Large Files** | Every file over the limit (100 MB by default), sortable by size, name or date, filterable by type. Select and move to the Trash. |
| **Applications** | Apps by size, version, last used, and the leftover support files they keep in ~/Library. Uninstall moves the app and its leftovers to the Trash. |
| **Performance** | Live memory and disk rings, compressed memory, uptime, thermal state. |
| **Settings** | Large-file limit, hidden files, scan location, Full Disk Access shortcut. |

## Build
GitHub Actions (`.github/workflows/smart-cleaner.yml`) builds a universal `.app`, signs it ad-hoc and
packages it as `SmartCleaner-<version>.pkg` (installs to /Applications). Download it from the run's
**Artifacts** section.

Local build: `cd SmartCleaner && swift build -c release`.

## First launch
The package isn't notarized, so macOS warns the first time. Right-click the .pkg and choose **Open**
(or allow it in System Settings › Privacy & Security). For whole-disk scans and the Trash, add
Smart Cleaner under Privacy & Security › Full Disk Access.
