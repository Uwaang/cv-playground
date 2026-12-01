# v1.0.1 changes

- The home entry now calls the feature **OpenCV Playground**, reflecting its
  filters, features, geometry, optical flow, stereo and local YOLO operations.
- Material 3 semantic text styles now use the platform's sans-serif font
  instead of the former ClashDisplay heading/title font, throughout the app.
- Tap the **Original** or **processed result** image to open a full-screen,
  dark-backed viewer with pinch-to-zoom, panning and a fit/reset action.
  The source and result buffers remain local; no uploads are involved.

## Obtainium update verification

Publish a signed `v1.0.1` tag on a reviewed, CI-passing main commit via
the Android Release workflow. On a phone with `v1.0.0` installed, refresh
Obtainium's `Uwaang/cv-playground` source, choose the update, and verify
that Android updates the existing package without uninstalling it.
Ensure any in-app settings/data are still present afterward. This last
device verification must be done by a person; GitHub CI alone cannot prove it.
