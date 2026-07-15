![Livemap Overview](../screenshots/livemap_overview.png)
This is a brief overview of the tools and features available on the Livemap. Here you will find realtime positions of ships as well as aircraft of interest in different areas of operations. You can place markers, share them with colleagues, measure distances and courses, and inspect historical tracks.

## Map Layers

![Map Layers](../screenshots/map_layers.png)
The map has several different layers, which can be toggled using the buttons on the bottom left and right.

### Vessel Layers

Aircraft are displayed in blue (state) and orange (NGO). Ships are strong yellow (NGO vessels) and light yellow (all others). You can configure how much detail to show about these vessels:

- **Aircraft & Ships**: These layers can be toggled through three states:
  - **Shown**: Displays both the full track and the latest position.
  - **Latest only**: Displays only the latest position marker.
  - **Hidden**: Hides both the track and the marker.

When zooming in you will start to see little knots on each track, those are the actual points that were received.

### Background Layers

These layers can be turned on or off via the **"Base Layers"** menu in the bottom right corner:

- **Oil/Gas Platforms**
- **SAR and Military Zones**
- **Territorial Sea (12 NM)**
- **Hard Limits** (specific for aerial ops)
- **Grid** (specific for aerial ops)

## Interacting with the Map

- **Mouse Coordinates:** The coordinates under your mouse cursor are continuously displayed at the bottom-left of the map in both DMS (Degrees, Minutes, Seconds) and decimal formats.
- **Right-Click Context Menu:** Right-clicking (or long-pressing on touch devices) anywhere on the map opens a context menu with the following options:
  - **Copy Coordinates (Decimal) / (DMS):** Copies the location's latitude and longitude in decimal or DMS format to your clipboard.
  - **Add marker here**: Places a new marker at the selected location.
  - **Measure distance:** Activates the measurement tool.

## Settings

Clicking the **Cog icon** in the top left opens the settings window, where you can configure:

- **Timezone**: Choose between **UTC** or your **Browser's** local time. This affects all time displays on the map.
- **Visibility**: Fine-tune what is shown for different vessel categories (NGO Aircraft, State Aircraft, NGO Ships, Other Ships).
  - **Icon**: Show/hide the vessel marker.
  - **Track**: Show/hide the historical track.
  - **Track Time**: Set how many hours of history to display for each category.

## Markers

You can place markers on the map for your own reference. They are not uploaded to the server but stored in your browser. So you can reload the page and the markers will survive. You can also export and share markers with others (see below).

### Adding Markers

There are two ways to add a marker:

1. **Context Menu**: Right-click on the map and select "Add marker here".
2. **Green "Place Marker"** Button in the top left: Click the "Place Marker" button to open a dialog where you can enter a name, color, and coordinates manually.

### Managing Markers

- Edit/Remove: Click on a marker to open its popup, which contains "Edit" and "Remove" buttons.
- Import/Export: Use the **"Import/Export"** menu in the bottom right corner to:
  - Import markers from a JSON file. This file can be shared with colleagues, and is also compatible with the AP Shift map.
  - Import flight plans (FPL).
  - Export all current markers to a JSON file.
  - Remove all markers at once.

## Accepted coordinate formats

When adding or editing a marker, you can input coordinates in various formats. The system supports:

- Lat, Lon (Decimal): 35.123, 12.456
- DMS with symbols: 35° 30' 0" N, 12° 30' 0" E
- DM with shorthand: 12d 34m N / 123d 45m E
- DDMM/DDDMM: 3530/01230
- DMS with spaces: 35 30 0 N / 12 30 0 E
- DMS with spaces (no slash): 34 02 N 012 03 E
- Directional with decimal minutes: N 34° 29.471' E 012° 29.11'
- Compact DMS (seconds): N3029271 E01219010
- Compact DM (decimal minutes): N302927.1 E0121901.0

If an added coordinate is ambiguous, you will see a choice of which parser to use.

## Measurement Tool

![Measurement Tool](../screenshots/measurement_tool.png)
To measure the distance and bearing between two points:

1. Right-click on the map and select "Measure distance".
2. Click on the map to set the first point.
3. Move your mouse to the desired endpoint. A line will be drawn dynamically, showing the distance (in km and nm) and bearing.
4. Click a second time to fix the measurement line.
5. To clear a measurement, right-click again and choose "Clear measurement", or press `Esc`.

## History Playback

You can replay vessel movements from the last 24 hours to analyze situations:

1. Click the **History icon** (clock with arrow) in the top left.
2. A playback control bar will appear at the bottom.
3. Use the **Play/Pause** button or drag the **Time Slider** to scrub through time.
4. The map will update to show positions and tracks as they were at that specific moment.
5. Press **Esc** or click the History icon again to exit playback mode.

## Track Inspection

![Track Inspection](../screenshots/track_inspection.png)

You can scroll through the history of the track of a chosen vessel to find out where it was at a certain time:

1. Click on the vessel's latest position marker to open a popup.
2. Click the "Inspect Track" button.
3. The vessel's full track will be highlighted. As you move your mouse along the track, or drag across it on touch devices, a popup will display details for that point, including timestamp and coordinates.
4. Press the `Esc` key to exit inspection mode on desktop, or use the on-screen close button on touch devices.
