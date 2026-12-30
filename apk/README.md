# apk/

Contains the verified Android release APK: **`KeyKeeper.apk`**.

## Install on Your Android Phone

### Option A — Direct Install (No Cable/ADB Needed)
1. Copy `KeyKeeper.apk` to your Android phone (via USB file transfer, Bluetooth, Nearby Share/Quick Share, or local file transfer).
2. Open your phone's **Files** app and tap **`KeyKeeper.apk`**.
3. If prompted, tap **Settings** → enable **Allow from this source** for your Files app, then go back and tap **Install**.
4. Open **KeyKeeper** from your app drawer.

### Option B — Install via USB (`adb`)
1. On your phone: **Settings → About phone → tap Build number 7 times** to enable Developer Options.
2. Open **Settings → Developer options → enable USB debugging**.
3. Connect the phone via USB and accept the **Allow USB debugging** prompt on your phone.
4. Run:

```powershell
adb install -r KeyKeeper.apk
```

## Rebuild Command

```powershell
cd ..\Source-Code
flutter build apk --release
Copy-Item build\app\outputs\flutter-apk\app-release.apk ..\apk\KeyKeeper.apk -Force
```

> Release builds currently use the Flutter debug signing config (`signingConfigs.getByName("debug")`). Configure a production keystore before publishing to a store.
