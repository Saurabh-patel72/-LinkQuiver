# Link Keeper - Getting Started Guide

## Quick Start

### Prerequisites
- Flutter SDK 3.24+ (recommended)
- Android Studio or VS Code with Flutter plugin
- Kotlin 1.7.20+

### On-device AI (Optional)
LinkNest can run GGUF models (e.g. Qwen2.5 1.5B) fully offline on Android using `llama_flutter_android`.

Notes:
- Android **minSdkVersion is 26** (Android 8.0) when on-device AI is enabled in this repo.
- Do **not** ship a 1GB model inside the APK/AAB. Import the `.gguf` file into app storage using the in-app AI settings screen.

### 1. Install Flutter
```bash
# Install from flutter.dev
flutter doctor

# Accept Android licenses
flutter doctor --android-licenses
```

### 2. Setup Project
```bash
cd link_keeper_android

# Get all dependencies
flutter pub get

# Check setup
flutter doctor
```

### 3. Run App
```bash
# On emulator or physical device
flutter run

# Build APK
flutter build apk --release

# Build AAB for Play Store
flutter build appbundle
```

## Project Architecture

### Models (`lib/models/`)
- **link.dart** - SavedLink data model with serialization

### Services (`lib/services/`)
- **database_service.dart** - SQLite database CRUD operations
- **scraper_service.dart** - Web scraping and metadata extraction

### Screens (`lib/screens/`)
- **home_screen.dart** - Main screen with link list, search, filters, and add link screen

### Widgets (`lib/widgets/`)
- **link_card.dart** - Displays individual links with actions
- **link_form.dart** - Form for adding/editing links

### Theme (`lib/theme/`)
- **app_theme.dart** - Centralized styling and colors

## Key Features

✅ **Offline-First** - All data stored locally
✅ **Auto-Extraction** - Automatically fetches title, description, image
✅ **Full Search** - Search by title, tags, description
✅ **Priority Levels** - High, Medium, Low
✅ **Tags Support** - Organize with custom tags
✅ **Share Integration** - Share links with other apps
✅ **SQLite Database** - Fast local storage
✅ **Material Design UI** - Beautiful, modern interface

## Using On-device AI (Offline)
1. Download a GGUF model to your phone (example: `Qwen2.5-1.5B-Instruct-Q4_K_M.gguf`).
2. In the app, tap the sparkle icon in the top bar (**On-device AI**).
3. Tap **Model file** and select the `.gguf` file (it will be imported into app storage).
4. Tap **Test** and then enable **Auto-enrich new links**.
5. Save a new link; enrichment runs in the background and updates:
   - AI summary (`ai_summary` in SQLite)
   - tags + priority (optional, configurable in settings)

## Database Schema

```sql
CREATE TABLE saved_links (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  url TEXT UNIQUE NOT NULL,
  title TEXT NOT NULL,
  description TEXT,
  content TEXT,
  image_url TEXT,
  ai_summary TEXT,
  priority TEXT DEFAULT 'medium',
  tags TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);
```

## File Structure

```
link_keeper_android/
├── lib/                          # Flutter source code
│   ├── main.dart                # App entry point
│   ├── models/link.dart         # Link data model
│   ├── services/
│   │   ├── database_service.dart
│   │   └── scraper_service.dart
│   ├── screens/home_screen.dart
│   ├── widgets/
│   │   ├── link_card.dart
│   │   └── link_form.dart
│   └── theme/app_theme.dart
├── android/                      # Android native code
│   ├── app/
│   │   ├── build.gradle
│   │   └── src/main/
│   │       ├── AndroidManifest.xml
│   │       └── kotlin/...
│   └── gradle/
├── pubspec.yaml                  # Dependencies
├── pubspec.lock                  # Locked versions
└── README.md                     # Documentation
```

## Common Commands

```bash
# Check environment
flutter doctor

# Get dependencies
flutter pub get

# Run tests
flutter test

# Format code
dart format lib/

# Analyze code
dart analyze

# Run with verbose logging
flutter run -v

# Run on specific device
flutter run -d <device-id>

# List devices
flutter devices

# Build APK
flutter build apk --release

# Build AAB
flutter build appbundle --release

# Clean build
flutter clean && flutter pub get
```

## Customization

### Change App Name
1. Edit `android/app/build.gradle` - `applicationId`
2. Edit `android/app/src/main/AndroidManifest.xml` - `android:label`

### Change Colors
Edit `lib/theme/app_theme.dart` constants:
- `primaryColor` - Main brand color
- `secondaryColor` - Secondary accent
- `highPriority`, `mediumPriority`, `lowPriority` - Priority colors

### Add New Features
1. Create new screen in `lib/screens/`
2. Add new model in `lib/models/` if needed
3. Update database in `services/database_service.dart`
4. Add navigation in main.dart

## Debugging

```bash
# View logs in real-time
flutter logs

# Debug mode
flutter run

# Profile mode (performance testing)
flutter run --profile

# Release mode
flutter run --release

# Debug with DevTools
flutter run --devtools-server-uri=http://localhost:9100
```

## Performance Optimization

- Database queries are optimized with indexes
- Images are cached locally
- LazyLoading used for link lists
- Efficient search with SQL LIKE queries

## Testing

```bash
# Run all tests
flutter test

# Run specific test file
flutter test test/services/database_service_test.dart

# Generate coverage
flutter test --coverage
```

## Deployment

### For Google Play Store

1. **Create signed APK/AAB**
```bash
flutter build appbundle --release
```

2. **Upload to Play Store Console**
   - Create developer account
   - Create new app
   - Upload AAB file
   - Fill app details, screenshots, description
   - Submit for review

3. **Manage releases**
   - Can use internal testing track first
   - Then alpha, beta, production

### For Direct Installation (APK)

```bash
# Build APK
flutter build apk --release

# Install on device
adb install build/app/outputs/flutter-apk/app-release.apk
```

## Troubleshooting

| Issue | Solution |
|-------|----------|
| `flutter: command not found` | Add Flutter to PATH |
| `Android SDK not found` | Set `ANDROID_SDK_ROOT` environment variable |
| `Gradle build failed` | Run `flutter clean && flutter pub get` |
| `App crashes on startup` | Check `flutter logs` output |
| `Emulator won't launch` | Create new emulator via Android Studio |

## Resources

- [Flutter Documentation](https://flutter.dev/docs)
- [Dart Documentation](https://dart.dev/guides)
- [Android Documentation](https://developer.android.com)
- [SQLite Documentation](https://sqlite.org/docs.html)

---

Happy coding! 🚀
