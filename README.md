deep-field views of tiled universes

# Curved Spaces Deep Tiling

A modified version of [Curved Spaces](https://www.geometrygames.org/CurvedSpaces/) by Jeff Weeks (2022 source), a program that shows the view from inside a closed three-dimensional space. This version tiles hyperbolic spaces out to larger distances and adds a field of view down to 0.1 degree, a tiling limited to a cone around the line of sight, fog with a chosen attenuation length, inverse-square dimming, coloring by redshift, a brightness control and a light background. Version 4 adds settings and a view kept for each space, commands to restore defaults, a choice of spaces on the panel, an elliptical galaxy, and a progress window with the time left, from which long computations can be stopped. Version 5 adds a galaxy cluster, several kinds of objects shown at once, several objects in each tile, and a deeper tiling around the view, built in the background while the view is still. Version 6 adds a deep tiling beyond the full tiling that narrows with distance, a starting view and new defaults for the spaces of the Space tab, objects at tile centers, face centers and vertices, each with its own kind and size, the light-travel distance h = d with controls for full brightness and the redshift color range, a Window menu with panels placed beside the main window, and video recording. Version 6.0.1 adds point sources and quasars, a luminosity for each placement's objects, a limit on "Draw out to" that follows the field of view, right-angle marks on vertex figures, a legend in the view (also in images and movies), a Simple form of the panel and a two-column view of all tabs, the memory each build needs in the Tiling tab's menus, and a Deep Tiling folder holding the Space tab's spaces. Version 6.1 builds tilings on all of the processor's cores, with the same tiles in the same order, and adds a fill for each row of objects (some tiles shown, at random or evenly, changing with distance if wished) with numbers per tile that can vary, up to eight rows of objects several per tile, variety among each row's objects (orientation, brightness from a log-normal or Schechter law, size, color), irregular galaxies from 24 Hubble and Webb images, stars with Hubble's and Webb's diffraction spikes, a field of view down to 0.01 degree, and a Deep Field window that shows Hubble and Webb deep fields at the main view's scale for comparison. Version 6.2 adds a Distance law menu (de Sitter's law, his law for elliptical space, the Hubble law or none, and de Sitter's two laws again with a second luminosity distance), a de Sitter view that shows a hyperbolic space as de Sitter's static universe (objects keep their proper size and are spread evenly through the proper volume) and a spherical space as his elliptical space out to its horizon, a checkbox that lets images fade to nothing beyond the redshift color range, with a note on Olbers' paradox, and tests of the new code, which are in the repository and run on GitHub at every push. Version 6.2.1 gives the program its own icon, a part of the Hubble Ultra Deep Field, so that it can be told apart from Weeks' program in the Dock. Version 6.2.2 adds to the Deep Field window any image file opened at the main view's scale, cutouts of any place on the sky from the sky maps of CDS (the Strasbourg astronomical Data Center), marks on the objects whose redshifts NED (the NASA/IPAC Extragalactic Database) gives, sliders that bring out the faint parts of a field, blinking with a sky map, a viewer mode that zooms on its own, and Roman's deep field of the galaxy cluster Abell 3128; it offers the fields for download in four sets, goes on with a broken download from where it stopped, and can show another icon in the Dock (Window > Program Icon).

- `04 Curved Spaces/Read Me - Deep Tiling.txt` describes the controls, the tests and every change.
- `04 Curved Spaces/deep-tiling-v6.2.2.patch` shows the changes line by line, relative to Weeks' 2022 source.
- `04 Curved Spaces/Tests - de Sitter view` holds the tests of versions 6.2 to 6.2.2, with a Read Me of their own. GitHub runs them at every push.
- A build for macOS 11 or later on Apple silicon is attached to the [latest release](https://github.com/tommymiller81-netizen/curved-spaces-deep-tiling/releases/latest).

## Running on a Mac

1. Download a zip file attached to the [latest release](https://github.com/tommymiller81-netizen/curved-spaces-deep-tiling/releases/latest) and unzip it.
2. Open `Curved Spaces Deep Tiling`. The first time, macOS refuses, because the program is not notarized by Apple. Close the warning, and do not move the program to the Trash.
3. Choose Apple menu > System Settings, click Privacy & Security, and scroll down to Security. Click "Open Anyway", confirm, and enter your password. macOS offers this for about an hour after step 2.

After that the program opens like any other.

The release offers two zip files. The one whose name ends in `.program.only.zip` holds the program alone (about 17 MB). It downloads the Deep Field window's images that you choose, one at a time or in sets, from Window > Deep Field Downloads..., which shows each one's size and how long it would take. The other zip file holds the program with the window's 11 images (about 838 MB).

Instead of steps 2 and 3, this command in Terminal removes the mark that macOS puts on a downloaded file:

    xattr -dr com.apple.quarantine "<folder>/Curved Spaces Deep Tiling.app"

A program built from the source, as below, opens without these steps on the Mac that built it.

## Building on a Mac

    cd "04 Curved Spaces"
    bash build-mac.sh

This needs only clang, from Apple's Command Line Tools or Xcode, and makes `04 Curved Spaces/Build (without Xcode)/Curved Spaces Deep Tiling.app`.

The Deep Field window's images (851 MB) are not in the repository. `build-mac.sh` copies them into the program from a folder named `Deep Fields` beside `04 Curved Spaces`, or from the folder named by `DEEP_FIELDS_DIR`; without them, the program downloads each field from NASA (Window > Deep Field Downloads...). The larger zip file of the release holds them. `make-release-files.sh` makes both zip files of a release, with and without the images, from such a build.

## License

Curved Spaces is © 2022 Jeff Weeks and is distributed under the GNU General Public License, version 2 or later (`LICENSE`, `04 Curved Spaces/TermsOfUse.txt`). This modified version is distributed under the same license.

## Citation

Each version is archived on Zenodo. https://doi.org/10.5281/zenodo.24637027 resolves to the latest version; version 6.2 is https://doi.org/10.5281/zenodo.25012932, version 6.1 is https://doi.org/10.5281/zenodo.24801673 and version 3.0.0 is https://doi.org/10.5281/zenodo.24637028. See also `CITATION.cff`.
