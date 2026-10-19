# FovManager

MATLAB app for registering cranial implants, injection spots and imaging fields of view (and RoIs) in atlas coordinates, on a map of the dorsal surface of the cortex.

Fields of view are placed in bregma-relative millimeters, so the same recording can be read against more than one atlas. The bundled atlases are the Paxinos dorsal cortical surface map, the Allen Mouse CCF and the Waxholm SD rat, selected from the Atlas menu and switchable while the app is running.

## Requirements

- MATLAB R2022b or newer
- Image Processing Toolbox
- [ui-mechanics-matlab](https://github.com/ehennestad/ui-mechanics-matlab)

## Getting started

Add `src/fovmanager` to the MATLAB path, then open the app:

```matlab
app = fovmanager.App();
```

To plot a map without the app, for a figure:

```matlab
fovmanager.App.showMap(Atlas="allen", ShowLabels=true)
```

## Relation to NANSEN

FovManager began as one of the apps in [NANSEN](https://github.com/VervaekeLab/NANSEN) and was extracted into this repository as a standalone toolbox. NANSEN continues to ship it as a dependency of the two-photon module, so the app is still available from a NANSEN installation; this repository is where it is developed.

## Tests

```matlab
runtests("tests")
```

The tests need ui-mechanics-matlab on the path ahead of any other `uim` namespace.
