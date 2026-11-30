# Farmly

Fly a farm drone from your phone: pick a drone, run the pre-flight check, take off, and let the auto-pilot explore the farm, scan the crops, treat pest hotspots and land. A report at the end lists what it found.

> This folder used to hold the M-PESA "My Finance" app. A full copy of it is in `..\mmoney_mpesa_backup_2026-11-29`.

## Kenyan farms

Pick a county on the home screen. Each farm has its own crops, trees, homestead, scenery and the problems the drone finds:

| County | Farm | Crops | Look and feel |
|---|---|---|---|
| Kiambu | Githunguri Farm | Tea, coffee, Napier grass, Hass avocado | Green ridges, red murram, bananas and eucalyptus, zero-grazing cow shed |
| Uasin Gishu | Moiben Farm | Wheat, maize, barley | Flat Eldoret plateau, cypress and eucalyptus windbreaks, grain silos |
| Nakuru | Njoro Farm | Wheat, potatoes, pyrethrum, rose greenhouses | Acacia trees, Mau escarpment, a lake shore with flamingos |
| Trans Nzoia | Kitale Farm | Maize, beans, sunflower | Mt Elgon on the horizon, maize crib |

The findings are local: fall armyworm, maize lethal necrosis, stalk borer, wheat stem and yellow rust, Russian wheat aphid, red spider mite, avocado thrips, Napier stunt and more. Sizes are shown in acres.

## Flow

1. **Splash → Home.** Farm overview map, conditions and field health. The theme toggle (top right) switches light and dark.
2. **Choose your drone.** Sparrow S4, Kestrel H6 or Condor X8, shown in 3D on a turntable.
3. **Pre-flight check.** Battery, propellers (rotor by rotor, then all together) and GPS lock. *Charge to 100%* tops the battery up.
4. **Flight.** Seven mission phases: Takeoff, Farm exploration, Crop scanning, Spot spraying, Water check, Returning home, Landing.
   - **Follow / Camera / Map / Spray** views. Drag to orbit, pinch or use +/- to zoom.
   - **Spray** shows a side-on view of the mist and a spray panel: tank, flow, swath, area sprayed, a *Pests / Fungi* mix switch and *Start / Stop spraying*. Nozzles only run below 12 m. Passing over a matching hotspot treats it.
   - **⚡ 1x** speeds the simulation up to 2x or 4x.
   - **Fly myself** pauses the auto-pilot and shows two sticks (left: climb and turn, right: move). **Auto-pilot** hands control back.
   - **Land now** flies back to the helipad, lines up over the H and descends slowly (about 1.3 m/s, then a gentle flare under 2 m). A landing camera, a pulsing target ring, pad lights and a guide card (altitude, sink rate, distance from the H) follow it down. **X** asks before ending the flight the same way.
5. **Flight report.** Trail map, stats and every finding (pests, unhealthy crops, dry patches).

## How it's built

- **3D without a game engine.** `lib/core/render3d/` is a small software renderer. It transforms meshes, applies lighting and fog, clips, sorts back to front and draws everything with one `Canvas.drawVertices` call, so it runs on Android, iOS and web with no assets.
- `lib/features/flight/flight_sim.dart` holds the mission, autopilot paths, telemetry, findings and manual control. `farm_world.dart` and `farm_map.dart` draw the same farm (from `farm_layout.dart`) in 3D and 2D.
- Layout is designed at 390×844 and scaled with `flutter_screenutil`. Text uses Plus Jakarta Sans through `google_fonts`, which fetches the font at runtime.

## Run

```powershell
flutter pub get
flutter run
```

Tests cover the mission timeline, autopilot, manual flight, landing, the renderer and the main navigation:

```powershell
flutter test
```

### QA screenshots (web only)

Build with the demo hook to open any screen at a given moment:

```powershell
flutter build web --release --dart-define=FARMLY_DEMO=true
```

Then open, for example, `/?screen=flight&t=17.6&insets=1&view=follow`. Parameters: `screen` = `home`, `select`, `preflight`, `flight` or `report`; `farm` = `kiambu`, `uasinGishu`, `nakuru` or `transNzoia`; `kind` = `sparrow`, `kestrel` or `condor`; `t` = seconds into the screen; `view` = `follow`, `camera`, `map` or `spray`; `landAt` / `sprayAt` press Land now / start spraying at that time; `insets=1` fakes iPhone safe areas. Without the flag none of this is compiled in.
