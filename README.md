# Urban Labyrinth: Navigating Pulchowk Campus with A* Algorithm

<p align="center">
  <img src="src/Resources/icons/urban_labyrinth_256.png" alt="Urban Labyrinth Logo" width="256" />
</p>

## Overview
Urban Labyrinth offers a detailed 3D simulation of the Pulchowk Campus, designed to facilate navigation to designated parking locations within the campus using the A* pathfinding algorithm. The project's core focus lies in delivering a realistic representation of the campus environment while leveraging pathfinding algorithms for practical navigation scenarios.


## Key Features

### Campus Explorer
Start in an interactive top-down view of the existing campus geometry. Drag to pan, use the zoom buttons or mouse wheel, and select a landmark on the map or from the list. **Walk there** follows the current campus navigation mesh to a point near that building. The original driving, parking and flyover modes are still available.

This is a schematic campus recreation, not an official survey or accessibility map. Building labels are derived from the existing scene. Walking routes follow the existing road/parking mesh and end near a landmark, not inside a building.

### Detailed 3D simulation of the Pulchowk Campus
Experience a vivid portrayal of Pulchowk Campus in detailed 3D simulation.
<p align="center">
  <video src="https://github.com/bishal0602/UrbanLabyrinth/assets/106395844/645fef9f-9ffa-4bd8-b51b-3402dafd03c6" controls="controls" alt="Pulchowk Campus View" width="720"></video>
</p>

### Parking Location Selection
Choose from various parking locations located within the campus.
<p align="center">
  <img src="https://github.com/bishal0602/UrbanLabyrinth/assets/106395844/e6773a90-1892-42fc-9df4-0d8c4500047b" alt="ParkingUI" width="720" />
</p>

### A* Pathfinding Algorithm
Efficiently navigate through the campus using the A* pathfinding algorithm..
<p align="center">
  <img src="https://github.com/bishal0602/UrbanLabyrinth/assets/106395844/cd9a0030-b3f5-49d3-9884-b4856bf4fa9d" alt="Gameplay" width="720" />
</p>


## Controls

### Map and walking
- Select **Map**, or press `M`. Drag to pan, scroll or use **+ / −** to zoom, and use **Fit map** to reset.
- Select a building marker or the landmark list; choose **Centre landmark** or **Walk there**.
- Select **Walk**, or press `F`. Use `W/S` to walk forward/back, `A/D` to turn, or the arrow keys and onscreen movement controls. Moving manually cancels automatic walking.
- **Tour** restores the original flyover. Escape returns to the map.

### Drive Mode
- Press `X` to enter Drive Mode.
- Use arrow keys to drive and turn.
- Hold `Shift` for a speed boost.

### Parking Mode
- Press `P` to enter Parking Mode.
- Select the location you want to park in.

## Usage

### For Windows Users
Download the executable file from the [releases](https://github.com/bishal0602/UrbanLabyrinth/releases/tag/v2.0.0) section.

<a href="https://github.com/bishal0602/UrbanLabyrinth/releases/download/v2.0.0/UrbanLabyrinth.exe" download>
  <img src="https://github.com/bishal0602/UrbanLabyrinth/assets/106395844/4c7c5a1e-879c-40aa-a31c-403467e5871b" alt="Download UrbanLabyrinth.exe" width="80" />
</a>

### Browser preview
The Web export preset is available for Godot 4.2.x. See [browser build and hosting instructions](docs/WEB.md) for local preview and compatibility requirements.

### Building from Source
For other operating systems or if you prefer building from source:

1. **Clone the Repository:**
   ```bash
   git clone https://github.com/bishal0602/UrbanLabyrinth.git
   ```

2. **Open in Godot Engine:**
   Open `src/project.godot` in [Godot Engine](https://godotengine.org/) 4.2.x.

3. **Build and Run:**
   Use Godot's built-in tools to build and run the project.

## Regression checks

Run the focused tests without importing campus art or audio:

```sh
GODOT_BIN=godot ./scripts/test-core.sh
```

For the full campus entry-point check, run these with the matching Godot executable and imported assets:

```sh
godot --headless --path src res://tests/test_navigation.tscn
godot --headless --path src res://tests/test_campus_explorer.tscn
```

The first checks the existing car and navigation edge cases; the second exercises the actual campus entry point, map controls, landmark selection, walking, and return to the original modes.

## Geographic accuracy and future assets

The new labels and map are based on the existing scene nodes. No unverified new building footprints or textures have been added. To replace approximate architecture incrementally, use permission-cleared campus survey coordinates and photographs (or approved drone photogrammetry), align each model with its surveyed footprint, preserve collision and navigation geometry, and validate the landmark locations with campus users. Document asset attribution and reuse permissions before publishing updated meshes.

## Contributors
- [@bhuwantechnical](https://github.com/bhuwantechnical)
- [@bishal0602](https://github.com/bishal0602)
- [@dthp3277](https://github.com/dthp3277)
