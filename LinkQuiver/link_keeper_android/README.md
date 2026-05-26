# Link Keeper Android App

A beautiful, offline-first Flutter app to save and manage your valuable links from LinkedIn, articles, and more.

## Features

✨ **Core Features:**
- 📌 **Save Links** - Paste any URL and automatically extract metadata
- 🏷️ **Priority Levels** - Organize links by High, Medium, or Low
- 🔖 **Tags** - Add custom tags for better categorization
- 🔍 **Search** - Find links by title, tags, or description
- 📱 **Fully Offline** - All links stored locally with offline support
- 👁️ **View Content** - Read saved page content
- 📤 **Share** - Share links with other apps
- 💾 **Local SQLite Database** - Fast, persistent storage
- 🎨 **Beautiful UI** - Modern Material Design interface

## Requirements

Before you can build and run this Flutter app, make sure you have:

- **Flutter SDK** (3.0.0 or later)
  - Download from [flutter.dev](https://flutter.dev/docs/get-started/install)
  
- **Android SDK** (API level 21 or later)
  - Minimum SDK: 21 (Android 5.0)
  - Target SDK: 34 (Android 14)
  
- **Kotlin** (1.7.20 or later)
  - Usually installed with Android Studio

- **Android Studio** or another IDE with Flutter plugin

## Installation & Setup

### 1. Install Flutter
```bash
# Download and install Flutter SDK
# Then add Flutter to your PATH
export PATH="$PATH:~/flutter/bin"

# Verify installation
flutter doctor
```

### 2. Set Up Android Development
```bash
# Install Android SDK and tools
flutter doctor --android-licenses

# Accept all licenses
# (Press 'y' for each prompt)
```

### 3. Clone/Navigate to Project
```bash
cd link_keeper_android
```

### 4. Get Dependencies
```bash
flutter pub get
```

### 5. Create Emulator (Optional)
```bash
# List available emulators
flutter emulators

# Create a new emulator
flutter emulators create --name pixel_5
```

### 6. Run the App

**On Emulator:**
```bash
flutter run
```

**On Physical Device:**
```bash
# Connect device via USB with USB debugging enabled
flutter run
```

**Build Release APK:**
```bash
flutter build apk --release
# APK location: build/app/outputs/flutter-apk/app-release.apk
```

**Build App Bundle (for Play Store):**
```bash
flutter build appbundle
# AAB location: build/app/outputs/bundle/release/app-release.aab
```

## Project Structure

```
lib/
├── main.dart                    # App entry point
├── models/
│   └── link.dart               # SavedLink model
├── services/
│   ├── database_service.dart   # SQLite database operations
│   └── scraper_service.dart    # Web scraping & metadata extraction
├── screens/
│   └── home_screen.dart        # Main screens (Home & Add Link)
├── widgets/
│   ├── link_card.dart          # Link display card
│   └── link_form.dart          # Link form widget
└── theme/
    └── app_theme.dart          # App styling & colors

android/
├── app/
│   ├── build.gradle
│   └── src/main/
│       ├── AndroidManifest.xml
│       └── kotlin/...           # Android native code
└── gradle/                       # Gradle build files

pubspec.yaml                     # Flutter dependencies
```

## Key Dependencies

- **sqflite** - SQLite database
- **http** - HTTP requests for link fetching
- **html** - Web scraping and parsing
- **provider** - State management
- **url_launcher** - Open URLs
- **share_plus** - Share links with other apps
- **cached_network_image** - Image caching

## Usage

### Adding a Link

1. **Tap the "+" button** to open the Add Link screen
2. **Paste a URL** in the URL field
3. **Tap the info icon** to automatically extract metadata:
   - Title
   - Description
   - Image thumbnail
4. **Customize if needed:**
   - Edit title
   - Set priority level
   - Add tags
5. **Tap "Save Link"**

### Managing Links

- **Search** - Use the search bar to find links by title or tags
- **Filter** - Tap priority chips to filter by High/Medium/Low
- **View** - Tap "View" to read the full saved content
- **Share** - Tap "Share" to send link to other apps
- **Visit** - Tap "Visit" to open in browser
- **Delete** - Tap the trash icon to remove a link

### Statistics

The top bar shows real-time statistics:
- Total number of saved links
- Count by priority level (High, Medium, Low)

## Building for Production

### 1. Configure App Signing
```bash
# Generate keystore
keytool -genkey -v -keystore ~/key.jks -keyalg RSA -keysize 2048 -validity 10000 -alias key
```

### 2. Create Signing Config
Create `android/key.properties`:
```properties
storePassword=YOUR_STORE_PASSWORD
keyPassword=YOUR_KEY_PASSWORD
keyAlias=key
storeFile=/path/to/key.jks
```

### 3. Build Release APK
```bash
flutter build apk --release
```

### 4. Upload to Play Store
- Create developer account at [play.google.com](https://play.google.com/console)
- Follow the submission guidelines
- Upload the signed AAB file

## Troubleshooting

### Flutter not found
```bash
# Add Flutter to PATH
export PATH="$PATH:$(pwd)/flutter/bin"
```

### Android SDK not found
```bash
# Set Android SDK path
export ANDROID_SDK_ROOT=~/Library/Android/sdk
export PATH=$PATH:$ANDROID_SDK_ROOT/platform-tools
```

### Dependencies not installing
```bash
# Clean and reinstall
flutter clean
flutter pub get
```

### App crashes on launch
```bash
# Check logs
flutter logs

# Rebuild
flutter clean
flutter pub get
flutter run
```

### Emulator won't start
```bash
# List devices
flutter devices

# Create new device
flutter emulators create --name pixel_5
flutter emulators launch pixel_5
```

## Performance Tips

1. **Lazy Loading** - Links are loaded on demand
2. **Image Caching** - Network images are cached locally
3. **Database Indexing** - URLs and timestamps are indexed
4. **Efficient Search** - Uses SQL LIKE for fast searching

## Privacy

- ✅ **100% Offline** - No data sent to servers
- ✅ **Local Storage** - All links stored on device
- ✅ **No Tracking** - No analytics or tracking
- ✅ **No Ads** - Completely ad-free

## File Storage

Links are stored in a SQLite database at:
- **Android**: `/data/data/com.example.link_keeper/databases/link_keeper.db`
- Access via: `adb pull /data/data/com.example.link_keeper/databases/link_keeper.db`

## Backup & Export

To backup your links:
```bash
# Pull database from device
adb pull /data/data/com.example.link_keeper/databases/link_keeper.db ./link_keeper_backup.db
```

To restore:
```bash
# Push database back to device
adb push ./link_keeper_backup.db /data/data/com.example.link_keeper/databases/link_keeper.db
```

## Future Enhancements

- 🔄 Cloud sync (optional)
- 📧 Email digests
- 🎨 Custom themes
- 🌍 Multi-language support
- 📊 Advanced analytics
- 🏷️ Nested tags/collections
- 🔗 Link relationships/mind mapping

## License

MIT License - Feel free to use and modify for personal or commercial use.

## Support

For issues or feature requests:
1. Check the troubleshooting section above
2. Review Flutter documentation: [flutter.dev](https://flutter.dev)
3. Check Android documentation: [developer.android.com](https://developer.android.com)

---

**Happy link collecting!** 🔗✨
