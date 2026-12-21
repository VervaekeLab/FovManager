# FovManager

[![Run tests](https://github.com/VervaekeLab/FovManager/actions/workflows/test-code.yml/badge.svg?branch=main)](https://github.com/VervaekeLab/FovManager/actions/workflows/test-code.yml)

MATLAB app for registering cranial implants, injection spots and imaging fields of view (and RoIs) in atlas coordinates, on a map of the dorsal surface of the cortex.

Positions are coordinates in millimeters on the map of the selected atlas. The bundled atlases are the Paxinos dorsal cortical surface map, the Allen Mouse CCF and the Waxholm SD rat. The origin of the Paxinos and Allen maps is bregma. The origin of the Waxholm rat map is a placeholder, not a verified bregma position: `fovmanager.utility.atlas.buildWaxholmDorsalMap` puts the midline at the center of the atlas volume and AP = 0 near the centroid of the cortex.

The atlas is selected from the Atlas menu and can be changed while the app is running. `App.switchAtlas` redraws the map and leaves the placed objects at their coordinates; it does not convert coordinates between atlases. The info text of a field of view (`FoV.getInfoText`) gives the region at the center of the field of view in the selected atlas.

## Requirements

- MATLAB, tested with R2026a and R2026b; R2022b is the first release with `dictionary`, which `fovmanager.brainglobe.AtlasViewer` uses, and with `arguments (Output)` blocks, which `tests/TestDependencyBoundary.m` uses.
- Image Processing Toolbox
- [ui-mechanics-matlab](https://github.com/ehennestad/ui-mechanics-matlab)

## Getting started

Add `src/fovmanager` of this repository and `src/uim` of ui-mechanics-matlab to the MATLAB path, then open the app:

```matlab
app = fovmanager.App();
```

If NANSEN is also on the path, both folders have to come before NANSEN's folders. NANSEN's `code/graphics` holds an older package that is also named `uim`, and `fovmanager.App()` raises an error in `App.addToolbar` when that package comes first. NANSEN's `code/apps` holds an older `fovmanager` package, and `fovmanager.App` resolves to that copy when `code/apps` comes first.

To plot a map without the app, for a figure:

```matlab
fovmanager.App.showMap()
```

## Session data

Sessions and RoIs are loaded through a data loader, and this repository does not contain one. Set it with `fovmanager.fileio.setDataLoader` before using the menu items "Create FoV from session", "Add Session to FoV" and "Show Rois":

```matlab
fovmanager.fileio.setDataLoader(@loadSessionData)
```

The loader is called as `data = loadSessionData(sessionID, dataNames)`, where `sessionID` is a string scalar and `dataNames` is a string array, and must return a struct with one field for each name in `dataNames`. The app requests the names `fovImage`, `roiArray`, `fovDepth` and `fovSize`. `setDataLoader` stores the loader for the current MATLAB session only. Until it has been called, `fovmanager.fileio.getdata` raises the error `fovmanager:fileio:DataLoaderNotConfigured`.

## Relation to NANSEN

FovManager was first developed as one of the apps in [NANSEN](https://github.com/VervaekeLab/NANSEN), and this repository is where it is developed. NANSEN contains its own, older copy of the app in `code/apps/+fovmanager` and does not list this repository as a dependency, so a NANSEN installation runs that copy. The copy has no `fovmanager.atlas` or `fovmanager.brainglobe` package and no Atlas menu.

## Tests

Run the tests with the root folder of the repository as the current folder, because `"tests"` is a folder name relative to the current folder:

```matlab
runtests("tests")
```

The test classes add `src/fovmanager` to the path themselves. `src/uim` of ui-mechanics-matlab has to be on the path, because the map objects that the tests create call functions of `uim.utility`.

`tools/tasks/testToolbox.m` downloads the repositories listed in `requirements.txt`, adds their `src` folders to the path and runs the tests. It requires [MatBox](https://github.com/ehennestad/MatBox). The GitHub workflow `.github/workflows/test-code.yml` runs it for each pull request to `main` and each push to `main`, except when only Markdown files in the root folder or files in `.github` change.
