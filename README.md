# Curved Spaces Deep Tiling

A modified version of [Curved Spaces](https://www.geometrygames.org/CurvedSpaces/) by Jeff Weeks (2022 source), a program that shows the view from inside a closed three-dimensional space. This version tiles hyperbolic spaces out to larger distances and adds a field of view down to 0.1 degree, a tiling limited to a cone around the line of sight, fog with a chosen attenuation length, inverse-square dimming, coloring by redshift, a brightness control and a light background. Version 4 adds settings and a view kept for each space, commands to restore defaults, a choice of spaces on the panel, an elliptical galaxy, and a progress window with the time left, from which long computations can be stopped. Version 5 adds a galaxy cluster, several kinds of objects shown at once, several objects in each tile, and a deeper tiling around the view, built in the background while the view is still. Version 6 adds a deep tiling beyond the full tiling that narrows with distance, a starting view and new defaults for the spaces of the Space tab, objects at tile centers, face centers and vertices, each with its own kind and size, the light-travel distance h = d with controls for full brightness and the redshift color range, a Window menu with panels placed beside the main window, and video recording. Version 6.0.1 adds point sources and quasars, a luminosity for each placement's objects, a limit on "Draw out to" that follows the field of view, right-angle marks on vertex figures, a legend in the view (also in images and movies), a Simple form of the panel and a two-column view of all tabs, the memory each build needs in the Tiling tab's menus, and a Deep Tiling folder holding the Space tab's spaces.

- `04 Curved Spaces/Read Me - Deep Tiling.txt` describes the controls, the tests and every change.
- `04 Curved Spaces/deep-tiling-v6.0.1.patch` shows the changes line by line, relative to Weeks' 2022 source.
- A build for macOS 11 or later on Apple silicon is attached to the release.

## Building on a Mac

    cd "04 Curved Spaces"
    bash build-mac.sh

This needs only clang, from Apple's Command Line Tools or Xcode, and makes `04 Curved Spaces/Build (without Xcode)/Curved Spaces Deep Tiling.app`.

## License

Curved Spaces is © 2022 Jeff Weeks and is distributed under the GNU General Public License, version 2 or later (`LICENSE`, `04 Curved Spaces/TermsOfUse.txt`). This modified version is distributed under the same license.

## Citation

Each version is archived on Zenodo. https://doi.org/10.5281/zenodo.24637027 resolves to the latest version; version 3.0.0 is https://doi.org/10.5281/zenodo.24637028. See also `CITATION.cff`.
