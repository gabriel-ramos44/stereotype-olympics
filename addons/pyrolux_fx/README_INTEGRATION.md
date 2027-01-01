# Minimal include for the local PYROLUX smoke asset

The original package stays unchanged in `assets/free-smoke-vfx-godot-4_v1.0.2/`.
The asset package remains local and is not included in this commit; install it at that path on other machines.
The subway spray reuses its `pyrolux_puff.gdshader` and `pyrolux_meshes.gd` from the copies in this directory, because the export skips folders with their own `project.godot`.

The shader contains an absolute `res://addons/pyrolux_fx/shaders/pyrolux_common.gdshaderinc` include.
This directory provides unchanged copies of these three files, with the original MIT license and credits.
No editor plugin, global wind, demo scene or project setting is enabled.

Subway-specific colors, horizontal emission and timing live in
`scripts/minigames/japan_subway/subway_spray_burst.gd`.
