Canvas improvements and eraser fixes

Summary
- Implemented pointer-level input handling to start strokes immediately on touch.
- Added smoothing via midpoint quadratic Bezier curves to reduce choppy lines.
- Enabled single-tap "dot" rendering (taps now create a dot stroke).
- Fixed eraser so it now removes strokes continuously while dragging (not only on tap).
- Replaced eraser UI icon with a more conventional eraser/backspace icon.

Details
- Input handling
  - Replaced `GestureDetector` pan handlers with a `Listener` around the canvas area.
  - Handlers:
    - `onPointerDown` — starts a new stroke immediately with the first point.
    - `onPointerMove` — appends points during drawing; when eraser is active, calls `_eraserRemoveStrokes(local)` continuously.
    - `onPointerUp` — finalizes the current stroke (including single-point taps).

- Smoothing
  - Function `_buildSmoothPath(List<Offset> points)` builds a Path using quadratic Bezier curves between midpoints of consecutive points.
  - All stroke styles (solid/dashed/dotted) now render using the smoothed path.

- Eraser
  - `_eraserRemoveStrokes(Offset position)` removes strokes whose points are within the eraser radius.
  - `onPointerMove` now calls `_eraserRemoveStrokes` when `_isEraser` is true, enabling continuous erasing while dragging.

Notes / Next steps
- Consider adding velocity-based sampling or adaptive smoothing for richer stroke fidelity.
- Consider adding a toggle for eraser size and soft/hard erase modes.
- Consider replacing the icon with a custom asset for a more familiar "rubber eraser" image.

Files changed
- `lib/views/journal/journal_canvas_page.dart`: pointer handlers, smoothing, eraser behavior, eraser icon

Test checklist
- Tap to place a dot in several places; each tap should create a separate dot.
- Touch and drag lightly; strokes should start immediately and be smooth.
- Activate eraser and drag across strokes; they should be removed continuously.

If you'd like, I can implement velocity-based smoothing next; say "yes" to proceed.