# hn-mr-ct-registration

Aligns MRI scans (T2, DWI and DCE) to the radiotherapy planning CT, for head and neck cancer.

Lars Svensen, Oslo University Hospital and University of Oslo, Norway.

## What it does

The T2 is used as the link between the MRI scans and the CT. Three registrations are made:

1. DWI to T2
2. DCE to T2
3. T2 to CT

Each registration has two steps: first rigid (shift and rotate), then B-spline (small local bends).

After that, any map or outline can be moved to the CT. DWI and DCE data go via the T2.

## What you need

- MATLAB (no toolboxes needed). Works on Mac, Linux and Windows.
- elastix 5 (we used 5.2.0). See below.
- Images saved as `.mhd` files (MetaImage).

## Install elastix

elastix is a free registration program. MATLAB runs it in the background.

1. Download elastix for your computer: [github.com/SuperElastix/elastix/releases](https://github.com/SuperElastix/elastix/releases)
2. Unzip it, for example to `/usr/local/elastix-5` (Mac) or `C:\elastix` (Windows).
3. In MATLAB, tell the code where it is:
   ```matlab
   setenv('ELASTIX_DIR', '/usr/local/elastix-5/bin')
   ```
4. Check that it works:
   ```matlab
   system(fullfile(getenv('ELASTIX_DIR'), 'elastix') + " --version")
   ```

Mac only: if the Mac blocks elastix, run this once in Terminal:
```
xattr -dr com.apple.quarantine /usr/local/elastix-5
```

## Prepare your images first

The code does not fix or crop images. Prepare these for each patient:

| Image | What to prepare |
|---|---|
| CT | The planning CT, cut to the neck region. Values in HU + 1024 (no negative numbers). |
| T2 | One 3D T2 image, cut to the neck region. |
| DWI | One 3D DWI image (for example b0), cut to the neck region. |
| DCE | One 3D DCE image (one time frame), cut to the neck region. Optional. |

**How much to cut:** keep the slices around the tumour with a margin. Ours were about 10–15 cm from head to foot. Keep the full image width. Removing the shoulders and the top of the head helps the registration focus on the neck.

**Image headers:** the position and pixel size in each file must be correct. elastix uses them to place the images.

**Outlines:** must be 0/1 images on the same grid as the image they were drawn on.

## How to use

```matlab
addpath('matlab')
setenv('ELASTIX_DIR', '/usr/local/elastix-5/bin')

% Step 1: register (once per patient, about 5 minutes)
T = register_mr_to_ct('CT.mhd', 'T2.mhd', 'DWI.mhd', 'DCE.mhd', 'out');

% Step 2: move maps and outlines to the CT (a few seconds each)
map_to_ct(T, 'ADC.mhd',     'DWI', 'out/ADC_on_CT');
map_to_ct(T, 'Ktrans.mhd',  'DCE', 'out/Ktrans_on_CT');
map_to_ct(T, 'DWI_ROI.mhd', 'DWI', 'out/ROI_on_CT', 'Mask', true);
```

- `register_mr_to_ct` finds how the images line up. It saves this as transform files.
- `map_to_ct` uses those files to move an image to the CT. The result is `result.mhd` in the folder you give.
- Use `'Mask', true` for outlines, so they stay 0/1.
- You only register once. New maps or new outlines can be moved later without registering again.

## Settings

The settings are in the three files in `parameters/`.

| | rigid.txt | bspline.txt | bspline_dwi.txt |
|---|---|---|---|
| Used for | all three, step 1 | DCE and CT, step 2 | DWI, step 2 |
| Movement | shift and rotate | local bends, 15 mm grid | local bends, 15 mm grid |
| Similarity measure | mutual information | mutual information | mutual information |
| Stiffness (bending penalty) | – | 10 | 50 |
| Iterations | 500 | 500 | 1200 |

The DWI step is stiffer because DWI images are noisy and slightly distorted.


## Licence and citation

Free to use (MIT licence, see `LICENSE`). If you use it, please cite this repository and elastix:

- Klein S, et al. elastix: a toolbox for intensity-based medical image registration. IEEE Trans Med Imaging 2010;29:196-205.
- Shamonin DP, et al. Fast parallel image registration on CPU and GPU for diagnostic classification of Alzheimer's disease. Front Neuroinform 2014;7:50.
