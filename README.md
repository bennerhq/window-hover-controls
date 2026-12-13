# Window Hover Controls

An Omarchy shell overlay that gives every Hyprland window its own title bar
with minimize, maximize, close, pin, corner, and width controls. The surface
is positioned over each window; it does not modify the application's Wayland
surface.

The manager polls `hyprctl cursorpos` once and creates an independent overlay
for each Hyprland window. Each bar follows its own window geometry and hides
when that window loses focus. The input region is empty until a bar is visible.

Click the pin button to keep the focused window's bar visible. Double-click it
to toggle the persistent always-visible setting. The corner and width settings
are stored in `~/.local/state/omarchy/settings/window-hover-controls.json`.
Use the diagonal-arrow button to toggle the bar between the inside and outside
edge of the window frame.
