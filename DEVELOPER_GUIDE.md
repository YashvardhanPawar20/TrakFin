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
cd backend
source venv/bin/activate
uvicorn main:app --host 0.0.0.0 --port 8000 --reload

# Terminal 2: Start Flutter App (Simulator)
cd voice_expense_app
flutter run -d "iPhone 16 Pro"
```

---

## 🖥️ Backend Server

### Start Backend
```bash
cd backend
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

### First-Time Setup
```bash
cd backend
python3 -m venv venv && source venv/bin/activate
pip install -r requirements-dev.txt
cp .env.example .env    # then fill in MongoDB and Gemini
```
Save the Firebase service account key as `backend/firebase_key.json`. Never commit it or `.env`.

### Test Voice API Endpoint
Every route except `/health` needs a signed-in user's Firebase ID token.
```bash
curl -X POST "http://127.0.0.1:8000/capture/voice" \
  -H "Authorization: Bearer $ID_TOKEN" \
  -F "client_id=$(uuidgen)" \
  -F "created_at=$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
  -F "file=@test_audio.m4a"
```
Sending the same `client_id` again returns the first result and does not add a second entry.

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
cd voice_expense_app
flutter run -d "iPhone 16 Pro"
```

**API URL for Simulator:** `http://127.0.0.1:8000`

---

## 📲 Physical Device

### Android Phone over USB
1. On the phone, open Settings > About phone > Software information and tap "Build number" 7 times.
2. In Developer options, turn on "USB debugging", connect the cable and allow this computer.
3. Let the phone reach the backend on your computer, then run the app:
```bash
adb reverse tcp:8000 tcp:8000
cd voice_expense_app
flutter run
```

### iPhone or Wi-Fi
Pass the backend address when building. There is no code to edit.
```bash
flutter run --dart-define=API_URL=http://YOUR_MAC_IP:8000
```
Find the address with `ipconfig getifaddr en0`. Android release builds only accept `https://` addresses.

### List Connected Devices
```bash
flutter devices
```

### Run App on Physical Device
```bash
cd voice_expense_app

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

### Automated Tests
```bash
cd backend && python -m pytest -q
cd voice_expense_app && flutter test
```
Save a picture of every screen, light and dark:
```bash
mkdir -p /tmp/shots && SHOTS=/tmp/shots flutter test test/screens_test.dart
```

### Test Voice Recording
1. Open app → Tap mic button
2. Speak: "Coffee at Starbucks, 250 rupees"
3. Check console for AI processing logs
4. Verify expense appears in list

### Test Offline Mode
1. Enable airplane mode on device
2. Record an expense
3. Check it shows "Waiting" and a sync card on Home
4. Disable airplane mode
5. Watch auto-sync happen

### Test Notifications
1. Go to Home → settings icon → Notifications
2. Turn on Reminders
3. Tap "Send a test notification"
4. Check notification center

### Test Widget
1. Long press the home screen, open widgets and add TrakFin. On Android there are two: "Today" (4x1, today's total and a mic) and "Mic" (1x1)
2. Tap the widget's mic. The recorder opens, whether or not the app was running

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
4. Entry shows in **green** with a **+**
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
| Physical Device | `--dart-define=API_URL=...` |

### Firebase
Config files: `ios/Runner/GoogleService-Info.plist` and `android/app/google-services.json`

Google sign-in on Android also needs the SHA-1 of the signing key registered in the Firebase project.
Print it with `cd android && ./gradlew signingReport`, add it in Project settings, then download
`google-services.json` again.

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
2. On an Android phone over USB, run `adb reverse tcp:8000 tcp:8000` again after reconnecting
3. Over Wi-Fi, check `API_URL` and that both devices share a network

### Widget Shows Blank
1. Check App Group IDs match in both entitlements files
2. Remove and re-add widget on home screen
3. Rebuild with `flutter clean && flutter run`

### Notifications Not Working
1. Check permissions in Settings
2. Ensure `notificationsEnabled` is true in preferences
3. Use "Send a test notification"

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

*Last Updated: December 26, 2026*
