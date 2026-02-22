# TrakFin Developer Guide

> Complete end-to-end guide for running, testing, and debugging the TrakFin voice expense tracking app.

---

## 📁 Project Structure

```
TrakFin/
├── backend/                 # Python FastAPI backend
│   ├── main.py             # Main API server
│   ├── venv/               # Python virtual environment
│   └── requirements.txt    # Python dependencies
│
├── voice_expense_app/       # Flutter mobile app
│   ├── lib/                # Dart source code
│   ├── ios/                # iOS native code
│   ├── android/            # Android native code
│   └── pubspec.yaml        # Flutter dependencies
```

---

## 🚀 Quick Start Commands

### Start Everything
```bash
# Terminal 1: Start Backend
cd /Users/yash/Documents/Projects/TrakFin/backend
source venv/bin/activate
uvicorn main:app --host 0.0.0.0 --port 8000 --reload

# Terminal 2: Start Flutter App (Simulator)
cd /Users/yash/Documents/Projects/TrakFin/voice_expense_app
flutter run -d "iPhone 16 Pro"
```

---

## 🖥️ Backend Server

### Start Backend
```bash
cd /Users/yash/Documents/Projects/TrakFin/backend
source venv/bin/activate
uvicorn main:app --host 0.0.0.0 --port 8000 --reload
```

### Stop Backend
```bash
# Press Ctrl+C in the terminal running uvicorn
# Or force kill:
pkill -f "uvicorn main:app"
```

### Check if Backend is Running
```bash
curl http://127.0.0.1:8000/health
# or
lsof -i :8000
```

### Test Voice API Endpoint
```bash
curl -X POST "http://127.0.0.1:8000/capture/voice" \
  -F "file=@test_audio.m4a"
```

### View Backend Logs
The logs appear in real-time in the terminal where uvicorn is running.

---

## 📱 iOS Simulator

### List Available Simulators
```bash
xcrun simctl list devices available
```

### Boot Simulator
```bash
# Boot iPhone 16 Pro
xcrun simctl boot "iPhone 16 Pro"

# Open Simulator app
open -a Simulator
```

### Shutdown Simulator
```bash
xcrun simctl shutdown "iPhone 16 Pro"
# or shutdown all
xcrun simctl shutdown all
```

### Run App on Simulator
```bash
cd /Users/yash/Documents/Projects/TrakFin/voice_expense_app
flutter run -d "iPhone 16 Pro"
```

**API URL for Simulator:** `http://127.0.0.1:8000`

---

## 📲 Physical Device

### Prerequisites
1. iPhone connected via USB or on same WiFi network
2. Developer mode enabled on device
3. Trust the computer on iPhone

### Find Your Mac's IP Address
```bash
ipconfig getifaddr en0
# or
ifconfig | grep "inet " | grep -v 127.0.0.1
```

### Update API URL for Physical Device
Edit: `lib/services/api_service.dart`
```dart
// For physical device, use your Mac's IP:
static const String baseUrl = 'http://YOUR_MAC_IP:8000';

// For simulator:
static const String baseUrl = 'http://127.0.0.1:8000';
```

### List Connected Devices
```bash
flutter devices
```

### Run App on Physical Device
```bash
cd /Users/yash/Documents/Projects/TrakFin/voice_expense_app

# Debug mode
flutter run

# Release mode (smoother, no debug banner)
flutter run --release
```

### Install Release Build
```bash
flutter build ios --release
# Then install via Xcode or use:
flutter install
```

---

## 🔥 Hot Reload & Restart

When the app is running with `flutter run`:

| Key | Action |
|-----|--------|
| `r` | Hot reload (keeps state) |
| `R` | Hot restart (resets state) |
| `q` | Quit app |
| `d` | Detach (leave app running) |
| `h` | Show help |

---

## 🗄️ Database (Isar)

### View Database in Browser

When the app is running, look for this in the console:
```
╔══════════════════════════════════════════════════════╗
║                 ISAR CONNECT STARTED                 ║
╟──────────────────────────────────────────────────────╢
║ https://inspect.isar.dev/3.1.0+1/#/PORT/TOKEN        ║
╚══════════════════════════════════════════════════════╝
```

**Open that URL in your browser** to:
- View all stored captures/expenses
- Edit records manually
- Delete records
- See sync states

### Database Location (Simulator)
```bash
# Find simulator app data
cd ~/Library/Developer/CoreSimulator/Devices/
find . -name "default.isar" 2>/dev/null
```

### Database Location (Physical Device)
Connect via Xcode > Devices and Simulators > Download Container

### Clear Database (Fresh Start)
```bash
# Delete simulator app data
xcrun simctl uninstall booted com.example.voiceExpenseApp
# Then reinstall
flutter run
```

### Check Pending Syncs in Code
The app logs sync activity:
```
flutter: 📶 Network restored, checking for pending syncs...
flutter: 🔄 Found X captures to sync
flutter: ✅ Synced capture 123
flutter: ❌ Failed to sync capture 456: error
```

---

## 🔧 Debugging

### View All Logs
```bash
flutter run --verbose
```

### Filter Flutter Logs
```bash
flutter logs
```

### iOS Console Logs (Physical Device)
Open **Console.app** on Mac, select your device, filter by "Voice" or "TrakFin"

### Check Network Requests
Add these print statements or use Flutter DevTools:
```dart
print('📡 API Request: $url');
print('📥 API Response: $response');
```

### Flutter DevTools
When app is running, open the DevTools URL shown in console:
```
The Flutter DevTools debugger and profiler is available at:
http://127.0.0.1:PORT/devtools/...
```

Features:
- Widget Inspector
- Performance profiler
- Network requests
- Memory usage
- Logging

---

## 🧪 Testing Features

### Test Voice Recording
1. Open app → Tap mic button
2. Speak: "Coffee at Starbucks, 250 rupees"
3. Check console for AI processing logs
4. Verify expense appears in list

### Test Offline Mode
1. Enable airplane mode on device
2. Record an expense
3. Check it saves with "pending sync" status
4. Disable airplane mode
5. Watch auto-sync happen

### Test Notifications
1. Go to hamburger menu → Notifications
2. Enable notifications
3. Tap "Test Push Notification"
4. Check notification center

### Test Widget (iOS)
1. Add TrakFin widget to home screen
2. Long press home screen → + button → Search "TrakFin"
3. Tap widget mic to launch app

### Reset Onboarding (Test Fresh Install)
Add temporarily to `main.dart` in `main()`:
```dart
await PreferencesService().init();
await PreferencesService().setOnboardingComplete(false);
await PreferencesService().setWelcomeTutorialShown(false);
```

### Test Income Transactions
The app now supports **income (inward transactions)** in addition to expenses:

**Voice Examples for Income:**
- "Got 500 from Rahul in cash"
- "Received salary 50000 in HDFC"
- "Rahul gave his share 800 for yesterday's dinner"
- "Got refund of 200 from Amazon"

**What Happens:**
1. AI detects income keywords ("received", "got", "salary", "refund", etc.)
2. Transaction is saved as `TransactionType.income`
3. Balance is **added** to the payment source (not deducted)
4. Card shows in **green** with **+** prefix and **down arrow** icon
5. Shows "from X" if payer is detected

**Income Keywords Detected:**
- received, got, got paid
- salary, payment from
- refund, cashback
- contribution, share from
- credited, incoming


---

## 📦 Build Commands

### iOS
```bash
# Debug build
flutter build ios --debug

# Release build
flutter build ios --release

# Open in Xcode
open ios/Runner.xcworkspace
```

### Android
```bash
# APK
flutter build apk --release

# App Bundle (for Play Store)
flutter build appbundle --release
```

### Clean Build
```bash
flutter clean
flutter pub get
cd ios && pod install && cd ..
flutter run
```

---

## 🔑 Environment Configuration

### API Endpoints

| Environment | URL |
|-------------|-----|
| Simulator | `http://127.0.0.1:8000` |
| Physical Device | `http://<MAC_IP>:8000` |
| Production | `https://api.trakfin.com` |

### Firebase
Config file: `ios/Runner/GoogleService-Info.plist`

### App Group (Widget)
ID: `group.com.trakfin.app`

---

## 🐛 Common Issues

### "No supported devices found"
```bash
# Open Simulator manually
open -a Simulator
# Then run flutter
flutter run
```

### "Instance has already been opened" (Isar)
```bash
# Hot restart instead of hot reload
# Press 'R' (capital R)
```

### Backend Connection Failed
1. Check backend is running: `lsof -i :8000`
2. Check correct IP in `api_service.dart`
3. Ensure devices on same network

### Widget Shows Blank
1. Check App Group IDs match in both entitlements files
2. Remove and re-add widget on home screen
3. Rebuild with `flutter clean && flutter run`

### Notifications Not Working
1. Check permissions in Settings
2. Ensure `notificationsEnabled` is true in preferences
3. Test with "Test Push Notification" button

---

## 📊 Useful Queries

### Check SharedPreferences
```dart
// Add this temporarily to see all stored prefs
final prefs = await SharedPreferences.getInstance();
print(prefs.getKeys());
for (var key in prefs.getKeys()) {
  print('$key: ${prefs.get(key)}');
}
```

### Check All Captures in Database
```dart
final captures = await IsarService().getAllCaptures();
for (var c in captures) {
  print('${c.id}: ${c.rawText} - ${c.amount} - ${c.syncState}');
}
```

---

## 📞 Quick Reference

| Task | Command |
|------|---------|
| Start backend | `cd backend && source venv/bin/activate && uvicorn main:app --host 0.0.0.0 --port 8000 --reload` |
| Stop backend | `pkill -f uvicorn` |
| Start simulator | `open -a Simulator` |
| Run on simulator | `flutter run -d "iPhone 16 Pro"` |
| Run on device | `flutter run` |
| Hot reload | Press `r` |
| Hot restart | Press `R` |
| View database | Open Isar Inspector URL from console |
| Clean rebuild | `flutter clean && flutter pub get && flutter run` |
| Check devices | `flutter devices` |
| Get Mac IP | `ipconfig getifaddr en0` |

---

*Last Updated: January 29, 2025*
