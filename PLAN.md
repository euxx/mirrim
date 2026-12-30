# Mirrim project plan

Mirrim provides a quick, local camera check from the macOS menu bar. The first release covers a single floating preview with optional pinning, horizontal mirroring, saved window geometry, and optional launch at login. Photos, recording, filters, retouching, camera selection, global shortcuts, a settings window, and a permanently open preview are outside this scope.

## Preview behavior

| Area | Expected behavior |
| --- | --- |
| Menu bar | Show a monochrome, rounded rectangular mirror with a short handle. Support light and dark appearances. Keep the Dock clear. |
| First open | Prefer the built-in display, then the main display, then the first available display. Center on the physical screen even with a side Dock. Leave 8 pt below the top of the usable area. |
| Geometry | Start at 400 × 300 pt. Keep a 4:3 aspect ratio and a minimum width of 200 pt when space permits. Keep the preview within the usable screen area after a drag or display change. |
| Placement | Restore the display with the largest overlap. If the saved frame is entirely offscreen, fit it on the preferred display. |
| Appearance | Float a nonactivating, borderless panel above regular windows. Use rounded corners, a soft shadow, and a center crop that fills the preview without stretching the video. |
| Startup | Show only a centered aperture symbol. On macOS 15 and later, rotate it slowly unless Reduce Motion is enabled. |
| Mirroring | Default to on. Reveal a translucent button at the lower right only while hovering over live video. Update the image, tooltip, accessibility label, and preference together. |
| Dragging | Drag inside to move or drag an edge or corner to resize. Continue when the pointer leaves the panel. Save the frame when the drag ends. |
| Bottom edge | Show a short handle at the bottom center on hover over live video. Drag the bottom edge between the corners to resize about the current top center in 4 × 3 pt steps. Stop at the largest step that fits the usable area, or at 200 × 150 pt when shrinking. |
| Pinning | Each preview opens unpinned. On hover over live video, show a pin at the upper right. Use “Pin Preview” and “Unpin Preview” for the tooltip and accessibility label. Keep the filled pin dimly visible when the pointer leaves. Pinning only affects outside clicks. Unpinning leaves the preview open. |
| Spaces | Switching desktops alone keeps the preview open. Capture may continue on another Space. |
| Dismissal | Close on a second menu bar click or Esc with keyboard focus. Outside clicks close the preview unless it is pinned, a drag is in progress, or the camera permission prompt is open. |
| Lifecycle | Dismiss on display sleep, user session deactivation, or quit. Right-clicking or Control-clicking the status item dismisses the preview and opens the menu with Launch at Login and Quit Mirrim. |
| Launch at Login | Off by default. Read the checkmark from macOS each time the menu opens. If approval is required, open Login Items in System Settings on selection. At login, show only the menu bar icon and keep the camera idle. |

## Implementation

Swift Package Manager builds one executable and one test target. The Makefile assembles the macOS app bundle. AppKit owns the interface and AVFoundation supplies the preview layer.

| Source | Responsibility |
| --- | --- |
| [AppDelegate](Sources/Mirrim/AppDelegate.swift) | Own the menu bar item, manage login through `SMAppService.mainApp`, reuse the panel, and handle display and session changes. |
| [PreviewPanel](Sources/Mirrim/PreviewPanel.swift) | Select the screen, manage outside clicks, and own one camera per opening. |
| [PreviewView](Sources/Mirrim/PreviewView.swift) | Present camera states, handle dragging and resizing, and manage the mirror button and temporary pin state. |
| [PreviewGeometry](Sources/Mirrim/PreviewGeometry.swift) | Calculate placement and constrained resizing using screen rectangles. |
| [Preferences](Sources/Mirrim/Preferences.swift) | Persist `previewFrame` and `mirrored` in user defaults. |
| [Camera](Sources/Mirrim/Camera.swift) | Request permission, configure capture, observe the session, apply mirroring, and release resources. |

### Capture decisions

Each opening creates a new capture session for the default camera. Request 1920 × 1080 when supported. Keep UI work on the main actor and serialize capture setup, start, and stop so a quick reopen waits for the previous stop. Ignore late permission and setup results after dismissal.

On dismissal, hide the panel, remove observers, and detach the preview layer immediately. Stop capture on the camera queue, remove the inputs, and clear the layer’s session on the main thread. Hardware shutdown can finish after the window disappears.

Earlier local measurements showed roughly 1.4 seconds from opening to the first queued frame on repeat cold starts. Reusing the input made little difference. Quick reopens could be faster while the camera was still powered. Keep the input lifetime tied to the preview. Leave out `malloc_zone_pressure_relief()`, which reported zero reclaimed bytes in five local trials. These measurements describe one Mac and serve only as context.

## Verification

The [automated checks](AGENTS.md#automated-checks) cover geometry, pin state, saved preferences, session cleanup without starting capture, and the assembled app. Use the following checklist for behavior that needs a desktop or a real camera.

### Manual acceptance checklist

- [ ] Launch the app bundle with fresh preferences. Confirm that only the menu bar icon appears and the camera stays idle until the first click.
- [ ] In the signed app in Applications, enable Launch at Login, approve it if prompted, and check the menu against System Settings. Sign in again and confirm that only the menu bar icon appears. Disable the option and verify it stays off across logins.
- [ ] Open the preview with a side Dock. Check the initial size, physical center, top gap, and single loading symbol. Check Reduce Motion on macOS 15 or later.
- [ ] Allow camera access. Confirm a live, undistorted center crop and 1080p capture on a supported camera. Move the pointer in and out, toggle mirroring, and verify the button and tooltip follow the image.
- [ ] Drag beyond the panel, resize from edges and corners, then quit and relaunch. Check the saved frame and mirror preference. Disconnect a secondary display or change resolution and verify the preview stays reachable.
- [ ] From 400 × 300 pt, drag the bottom handle down 20 pt, release, then drag it back up 20 pt. Repeat and verify the top center stays fixed and the original size returns each time. Check the minimum size and the limits near both sides and the bottom of the screen.
- [ ] Pin the preview and click another app. Verify live video continues and only the dimmed pin remains visible. Move, resize, and mirror the pinned preview. Unpin it and confirm the next outside click closes it.
- [ ] Close a pinned preview with the menu bar icon and with focused Esc. Confirm capture stops and each new preview opens unpinned.
- [ ] Switch Spaces and return. Confirm the preview remains open. Check dismissal separately with an outside click, focused Esc, and the menu bar icon.
- [ ] Close during startup and reopen rapidly. Confirm the old session does not replace the new preview. With no other camera client, confirm the camera indicator turns off after the final close.
- [ ] Check denial, restriction, and camera disconnection when available. Verify the appropriate English message and confirm the panel can still close.
- [ ] Check display sleep, user session deactivation, and the right-click menu. Each should dismiss the preview and stop capture even when pinned.

For performance comparisons, use the same camera, resolution, and window size. Separate first opens, cold reopens, and warm reopens. Measure from the window presentation request to the first queued frame. Compare physical memory footprint during preview and at the same interval after closing. Keep raw logs and CSV files under `.build/`.
