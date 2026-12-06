# Install the ReoChi Android preview

1. Open the ReoChi GitHub repository and select **Releases**.
2. Download the APK attached to the latest M4.11 preview release.
3. Open the APK on your Android device.
4. When Android asks, allow the browser or file manager to install unknown apps. Return to the APK installer after granting permission.
5. Review the Android install prompt and finish installation.

## Before installing

- This is a sideload preview APK, not a Google Play production build.
- The package ID is currently `com.example.cart_buddy` and the APK is debug-signed. A future production release needs a stable branded package ID and a managed release-signing key.
- Do not uninstall an existing installation just to install an update. Uninstalling can delete locally stored app data.
- ReoChi data remains on the device unless you export or share it. Full backups and trip exports are not encrypted; keep them private.

## Build it yourself

See the root README for Flutter requirements and build commands.

## First installation and updates

A first installation starts with an empty shopping trip and the six default categories.
No sample grocery items are preloaded.

For an existing installation, install the APK over the current app.
Do not uninstall to update. M4.11 preserves existing trip records.