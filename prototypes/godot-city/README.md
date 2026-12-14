# Last Parcel · Godot city prototype

Open `project.godot` in Godot 4.5.1 or run `godot --path prototypes/godot-city` from the repository root. The prototype uses the Compatibility renderer and has no add-on or asset download requirements.

## Play

1. Tap map markers or order cards in delivery order. Tap a selected card again to remove it. Each card shows the deadline before selection and the estimated arrival and payout after selection.
2. Press **Xuất phát** to watch the van deliver the orders and return to the depot. **Đến kết quả** skips the animation.
3. Spend 20 coins to open the commercial district and 50 for the industrial district. Each purchase connects a new road grid by a bridge and adds two addresses. Deliver to Tiệm Bánh before Nhà Hồng to fund the first expansion in one trip.

The districts unlock in two trips so the demo can be evaluated quickly. Buildings, storefronts, streets, trees and the van use original geometry generated in Godot. This prototype runs in its own session and omits the campaign, saving, ads and purchases.

## Checks and web export

From this directory, run:

```sh
godot --headless --path . --script res://tests/delivery_test.gd
```

To export for a browser, install the matching Godot export templates and run:

```sh
godot --headless --path . --editor --import
mkdir -p /tmp/last-parcel-web
godot --headless --path . --export-release Web /tmp/last-parcel-web/index.html
python3 -m http.server 3000 --directory /tmp/last-parcel-web
```
