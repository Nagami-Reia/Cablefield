# Cablefield

[UE 5.8 原教室启动](UE5/README.md) · [设备和应用](Docs/Device/PRESENTATION.md) · [交叉核验](Docs/Device/TEST_REPORT.md)

**Build the grid. Play the game. Survive the class.**

Cablefield is a 3D classroom infrastructure and survival simulator featuring unauthorized cable management, unreliable campus Wi-Fi, playable mini-games, hardware progression, and teacher boss battles.

The project is inspired by actual, occasionally questionable, school experiences.

## Current Concept

The game combines real-time classroom battles with turn-based school life and long-term equipment progression.

During each class, players attempt to play games on their in-game devices while managing electricity, internet connectivity, battery life, school regulations, and teacher interventions.

A classroom battle can be won in two ways:

- **Survival Victory:** Survive until the school bell rings.
- **Elimination Victory:** Reduce the teacher's in-game HP to zero.

## Planned Features

### Classroom Simulation

- Interactive 3D classroom environments.
- Power distribution and cable management.
- Simulated circuit breaker trips and infrastructure failures.
- Unreliable campus Wi-Fi, including latency, congestion, packet loss, and disconnections.
- Interactive environmental objects and cascading incidents.

### Devices and Equipment

- Laptops, desktop computers, tablets, and smartphones.
- Different hardware performance, battery capacity, power consumption, and screen sizes.
- Device-specific advantages and disadvantages.
- Equipment purchasing, upgrading, charging, and maintenance.
- Character-specific signature equipment.

### Classroom Combat

- Teachers with individual attributes, abilities, and AI behavior.
- Teacher patrols, device inspections, cable removal, and equipment confiscation.
- Abstract combat damage and environmental interactions.
- Character abilities, equipment effects, and team compositions.

### Playable Mini-games

Players will actually be able to play games on their in-game devices rather than simply pressing a button to generate a score.

Mini-games will interact with the hardware, power, network, and classroom simulation systems.

A modular mini-game SDK is planned to support future expansion.

### School Life

- Multiple classes throughout a school day.
- Different teachers and school regulations.
- AI-controlled classmates.
- After-school activities, equipment shopping, and charging.
- Long-term character and equipment progression.

### Multiplayer

Both single-player and multiplayer modes are planned, including cooperative and competitive gameplay.

Multiplayer compatibility should be considered from the beginning of development, even though its full implementation is not an immediate priority.

### Campus Exploration

Free exploration of the school campus may be implemented in the future. This is currently a low-priority feature.

## Technical Direction

The current experimental framework is built in Godot. Future development will transition to Unreal Engine 5.

The current prototype technology stack is:

- **Godot 4** — Game engine
- **GDScript** — Primary programming language
- **Blender** — 3D modeling
- **glTF** — 3D asset interchange

The project will follow a modular, data-driven architecture, separating simulation logic, game systems, presentation, assets, and content definitions.

## Initial Development Priorities

| Priority | Scope |
|---|---|
| P0 | Simulation core, classroom battles, combat, teacher AI, devices, power, networking, mini-game SDK |
| P1 | Characters, signature equipment, student AI, school rules, economy, progression |
| P2 | Multiplayer implementation, advanced incidents, additional content |
| P3 | Campus exploration, modding, extended school life |

The initial goal is to develop a playable classroom prototype before expanding the game's content and scope.

## Development Workflow

I have included BUNDES 0.6, an AI-assisted development framework that I personally use and have found quite useful for managing modular development, task delegation, integration, and testing.

Feel free to try it if you find it useful. It is entirely optional, and contributors are welcome to use their own development workflows.

BUNDES is not a runtime dependency of Cablefield.

## Project Status

**Early development — pre-alpha**

Most mechanics described above are currently design concepts rather than implemented features. The architecture, gameplay mechanics, and development priorities are subject to change.

Suggestions, experiments, and contributions are welcome.

## Disclaimer

Cablefield is a fictional simulation. Its electrical systems, infrastructure incidents, and combat mechanics are abstract gameplay systems and are not intended to represent real-world electrical practices.
