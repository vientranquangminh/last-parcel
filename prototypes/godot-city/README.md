# Last Parcel · Godot city prototype

Import `project.godot` in Godot 4.5.1 and run the project. The prototype uses the Compatibility renderer. English is the default, and the EN and VI buttons switch languages and save the selection on the current device.

## Play

1. Tap map markers or order cards in delivery order. Tap a selected card again to remove it. Each card shows the deadline before selection and the estimated arrival and payout after selection.
2. Press **Dispatch** to watch the van deliver the orders and return to the depot. **See results** skips the animation.
3. Spend 20 coins to open the commercial district and 50 for the industrial district. Each purchase connects a new road grid by a bridge and adds two addresses. Deliver to Bakery before Pink House to fund the first expansion in one trip.

The districts unlock in two trips so the demo can be evaluated quickly. Buildings, storefronts, streets, trees and the van use original geometry generated in Godot. This prototype runs in its own session and omits the campaign, saving, ads and purchases.

## Checks and web export

From this directory, import the bundled fonts and run the checks.

```sh
godot --headless --path . --editor --import
godot --headless --path . --script res://tests/delivery_test.gd
```

To export for a browser, install the matching Godot export templates and run:

```sh
godot --headless --path . --editor --import
mkdir -p /tmp/last-parcel-web
godot --headless --path . --export-release Web /tmp/last-parcel-web/index.html
python3 -m http.server 3000 --directory /tmp/last-parcel-web
```

The HUD uses Nunito SemiBold and ExtraBold, static weights generated from the Nunito variable font. The SIL Open Font License is in `fonts/OFL.txt`.

## Android preview

Install the matching Godot export templates and point the editor at your Android SDK and JDK. From this directory, export the debug APK.

```sh
godot --headless --path . --editor --import
godot --headless --path . --export-debug "Android Preview" /tmp/last-parcel-3d.apk
```

On an ARM64 phone the APK installs as **Last Parcel 3D** (`com.lastparcel.godotpreview`) alongside the Flutter staging app. Play sessions and the language preference are stored separately.

## Map bundled with Last Parcel on Android

The Flutter Android app loads the Campaign Map scene from the APK using the Godot 4.5.1 single-threaded web runtime. Flutter sends the day, roads, route, vehicle, owned cosmetics, and delivery offers to the scene. The scene sends order taps back to the Flutter planner.

After editing the campaign scene or its shared art and fonts, regenerate the map pack from this directory.

```sh
godot --headless --path . --editor --import
godot --headless --path . --script res://tests/campaign_map_test.gd
godot --headless --path . --export-pack "Campaign Map" ../../android/app/src/main/assets/godot-map/map.pck
```

The Android build unpacks the matching prebuilt Godot runtime from `android/app/godot-runtime/godot-4.5.1-web.zip`. No separate Godot installation is required to play on Android.
