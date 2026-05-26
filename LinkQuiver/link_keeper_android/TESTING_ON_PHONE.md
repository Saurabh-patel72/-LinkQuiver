# Testing Link Keeper Android App on Your Phone

## Step-by-Step Guide

### 1. Enable Developer Mode on Your Android Phone

**For Android 5.0 - Android 10:**
1. Go to **Settings** → **About Phone**
2. Scroll down and tap **Build Number** 7 times rapidly
3. You'll see a message: "You are now a developer"
4. Go back to **Settings** → **System** (or **Developer Options** if visible)
5. Find and tap **Developer Options**

**For Android 11+:**
1. Go to **Settings** → **About Phone**
2. Tap **Build Number** 7 times rapidly
3. Go to **Settings** → **System** → **Developer Options**

### 2. Enable USB Debugging

1. In **Developer Options**, scroll down to find **USB Debugging**
2. Toggle it **ON**
3. A popup will ask for permission - tap **OK**

### 3. Install USB Drivers (Windows only)

**macOS/Linux:** Skip this step - drivers are built-in

**Windows:**
- Install Android SDK Platform Tools with USB drivers
- Or install drivers from your phone manufacturer

### 4. Connect Phone to Computer

1. Use a **USB data cable** (not just charging)
2. Connect phone to your computer
3. On your phone, you may see a prompt asking to allow USB debugging
   - Tap **Allow** or **OK**

### 5. Verify Connection

Open terminal and run:
```bash
adb devices
```

**Expected output:**
```
List of attached devices
XXXXXXXX          device
```

If you see `unauthorized`, tap **Allow** on your phone again.

---

## Build and Install App

### Option A: Run Directly (Easiest)

```bash
cd /Users/osho/automate/link_keeper_android

flutter run
```

This will:
- Build the app
- Install it on your connected phone
- Launch it automatically
- Show live logs

### Option B: Build APK and Install

```bash
cd /Users/osho/automate/link_keeper_android

# Build debug APK
flutter build apk

# Install on phone
adb install build/app/outputs/flutter-apk/app-debug.apk

# Or with single command:
flutter install
```

### Option C: Build APK and Transfer Manually

```bash
cd /Users/osho/automate/link_keeper_android

# Build APK
flutter build apk

# APK location:
# build/app/outputs/flutter-apk/app-debug.apk

# Copy to phone via USB file transfer, then:
# 1. Open file manager on phone
# 2. Navigate to the APK
# 3. Tap to install
# 4. Grant permissions
```

---

## Troubleshooting

### "No devices found"

**Solution 1: Reconnect USB**
```bash
# Disconnect phone and USB cable
# Wait 5 seconds
# Reconnect with a different USB port if possible
adb devices
```

**Solution 2: Restart adb**
```bash
adb kill-server
adb start-server
adb devices
```

**Solution 3: Check permissions (Linux/macOS)**
```bash
# On Mac
killall -9 usbmuxd

# On Linux (may need sudo)
adb kill-server
sudo adb start-server
adb devices
```

### "Unauthorized" device

1. Unplug the phone
2. Go to **Settings** → **Developer Options** → **USB Debugging**
3. Toggle OFF then ON
4. Reconnect phone
5. Tap **Allow** on the popup that appears

### "Device offline"

```bash
adb kill-server
adb start-server
adb devices
flutter run
```

### App crashes on startup

```bash
# View detailed logs
flutter logs

# Or via adb
adb logcat | grep -i flutter
```

### "ANDROID_SDK_ROOT not found"

```bash
# Set Android SDK path
export ANDROID_SDK_ROOT=~/Library/Android/sdk
export PATH=$PATH:$ANDROID_SDK_ROOT/platform-tools

flutter run
```

### Storage/Permission errors

```bash
# Clear app data and reinstall
adb uninstall com.example.link_keeper
flutter run
```

---

## Step-by-Step Terminal Commands

**Complete workflow:**

```bash
# 1. Navigate to project
cd /Users/osho/automate/link_keeper_android

# 2. Check if phone is connected
adb devices

# 3. Get latest dependencies
flutter pub get

# 4. Run on phone
flutter run

# 5. View logs (optional, in another terminal)
flutter logs
```

---

## Testing the App on Phone

Once the app is running:

### Test Basic Features
1. **Tap the + button** to add a link
2. **Enter a URL** (e.g., `https://www.wikipedia.org`)
3. **Tap the info icon** (ⓘ) to extract metadata
4. **Wait for extraction** - should show title, description
5. **Set priority** - select High/Medium/Low
6. **Add tags** (optional) - e.g., "test, wikipedia"
7. **Tap "Save Link"**

### Verify Database Storage
1. New link should appear in the list
2. Statistics at top should update
3. Link should persist after closing app

### Test Search & Filter
1. **Search box** - type "test" to find your link
2. **Filter chips** - tap "High" to filter by priority
3. **All chip** - reset filters

### Test Link Actions
1. **Visit button** - should open URL in browser
2. **Share button** - should open share menu
3. **View button** - should show saved content
4. **Delete button** - should remove link

---

## Advanced Testing

### View Database on Phone

```bash
# Pull database from phone
adb pull /data/data/com.example.link_keeper/databases/link_keeper.db ./link_keeper.db

# Inspect with SQLite
sqlite3 link_keeper.db
sqlite> SELECT * FROM saved_links;
sqlite> .quit
```

### Clear All Data and Restart

```bash
# Uninstall app
adb uninstall com.example.link_keeper

# Reinstall and run
flutter run
```

### Test with Multiple Links

Try adding links from different sources:
- LinkedIn articles
- Wikipedia pages
- News articles
- Blog posts
- GitHub repositories

Each should extract different metadata patterns.

### Performance Testing

```bash
# Run in profile mode (shows performance info)
flutter run --profile

# Or release mode for production performance
flutter run --release
```

---

## Common Test Scenarios

### Test 1: Add Multiple Links
```
1. Add Wikipedia link
2. Add GitHub link
3. Add LinkedIn article (if you have one)
4. Verify all appear in list
5. Check statistics updated
```

### Test 2: Search and Filter
```
1. Add 3 links with different priorities
2. Search for partial title
3. Filter by "High" priority
4. Reset filters with "All" chip
5. Verify search works correctly
```

### Test 3: Offline Functionality
```
1. Add a link (phone connected to WiFi/mobile)
2. Turn off WiFi and mobile data
3. Open app - should still show links
4. Try adding new link - should fail with error
5. Reconnect internet and try again
```

### Test 4: Data Persistence
```
1. Add a link
2. Close app completely (swipe from recents)
3. Reopen app
4. Link should still be there
5. Repeat with multiple links
```

---

## Build Release APK for Distribution

Once you're satisfied with testing:

```bash
cd /Users/osho/automate/link_keeper_android

# Build release APK
flutter build apk --release

# APK location:
# build/app/outputs/flutter-apk/app-release.apk

# Or build App Bundle for Play Store
flutter build appbundle --release

# AAB location:
# build/app/outputs/bundle/release/app-release.aab
```

---

## Share APK with Others

```bash
# After building release APK
# Location: build/app/outputs/flutter-apk/app-release.apk

# Share methods:
# 1. Email
# 2. Google Drive
# 3. Telegram
# 4. WhatsApp
# 5. Upload to website

# Recipients can install by:
# 1. Downloading APK
# 2. Opening file manager
# 3. Tapping the APK
# 4. Granting permissions
# 5. Tapping "Install"
```

---

## Quick Reference

| Task | Command |
|------|---------|
| Check connected devices | `adb devices` |
| Run app on phone | `flutter run` |
| View logs | `flutter logs` |
| Build APK | `flutter build apk --release` |
| Install APK | `adb install build/app/outputs/flutter-apk/app-debug.apk` |
| Uninstall app | `adb uninstall com.example.link_keeper` |
| Clear app data | `adb shell pm clear com.example.link_keeper` |
| Pull database | `adb pull /data/data/com.example.link_keeper/databases/link_keeper.db .` |
| View database | `sqlite3 link_keeper.db` |
| Kill adb server | `adb kill-server` |
| Restart adb | `adb start-server` |

---

## Still Having Issues?

### Check Your Setup
```bash
flutter doctor
```

This will show:
- ✅ Flutter SDK
- ✅ Android toolchain
- ✅ Connected devices
- ❌ Any missing dependencies

### Get Help
```bash
# Verbose output for debugging
flutter run -v

# This will show exactly what's happening
```

---

## Next Steps

1. **Connect your phone** with USB
2. **Run `flutter run`** from the project directory
3. **Test the app** thoroughly
4. **Gather feedback** from others
5. **Build release APK** when ready
6. **Share or submit to Play Store**

---

**You're all set!** Connect your phone and start testing! 🚀
