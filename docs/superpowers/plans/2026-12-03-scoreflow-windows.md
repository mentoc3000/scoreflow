# ScoreFlow for Windows Implementation Plan

**Goal** — Ship a Windows desktop build that opens and navigates sheet music PDFs and restores the user's work across launches.

**Architecture** — Add Flutter's Windows runner to the existing application. Reuse the Dart viewer, blocs, PDFium, native file picker, and persistence formats. Keep platform-specific behavior at the application shell and storage boundaries.

**Toolchain** — Flutter 3.38.3, Dart 3.10.1, Visual Studio 2022 with Desktop development with C++, and GitHub Actions on `windows-2022`.

**Baseline** — On macOS at `86ff659`, `flutter analyze --no-pub` reported no issues and `flutter test --no-pub` passed all 45 tests. The repository has only a macOS runner, and both workflows currently run on macOS. Windows runtime behavior still needs verification.

## Proposed first release

- Support Windows 11 x64 with an unsigned `scoreflow-windows-x64.zip` on the existing GitHub release. Publish it alongside `scoreflow-macos.dmg` on the same tag. Use the Microsoft Visual C++ v14 x64 Redistributable as a documented runtime prerequisite.
- Cover the native PDF picker, recent files, tabs and restored page state, spreads and keyboard navigation, PDF outline and links, search, focus mode, and local text annotations. Keep the current macOS bundle identity, native menus, security-scoped bookmarks, and data locations.
- Defer native ARM64 and Windows 10 qualification, installer or Store packaging, signing, and Explorer file associations. A signed installer is a distribution option after the portable build has passed acceptance. A second application would duplicate the existing viewer and document state for little benefit given the pinned dependencies' Windows support. [pdfrx 2.2.16](https://pub.dev/packages/pdfrx/versions/2.2.16) · [file_picker 10.3.7](https://pub.dev/packages/file_picker/versions/10.3.7) · [shared_preferences 2.5.3](https://pub.dev/packages/shared_preferences/versions/2.5.3)

## Implementation sequence

### 1. Build the runner and open a PDF on Windows

**Files** — `windows/`, `.metadata`, `pubspec.yaml`, `lib/main.dart`, `test/widget_test.dart`.

- [ ] On an x64 Windows development host, install the pinned Flutter SDK and the Visual Studio C++ workload. Run `flutter doctor -v` and `flutter devices`. Both should recognize the Windows toolchain and desktop device. Generate the runner with `flutter create --platforms=windows .` and review the diff for Windows scaffolding and the corresponding metadata entry. [Flutter Windows setup](https://docs.flutter.dev/platform-integration/windows/setup)
- [ ] Keep `scoreflow.exe` as the binary name and `ScoreFlow` as the window title and product name. Set a stable `CompanyName` of `ScoreFlow` in `windows/runner/Runner.rc`. The pinned Windows preferences backend uses executable metadata to choose its app-data directory, so check that the chosen identity is consistent across debug and release builds. Generate the Windows icon from `assets/icon/app_icon.png` with the existing launcher icon tool.
- [ ] Extend `test/widget_test.dart` to pump `ScoreFlowApp` under Windows and macOS target-platform overrides. Assert that both show `Open PDF`, that the Windows tree has no `PlatformMenuBar`, and that the macOS tree has one. In `ScoreFlowApp.build`, construct the shared `MaterialApp` and mount the existing `PlatformMenuBar` only when `defaultTargetPlatform` is `TargetPlatform.macOS`.
- [ ] Probe `cmake -E create_symlink` with temporary paths using the same CMake executable that Flutter resolves from Visual Studio. The locked `pdfium_flutter` 0.1.7 CMake script downloads x64 PDFium and requires symlink creation. Enable Developer Mode on the build host if required. If the hosted runner still fails the probe, validate a targeted dependency fix or a Windows runner with symlink support. With the runner changes in place and a clean build directory, run `flutter run -d windows` and `flutter build windows --release`. [PDFium Flutter 0.1.7](https://pub.dev/packages/pdfium_flutter/versions/0.1.7) · [Windows Developer Mode](https://learn.microsoft.com/en-us/windows/advanced-settings/developer-mode)
- [ ] Launch `build/windows/x64/runner/Release/scoreflow.exe`. Use the native picker to open a multipage PDF with selectable text and an outline. Verify that the first spread renders and the outline loads. Capture the build log and confirm `pdfium.dll` is beside the executable. This is the first implementation checkpoint.

### 2. Verify file access, persistence, and recovery

**Files** — `lib/main.dart`, `lib/features/pdf_viewer/repositories/annotation_repository.dart`, `lib/features/pdf_viewer/ui/tabbed_viewer_screen.dart`, `pubspec.yaml`, `pubspec.lock`, and focused tests under `test/features/pdf_viewer/`.

- [ ] Reuse the existing `OpenFileRequested` and `RecentFileOpened` paths. On Windows, prove that `FilePicker` returns a usable path and that `PdfDocument.openFile` renders a file such as `C:\Users\…\Sheet Music\Étude – 夜.pdf`. Verify the basename in the tab and recents, native dialog cancellation, the last-used directory, and reopen after restarting. Keep the macOS bookmark calls behind the existing guards. [PDFium's Windows UTF-8 filename support](https://pdfium.googlesource.com/pdfium/%2B/98e0feb735a547c51f31b1da6aa9004542ef728c)
- [ ] Resolve the Windows render cache and annotation directory using the existing `path_provider` package promoted to a direct dependency at the locked 2.1.5 version in `pubspec.lock`. Use `getApplicationCacheDirectory()` for `pdfrx_cache` and `getApplicationSupportDirectory()` for `annotations`. The pinned Windows backend resolves these under Local AppData and Roaming AppData, respectively. Retain the macOS directory branches, annotation JSON schema and filename hash, and existing preference keys. Launch the Windows app from a different working directory to confirm it still uses the same per-user storage.
- [ ] Add `test/features/pdf_viewer/repositories/annotation_repository_test.dart` with a temporary support directory injected through `AnnotationRepository({Directory? supportDirectory})`. In `saving a second edit replaces the same annotation file`, save twice for one PDF, load with a fresh repository instance, and assert the second text and coordinates, one final JSON file, and no leftover temporary file. Run this on Windows and macOS. Retain the same-directory temporary-file replacement if it passes. If replacement fails on Windows, preserve the previous valid file and add a test for the failing write before changing the replacement logic.
- [ ] Add `test/features/pdf_viewer/ui/tabbed_viewer_screen_test.dart` to reproduce recovery from an unavailable active tab. With two saved document tabs, return `PdfViewerError` for the first, select the second, and assert that the viewer dispatches `RecentFileOpened` for its path. The current tab switch handles `PdfViewerInitial` and a different `PdfViewerLoaded` document. Add `PdfViewerError` to that load path if the test reproduces the gap, and verify that the failed tab's pending page state never applies to the second document.
- [ ] Verify on Windows with two real PDFs. Change the active page and focus or bookmark state, then quit and relaunch. Check the active tab, page, recent-file reopen, and latest annotation edit. Repeat with the active PDF moved or deleted and confirm a readable error and recovery through the other tab or a new file. Try a corrupt PDF and confirm the viewer can open a valid file next.

### 3. Verify Windows keyboard and display behavior

**Files** — `lib/features/pdf_viewer/ui/pdf_viewer_screen.dart`, `ui/widgets/bookmark_sidebar.dart` and `ui/widgets/annotation_toolbar.dart` under that feature, `test/features/pdf_viewer/ui/`, and `README.md`.

- [ ] Keep the existing viewer keyboard handlers. Use `Theme.of(context).platform` at the three widget call sites to render `Ctrl+B`, `Ctrl+Shift+F`, `Ctrl+Z`, and `Ctrl+Shift+Z` on Windows. Preserve the existing Command labels on macOS. Document `Ctrl+F` for search and `Esc` to exit focus mode.
- [ ] Add widget coverage for Windows shortcut labels and one `Ctrl+Shift+F` press toggling focus mode once. Smoke-test `Ctrl+F`, `Ctrl+B`, `Ctrl+Z`, `Ctrl+Shift+Z`, `Esc`, arrow keys, Page Up/Down, Home/End, and bookmark navigation in the running app. While editing search or annotation text, confirm that arrow keys and text-editing shortcuts act on the field without turning a page or undoing a PDF annotation. Add a focused regression for any conflict found.
- [ ] Verify single pages and spreads at 100% and 150% Windows display scaling, including resizing and maximizing. Use a representative sheet-music PDF to check legibility, clickable controls, and movement between spreads.

### 4. Build and publish the full release bundle

**Files** — `.github/workflows/test.yml`, `.github/workflows/release.yml`, `scripts/package-windows.ps1`, and `README.md`.

- [ ] Add a `windows-2022` job to `test.yml` with the existing Flutter 3.38.3 pin, the symlink check, `flutter pub get`, `flutter analyze`, `flutter test`, and `flutter build windows --release`. Keep the existing macOS test/build job. Use the packaging script in CI and upload the ZIP as a workflow artifact for acceptance testing. [GitHub Windows 2022 runner image](https://github.com/actions/runner-images/blob/main/images/windows/Windows2022-Readme.md)
- [ ] Have `scripts/package-windows.ps1` accept `-BundleDirectory` and `-OutputZip`. Archive the release directory contents with the EXE, all DLLs, and `data/` together at the ZIP root. Fail on a missing `scoreflow.exe`, `flutter_windows.dll`, `pdfium.dll`, `data/icudtl.dat`, or `data/flutter_assets/`. Check the archive after extraction and include the bundled PDFium notices with the distribution. [Flutter ZIP distribution](https://docs.flutter.dev/platform-integration/windows/building#building-your-own-zip-file-for-windows)
- [ ] Split `release.yml` into macOS and Windows artifact builds and one asset collection job that depends on both. Preserve the DMG filename and existing tag trigger. Set the Windows executable version via `--build-name` using the tag version on tag pushes and the `pubspec.yaml` version in a manual rehearsal. Have the collection job download both archives and fail on missing assets. Add `workflow_dispatch` to rehearse that handoff. On a tag push, the same job attaches both files to a draft GitHub release for final smoke testing.
- [ ] Document Windows build requirements separately from running the downloaded app. Users install the Microsoft Visual C++ v14 x64 Redistributable if needed, extract the full archive, and launch `scoreflow.exe`. Describe the unsigned first release and link to the official runtime download. [Microsoft Visual C++ Redistributable](https://learn.microsoft.com/en-us/cpp/windows/latest-supported-vc-redist/)

## Release acceptance

| Check | Passing evidence |
| --- | --- |
| Clean Windows launch | Extract the CI-built ZIP on a clean Windows 11 x64 VM or PC with the documented runtime. Launch as a standard user with Developer Mode off and no Flutter, Visual Studio, or repo checkout. |
| Native PDF rendering | On that machine, open and reopen the Unicode-path fixture. Render a spread and use search, an outline entry, an internal link, and keyboard navigation. Repeat offline with the local file. |
| Durable state and recovery | Edit an annotation twice, switch tabs, and relaunch. Verify the final edit, active tab, restored page, and recent files. Move the active file and verify a clear error and a working route to another PDF. |
| macOS regression | Green macOS analysis, tests, and build. Smoke-test native menu actions and reopening a previously picked PDF through security-scoped access after relaunch. |
| Release artifacts | Complete the smoke tests on the rehearsal artifact before tagging. Verify both files on the draft release and repeat clean launch and PDF open from its ZIP. Record the tag, commit, and ZIP hash, then publish the tested draft. |
