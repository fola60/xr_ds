# XR Distributed Systems

**Name:** Afolabi Adekanle

**Student Number:** C23330061

**Class Group:** Afolabi Adekanle

**Video:**

[![YouTube](https://img.youtube.com/vi/lKwagQkMXvU/0.jpg)](https://www.youtube.com/watch?v=lKwagQkMXvU)

---

# Description of the project

**XR Distributed Systems** is an interactive mixed-reality educational game built for the Meta Quest 3S in Godot 4.7 using OpenXR passthrough and the Meta Scene SDK. Instead of reading diagrams about backend architecture, the learner builds and operates a physical, room-scale data centre in their own room.

Requests enter from a virtual **Internet** doorway on the wall, travel along see-through cables into servers, load balancers, message queues, caches, and databases, and earn coins as responses return. Every latency spike, queue overflow, memory crash, and upkeep trade-off is visible in real time on the **SLA Board**, **Goals Board**, **Device Panels**, and a goal-aware **Wrist Watch**.

The campaign teaches six core distributed systems concepts across 6 structured levels plus an **Endless Mode**:

| Level | Title | Concept Taught |
|---|---|---|
| 1 | **Scale up** | **Vertical scaling** — upgrading a single server's CPU to handle growing traffic and keep average latency low |
| 2 | **Balancing** | **Horizontal scaling** — spreading traffic across multiple servers behind a Load Balancer once one machine hits its ceiling |
| 3 | **Spikes** | **Buffering with Message Queues** — absorbing sudden flash-sale traffic bursts without over-provisioning servers |
| 4 | **Caching** | **Caching & Little's Law** — reducing database round-trip latency so large in-flight requests stop piling up in server RAM |
| 5 | **Replicas** | **Redundancy & shared state** — surviving periodic hardware crashes with multiple servers sharing a Database |
| 6 | **Auto scaling** | **Elastic capacity** — configuring per-server load `%` thresholds on a Load Balancer to handle traffic waves while staying profitable |
| ∞ | **Endless** | Combines all concepts under escalating traffic waves for a high-score survival run |

---

# Instructions for use

### Quest Controls
- **Grip (Side button):** Grab and move servers, devices, CPU/RAM parts, cables/plugs, and buy items from the Store. You can also grab the **STORE** header or **Internet** door frame to position them anywhere in your room — their placement stays locked across restarts and levels.
- **Trigger (Index finger):** Press UI buttons on Device Panels, Level/Pause menus, and **`?`** help icons.
- **B / Y Button (hold 1s):** Restart the current level.
- **Menu Button (Left controller):** Pause and open the Level Menu / Controls card.
- **Meta Button (hold):** Recenter the room and reset wall fixture placement.
- **Left Wrist:** Tilt your left wrist to view the live Watch (automatically displays the metrics relevant to the current level's goals plus a flashing countdown timer).
- **Hand Tracking:** Pinch thumb and index finger to grab or press.

### Wiring & Building
1. **Buy hardware** from the Store wall using coins earned from answered requests (or drop unwanted devices/parts into the **Sell Bin** for a refund).
2. **Install parts** by grabbing a CPU or RAM card and holding it inside a server chassis until the preview snaps into place.
3. **Wire cables** by grabbing the plugs hanging from the Internet door, Load Balancers, Message Queues, Servers, or Caches and plugging them into valid target sockets:
   - `Internet → Server | Load Balancer | Message Queue`
   - `Load Balancer <-> Message Queue <-> Server`
   - `Server -> Database | Cache`
   - `Cache -> Database`
4. **Configure devices** on their floating 3D panels (power toggle, Round Robin / Least Connections, Manual / Auto scaling with per-server `Add above` `%` limits, and **`?`** help overlays explaining each component).

---

# How it works

- **Passthrough & Room-Scale Spatial Layout (`autoload/xr_mode.gd`, `levels/play_area.gd`, `levels/room_planner.gd`, `player/scene_anchor.gd`):**
  Uses Godot OpenXR Vendors with Meta passthrough and Meta Scene SDK anchors (`wall_face`, `table`, `door_frame`, `window_frame`, furniture). `RoomPlanner` scans tracked room geometry to place wall fixtures (`Users` door, `Store`) and table/floor hardware without overlaps. Manually positioned room fixtures persist across level loads via `XRMode.room_fixtures`.
- **Simulation & SLA Tracking (`autoload/game_state.gd`, `requests/user_door.gd`, `requests/request.gd`):**
  `UserDoor` spawns typed `GET`/`POST` requests with configurable rates, memory footprints (`mem_mb`), and shared-data requirements (`needs_data`). Request mesh scale reflects payload memory size (`mem_mb`). `GameState` maintains a rolling 20-second latency window computing 50th, 75th, 90th, 95th, and 99th percentiles, tracks user happiness, upkeep costs, coin payouts, and per-key database write versions (`key_versions`).
- **Device Architecture (`devices/`):**
  All infrastructure inherits from `Device` (`devices/device.gd`) and communicates via directed `downstream` links managed by `Wiring` (`levels/wiring.gd`).
  - `Server` (`devices/server.gd`) simulates multi-core CPU processing (`WORK_PER_REQUEST / clock_ghz`), an 8-slot wait queue, in-flight + stored RAM accounting (OOM drops/crashes), stateless DB-backed reads/writes, 10s boot timers, and hardware crashes.
  - `LoadBalancer` (`devices/load_balancer.gd`) supports Round Robin, Least Connections, and **Auto scaling** with per-server `Add above` load percentage thresholds (`Always` or `30%–90%`), 15% scale-down hysteresis, post-removal capacity checks, and a 4-second stabilization cooldown to prevent flapping.
  - `MessageQueue` (`devices/message_queue.gd`) buffers bursts with configurable capacity, broker dispatch delay, and request expiration timeouts.
  - `Cache` (`devices/cache.gd`) and `Database` (`devices/database.gd`) simulate cache hits/misses, write-through updates, and slow DB latency.
- **Custom 3D Pixel UI & XR Interaction (`ui/`, `interaction/`, `player/xr_hand.gd`):**
  All 3D interfaces (`DevicePanelView`, `SlaBoard`, `GoalBoard`, `LevelMenu`, `WatchView`, `WaveBanner`, `PixelLabel3D`) render crisp pixel-art graphics and custom bitmap fonts (`PixelFont` / `PixelUI`) onto `CanvasQuad` surfaces with raycast hover/press detection (`PressableSurface`). `XRHand` provides an always-visible aim beam, haptic feedback pulses, controller grip/trigger bindings, and hand-tracking pinch detection.
- **Level System & Persistence (`levels/level.gd`, `levels/goal.gd`, `levels/progress.gd`):**
  Each level subclasses `Level` to define its traffic schedule, events, starting economy, goals, and Watch metrics. Completion stars and Endless records persist in `user://progress.cfg`.

---

# List of classes/assets in the project

| Class / Asset | Source |
|---|---|
| `autoload/game_state.gd`, `xr_mode.gd`, `game_input.gd`, `sfx.gd` | Self written |
| `devices/device.gd`, `server.gd`, `server_preview.gd`, `load_balancer.gd`, `message_queue.gd`, `cache.gd`, `database.gd`, `device_setting.gd` | Self written |
| `interaction/holdable.gd`, `holder.gd`, `drop_target.gd`, `device_grip.gd`, `ram_grip.gd`, `part_slot.gd`, `plug.gd`, `socket.gd`, `cable.gd`, `sell_bin.gd` | Self written |
| `levels/level.gd`, `level_1.gd`–`level_6.gd`, `endless.gd`, `goal.gd`, `progress.gd`, `boot.gd`, `wiring.gd`, `play_area.gd`, `room_planner.gd`, `placeable.gd` | Self written |
| `parts/server_part.gd`, `cpu_part.gd`, `ram_part.gd`, `part_visuals.gd` | Self written |
| `player/player.gd`, `xr_rig.gd`, `xr_hand.gd`, `scene_anchor.gd`, `desktop_player.gd`, `desktop_holder.gd` | Self written |
| `requests/request.gd`, `user_door.gd`, `drop_pop.gd` | Self written |
| `store/store.gd`, `shop_item.gd`, `shop_button.gd`, `part_card.gd` | Self written |
| `ui/pixel_ui.gd`, `pixel_font.gd`, `pixel_label_3d.gd`, `icons.gd`, `canvas_quad.gd`, `pressable_surface.gd`, `drag_surface.gd`, `device_panel.gd`, `device_panel_view.gd`, `sla_board.gd`, `goal_board.gd`, `level_menu.gd`, `watch.gd`, `watch_view.gd`, `wave_banner.gd`, `help_button.gd`, `device_alert.gd`, `preview_badge_view.gd`, `guide.gd` | Self written |
| `art_source/build_models.py`, `server.blend`, `cpu.blend`, `ram.blend`, `devices/models/*`, `parts/models/*` | Self written (Blender / Python) |
| `audio/*.ogg`, `audio/beep.wav`, `audio/process.wav` | [Kenney Audio Packs (CC0)](https://kenney.nl/assets) + synthesized WAV effects |
| `addons/godotopenxrvendors` | [Godot OpenXR Vendors](https://github.com/GodotVR/godot_openxr_vendors) |
| `addons/godot-xr-tools` | [Godot XR Tools](https://github.com/GodotVR/godot-xr-tools) |
| `addons/hand_pose_detector` | [Godot Hand Pose Detector](https://github.com/Malcolmnixon/GodotHandPoseDetector) |
| `addons/debug_draw_3d` | [Debug Draw 3D](https://github.com/DmitriySalnikov/godot_debug_draw_3d) |

---

# References

- [Godot Engine 4 XR Documentation](https://docs.godotengine.org/en/stable/tutorials/xr/)
- [Godot OpenXR Vendors Plugin](https://github.com/GodotVR/godot_openxr_vendors) — Meta Quest passthrough & Meta Scene SDK
- [Godot XR Tools](https://github.com/GodotVR/godot-xr-tools)
- [Godot Hand Pose Detector](https://github.com/Malcolmnixon/GodotHandPoseDetector)
- [Debug Draw 3D](https://github.com/DmitriySalnikov/godot_debug_draw_3d)
- [Kenney Interface Sounds, Impact Sounds & Digital Audio (CC0)](https://kenney.nl/assets)

---

# What I am most proud of in the assignment

I'm most proud of the game's feel. It gives feedback in multiple ways, from the watch on your wrist to spatial sounds, haptics, and flashing alerts. I'm also proud of how the levels are designed. Each level teaches a distributed systems concept by making that lesson the only reliable way to beat the level.

---

# What I learned

I learned how to teach abstract concepts like p50 vs p99 latency, how a slow database causes in-flight RAM buildup, shared state, message queues, and auto scaling intuitively and visually in XR. Building the simulation also deepened my understanding of these concepts, for example, how AWS auto scaling uses hysteresis (scaling down at a lower threshold than you scale up), post-removal capacity checks, and cooldown windows so servers don't constantly flap on and off.

---

# Proposal 

## XR Distributed Systems

This game will help users learn how real systems stay fast and consistent under load by building one.

**Team:** Afolabi Adekanle

### What the learner learns

The basics of distributed systems, the ideas behind every large website and app:

- **Latency and queueing.** Why a server slows down long before it is "full", and why p99 latency breaks before p50.
- **Vertical vs horizontal scaling.** Making one machine faster, then hitting its ceiling and adding more machines.
- **Load balancing.** Spreading traffic across servers with strategies like round robin and least connections.
- **Shared state.** Why servers need a shared database, and how bottlenecks can arise with one.
- **Trade-offs.** Cost against reliability. Users will learn about paying for capacity they might not need, or breaking their SLA.

### How they learn it

The learner runs a small "data centre" in passthrough. Requests slide in along the floor from a users door, and every response that floats back through it earns coins.

- **Show, try, check.** Each level introduces a problem, the learner will experience how the problem affects their system and then learn how to fix it. For example, Level 1: a single server gets overloaded, the learner buys a faster CPU, and the server can handle the load.
- **An SLA to meet.** A tall tube holds the last 100 requests, sorted fastest to slowest. Rings mark the median and the slowest 1%, and turn red when they miss their targets. Missing the SLA costs money, and failing it for too long ends the run.
- **Hands on building.** Learners buy life size servers, load balancers and databases from a store, place them anywhere, and install parts like CPUs and RAM by hand.
- **Visible systems.** GET and POST requests look different and the size of each request is reflected in the visual size, queues show as lights on the front of each server, and installed parts are visible inside it. Learners can see what is happening to each component.
- **Endless mode.** After the tutorial levels, learners combine everything they have learned into a highscore style endless mode in which all of the concepts of the levels will be combined and they will have to make tradeoffs for cost and reliability.

### Technology

- **Godot 4.7** with GDScript
- **Godot OpenXR Vendors** for the Meta Quest 3S: passthrough and the Meta Scene SDK
- **Godot XR Tools** grabbing, pointing and teleporting
- **Blender**, servers, CPUs, RAM
