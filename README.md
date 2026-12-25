# Kernel Panic

**Kernel Panic** is a fast-paced arcade action game developed in **Godot Engine** featuring procedurally generated worlds, dynamic enemy spawning, and responsive player mechanics. The game is open-source and designed for PC platforms.

---

## Project Status

🚧 **Work in Progress** – Core systems implemented, ongoing content and polish

---

## Web and Desktop Port

A rewrite in TypeScript and Canvas 2D lives in [`web/`](web/README.md). It runs in desktop and mobile
browsers and is packaged for Linux and Windows. This is the version published on
itch.io. The Godot project below is unchanged; its export workflow now runs only by hand.

---

## Technologies

- **Engine:** Godot 4.5 (GL Compatibility renderer)
- **Language:** GDScript
- **Target Platforms:** Windows, Linux, macOS, Android (web export available)
- **Audio:** Spatial 3D audio support, music and SFX management

---

## Features

- **Procedural World Generation:** Multiple world types (CURVES, SQUARE, HEX, DIAMONDS, VORONOI)
- **Dynamic Enemy AI:** Wave-based spawning with pattern-based bullet formations
- **Visual Effects:** Shader-based elastic world deformation, vignette borders, color schemes
- **Player-Centric Gameplay:** Responsive controls, item-based progression, scoring system
- **Platform Support:** Desktop (Windows/Linux/macOS) and mobile (Android) with adaptive controls

---

## Installation & Setup

### Requirements
- Godot Engine 4.5 or compatible version

### Running Locally

1. Clone the repository:
   ```bash
   git clone https://github.com/coulisse/kernel_panic.git
   cd kernel_panic
   ```

2. Open the project in Godot Engine

3. Run the game:
   - Press **F5** or click the Play button in the editor

### Project Settings

Key configurable settings in `project.godot`:
- `global/map_size` – World size (default: 3000.0)
- `global/camera/clamp_at_map_borders` – Camera boundary constraint (default: true)
- `global/debug/force_world_mode` – Force a specific world type for testing

---

## Project Architecture

### Overview

Kernel Panic follows a **Manager-based architecture** where `GameBootstrapper` initializes and coordinates all systems. The main game loop is driven by `game_scene.gd`, which manages rendering and physics through a set of specialized managers.

### System Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────┐
│                         game_scene.gd                           │
│                    (Main Game Loop - _ready, _draw,              │
│                     _physics_process, _input)                   │
└────────────────────┬──────────────────────────────────────────────┘
					 │
					 ▼
		 ┌───────────────────────────┐
		 │  GameBootstrapper         │
		 │  (Initialization)         │
		 └────────┬──────────────────┘
				  │
		┌─────────┼─────────┬──────────┬──────────┬──────────┐
		│         │         │          │          │          │
		▼         ▼         ▼          ▼          ▼          ▼
	┌────────┐ ┌──────┐ ┌──────────┐ ┌────┐ ┌────────┐ ┌───────┐
	│ Level  │ │UIManager│ Audio   │Shader│ World  │ Enemy  │
	│Manager │ │        │Manager   │Effects│Manager │Spawner │
	└────────┘ └──────┘ └──────────┘ └────┘ └────────┘ └───────┘
		│         │         │          │        │         │
		│         │         │          │        ▼         │
		│         │         │          │   ┌──────────────┘
		│         │         │          │   │
		▼         ▼         ▼          ▼   ▼
	LevelData  ColorScheme AudioBus  Shader  WorldGenerator
						   Manager         │
										   ▼
									(World generation:
									 Polygons, curves,
									 navigation data)
```

### Core Scripts & Responsibilities

#### **Entry Points**

| Script | Role | Location |
|--------|------|----------|
| `game_scene.gd` | Main game loop, rendering, input handling | `scenes/levels/` |
| `game_bootstrapper.gd` | Initializes all managers | `scenes/levels/` |

#### **Managers (System Coordinators)**

| Manager | Responsibility | Location |
|---------|-----------------|----------|
| **LevelManager** | Level loading, progression, level-based events | `scenes/levels/` |
| **UIManager** | Health display, score tracking, UI updates | `scenes/levels/` |
| **AudioManager** | Sound effects, music playback, spatial audio | `scenes/levels/` |
| **BouncingShaderEffects** | Elastic world deformation, visual effects | `scenes/levels/` |
| **EnemySpawner** | Enemy wave management and spawning logic | `scenes/levels/` |

#### **World Generation & Data**

| Component | Purpose | Location |
|-----------|---------|----------|
| **WorldGenerator** | Procedural polygon/curve generation, navigation setup | `scenes/levels/` |
| **LevelData** | Level configuration, world types, difficulty scaling | `scenes/levels/` |
| **ColorScheme** | Color palette management per world type | `scenes/levels/` |

#### **Utilities & Supporting Systems**

| Component | Purpose | Location |
|-----------|---------|----------|
| **NoiseGenerator** | Perlin/Simplex noise for world generation | `scripts/` |
| **Log** | Debug logging system | `scripts/` |
| **ItemData** | Weapon/utility item base class | `scenes/items/` |
| **ItemDataWeapon** | Weapon-specific item properties | `scenes/items/` |
| **ItemDataUtility** | Utility item properties | `scenes/items/` |

---

### Data Flow

```
User Input (_input)
	   │
	   ▼
game_scene → managers["level"] → LevelManager → LevelData
	   │
	   ├─→ managers["ui"] → UIManager → UI Updates
	   │
	   ├─→ managers["audio"] → AudioManager → AudioBus
	   │
	   ├─→ managers["shader"] → BouncingShaderEffects → Shader Material
	   │
	   ├─→ managers["enemy"] → EnemySpawner → Enemy Spawning
	   │
	   └─→ _draw() → WorldGenerator → Visual Rendering
			└─→ Border rectangles, vignette effects
```

---

### File Organization

```
kernel_panic/
├── scenes/
│   ├── levels/
│   │   ├── game_scene.gd           # Main game loop
│   │   ├── game_bootstrapper.gd    # System initialization
│   │   ├── level_manager.gd        # Level coordination
│   │   ├── level_data.gd           # Level configuration
│   │   ├── world_generator.gd      # Procedural generation
│   │   ├── color_scheme.gd         # Color management
│   │   ├── ui_manager.gd           # UI coordination
│   │   ├── audio_manager.gd        # Audio system
│   │   ├── bouncing_shader_effects.gd       # Visual effects
│   │   ├── enemy_spawner.gd        # Enemy management
│   │   └── game_bootstrapper.gd    # Bootstrap system
│   ├── player/                     # Player scene & scripts
│   ├── enemy/                      # Enemy scenes & AI
│   ├── bullets/                    # Bullet types
│   ├── items/                      # Item definitions
│   └── ui/                         # UI elements
├── scripts/
│   ├── global.gd                   # Global autoload
│   ├── log.gd                      # Logging utility
│   └── noise.gd                    # Noise generation
├── assets/                         # Audio, sprites, fonts
└── shaders/                        # GLSL shader files
```

---

### Initialization Sequence

1. **Game Scene Ready** → `_ready()` is called
2. **GameBootstrapper** instantiates and initializes all managers
3. **LevelManager** generates level data and loads the first level
4. **WorldGenerator** creates procedural geometry
5. **Game Loop** starts: `_physics_process()`, `_draw()`, `_input()`

### Main Loop Workflow

- **`_physics_process(delta)`** – Player movement, camera updates, game state
- **`_draw()`** – Renders world geometry, borders, effects
- **`_input(event)`** – Handles player input (keyboard, mouse, touch)

---

## Credits & Assets

- **Sound & Music:** OpenGameArt.org community assets
- **Sprites & Graphics:** Original and open-source game art assets
- **Engine:** Godot Foundation

---

## License

This project is open source. See `LICENSE.txt` for details.

---

## Contributing

Contributions are welcome! Please feel free to submit issues and pull requests to improve the game.

---

**Developed with Godot Engine**
