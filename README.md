# ScoreFlow - PDF Viewer for Sheet Music

A macOS and Windows desktop PDF viewer built with Flutter, focused on displaying sheet music with simple and efficient navigation.

## Features

- **PDF File Opening**: Open PDF files using native file picker
- **Recent Files**: Automatically track and display recently opened files
- **Multiple Tabs**: Open several documents at once and switch or reorder tabs
- **Multi-Page View**: View pages side by side (book spread) for better context
- **Keyboard Navigation**: Navigate through pages using arrow keys and Page Up/Down
- **Page Navigation**: Navigate through PDF pages with previous/next buttons or jump to a specific page
- **Bookmarks Sidebar**: Browse and jump to the PDF's outline/bookmarks
- **Search**: Find text within the document and step through matches
- **Annotations**: Add, move, edit, and delete text annotations with undo/redo
- **Focus Mode**: Distraction-free, full-bleed viewing optimized for sheet music
- **State Management**: Built with Flutter Bloc for predictable state management

## Architecture

The application follows a clean architecture pattern with feature-based organization:

```sh
lib/
├── main.dart                          # App entry point
├── core/                              # App-wide config, theme, constants
└── features/
    └── pdf_viewer/
        ├── bloc/                      # State management (pdf viewer, tabs, annotations)
        ├── models/                    # Data models (recent file, tab, annotation, ...)
        ├── repositories/              # Data persistence
        └── ui/                        # Screens and widgets
```

## Key Technologies

- **Flutter**: Cross-platform UI framework
- **flutter_bloc**: State management solution
- **pdfrx**: Native PDF rendering with good performance
- **file_picker**: Native file selection dialogs
- **shared_preferences**: Local storage for recent files
- **equatable**: Value equality for better state management

## Install ScoreFlow

- **macOS** — Download `scoreflow-macos.dmg` from [GitHub Releases](https://github.com/mentoc3000/scoreflow/releases) and drag `scoreflow.app` into Applications.
- **Windows 11 x64** — Download the unsigned `scoreflow-windows-x64.zip` from the same release. Install the [Microsoft Visual C++ v14 x64 Redistributable](https://learn.microsoft.com/en-us/cpp/windows/latest-supported-vc-redist/) if it is missing. Extract the entire ZIP, then run `scoreflow.exe` from the extracted folder.

## Build from Source

Use Flutter 3.38.3 with Dart 3.10.1.

### macOS

Install Xcode and CocoaPods, then run `flutter pub get`. Use `flutter run -d macos` for development or `flutter build macos --release` to produce `build/macos/Build/Products/Release/scoreflow.app`.

### Windows

1. Install Visual Studio 2022 with the **Desktop development with C++** workload.
2. Enable [Developer Mode](https://learn.microsoft.com/en-us/windows/advanced-settings/developer-mode) on the build machine for the PDFium build's symbolic links.
3. Run `flutter doctor -v` to verify the toolchain, then run `flutter pub get` and `flutter run -d windows`.
4. Run `flutter build windows --release` on Windows x64. The output is in `build/windows/x64/runner/Release/`. Keep the executable, DLLs, and `data/` directory together.

## Usage

### Opening a PDF

- Click the "Open PDF" button on the home screen
- Select a PDF file from your file system
- The file will open in the viewer

### Navigating Pages

**Keyboard Shortcuts:**

- **Arrow Keys**: Left/Up for previous page, Right/Down for next page
- **Page Up**: Go to previous page
- **Page Down**: Go to next page
- **Ctrl+F on Windows / Command+F on macOS**: Search within the PDF
- **Ctrl+B on Windows / Command+B on macOS**: Toggle the outline sidebar
- **Ctrl+Shift+F on Windows / Command+Shift+F on macOS**: Toggle focus mode. Press **Esc** to exit it.
- **Ctrl+Z / Ctrl+Shift+Z on Windows** and **Command+Z / Command+Shift+Z on macOS**: Undo and redo annotations

**Mouse/Trackpad:**

- Use the Previous/Next buttons at the bottom
- Click on the page number field to jump to a specific page
- Swipe horizontally to scroll between pages

### Multi-Page View

The viewer displays pages optimally based on the document:

- **Single page PDFs**: Page is centered on screen
- **Multi-page PDFs**: Two pages displayed side by side (like a book)

When navigating:

- **Next/Previous buttons or arrow keys**: Advance by one spread (2 pages)
- **Swipe left/right**: Navigate between spreads
- **Page number input**: Jump to any specific page

This two-page spread layout is perfect for sheet music where you want to see both pages of a score simultaneously.

### Recent Files

- Recently opened files appear on the home screen
- Click any recent file to open it quickly
- Recent files persist across app restarts
- Up to 10 recent files are tracked

### Closing a PDF

- Click the back arrow in the top-left corner
- Returns to the home screen showing recent files

## macOS File Permissions

The macOS app requires file access permissions to open PDF files. These are configured in:

- `macos/Runner/DebugProfile.entitlements`
- `macos/Runner/Release.entitlements`

The app uses:

- `com.apple.security.files.user-selected.read-only` and `com.apple.security.files.user-selected.read-write` entitlements for file picker access
- **Security-scoped bookmarks** to persist file access permissions across app launches

### How File Access Works

1. **First Open**: When you open a PDF via the file picker, macOS grants permission and the app creates a security-scoped bookmark
2. **Recent Files**: The bookmark is stored with the file path, allowing persistent access
3. **Future Opens**: The app uses the bookmark to restore access permissions automatically

This ensures that files in cloud storage locations (like Google Drive) can be opened reliably from the recent files list.

## Testing

Run tests with:

```bash
flutter test
```

Run analysis:

```bash
flutter analyze
```

## New Features in Latest Update

### 1. Keyboard Navigation

All arrow keys and Page Up/Down now work for navigation:

- **Left Arrow / Up Arrow / Page Up**: Previous page
- **Right Arrow / Down Arrow / Page Down**: Next page

### 2. Multi-Page Horizontal View

- See two pages side by side in a book-style spread
- The current page is highlighted with a shadow
- Smooth swiping between pages with gesture support
- Navigation controls stay synchronized with swipes

## Future Enhancements

Potential features for future versions:

- Thumbnail sidebar for quick page navigation
- Print support
- Customizable page gap spacing
- Dark mode support

## License

This project is created as a demonstration application.
