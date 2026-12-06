# ReoChi

**ReoChi** is an offline-first shopping list and budget tracker for Android. It is designed to keep everyday shopping data on the device, with no account or cloud service required.

> **Release status:** M4.11 public preview, version `0.1.1+2`. The Android APK is suitable for sideload testing, not a Google Play production release. Read [Known limitations](#known-limitations) before installing.

## What it does

- Organizes shopping trips, items, categories, quantities, and prices.
- Starts new trips with an empty list; the six default categories remain available.
- Supports individual and bulk item selection and confirmed deletion in Shopping List and Cart.
- Tracks shopping totals and budget-related information locally.
- Scans printed price text using the device camera and on-device text recognition, with manual entry as a fallback.
- Keeps price observations so previously seen prices can be reviewed.
- Exports and imports individual trips using the `.cartbuddy.json` format.
- Creates, lists, restores, shares, and deletes full app backups using `.cartbuddy-backup.json` files.
- Works offline; there is no sign-in or account setup.

## Download the Android preview

Open the repository's **Releases** page and download the APK attached to the latest `reochi-m4.11-preview-2026-12-06` release.

1. Download the APK to your Android device.
2. Open the downloaded APK. Android may ask you to allow your browser or file manager to install unknown apps.
3. Allow that permission for the app you used to open the APK, then return to the installer.
4. Review the install prompt and install ReoChi.

The app's Android application ID is currently `com.example.cart_buddy`. This is an early public preview identity and may change only through a separately planned migration. Do not uninstall an existing ReoChi/Cart Buddy installation just to update it; uninstalling can remove its locally stored data.

## Build from source

### Requirements

- Flutter SDK (the M4.10 release was built with Flutter 3.50.2 stable and Dart 3.14.2).
- Android SDK and Android build tools.
- A supported Java Development Kit for the installed Android Gradle Plugin.

### Commands

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

The generated APK is written to `build/app/outputs/flutter-apk/app-release.apk`.

## Data and privacy

ReoChi is designed for local, offline use. Shopping records and app settings are stored in the app's local database. The scanner uses on-device text recognition; this project does not require a ReoChi account, backend, or cloud OCR service.

**Backups and exports are ordinary files, not encrypted vaults.** Anyone who can access a shared or copied backup may be able to read the data inside it. Store backup files somewhere private and share them only with people you trust. Make a backup before uninstalling the app or changing devices.

- `.cartbuddy.json` is the individual-trip interchange format.
- `.cartbuddy-backup.json` is the full-app backup format.

## Known limitations

- **Preview signing:** The current Android release APK is signed with the development/debug signing configuration. It is a sideload preview, not a production signing setup. Future updates will need a deliberately managed release key and a stable application ID to provide reliable upgrades for everyone.
- **Application ID:** The current ID is `com.example.cart_buddy`, not a final branded reverse-domain ID.
- **iOS:** An iOS project scaffold exists in the source tree, but iOS builds, camera setup, and device behavior have not been verified for this public preview. Android is the supported and tested target for this release.
- **Device coverage:** M4.10 was tested on a physical Android 14 device. Other Android versions and manufacturers may behave differently.
- **No cloud sync:** Data stays local unless you explicitly export or share a file. There is no automatic sync between devices.

## Testing

The M4.11 closeout completed **168 passing automated tests**. The release was also smoke-tested on a physical Android 14 device. This is not a claim of testing on every Android device or OS version.

## Contributing

Bug reports and focused pull requests are welcome. Please do not include personal shopping data, exported backups, credentials, or private device information in issues or pull requests. See [SECURITY.md](SECURITY.md) for security-reporting guidance.

## License

ReoChi is distributed under the MIT License. See [LICENSE](LICENSE). Third-party packages and assets may have their own license terms; those terms continue to apply.
