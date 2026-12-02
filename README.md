## FlexBuild Overview
---------------------
FlexBuild is an easy-to-use, lightweight build tool for compiling and deploying Debian-based 
Linux systems on NXP platforms.

It provides a streamlined workflow to build complete Debian systems, including the Linux kernel, 
BSP components, and various userspace applications (graphics, multimedia, networking, security, 
AI/ML, etc.). FlexBuild simplifies the entire build process with efficient CI/CD integration.

With the included flex-installer utility, you can easily deploy the built Debian system to 
target storage devices (SD/eMMC card or USB/SATA disk) on NXP boards or host machines.


## Host system requirement
- Ubuntu LTS host (22.04, 24.04) with docker installed.


## Supported platforms
----------------------
- __iMX platform__:  
imx8mmevk, imx8mpevk, imx8mpfrdm, imx8qmmek, imx91evk, imx91frdm, imx91sfrdm, imx93evk,
imx93frdm, imx95-15x15-frdm, imx95-15x15-evk, imx95-19x19-frdm-pro, imx95-19x19-evk

- __TechNexion platform__:
imx8mm-edm-g, imx8mm-pico, imx8mp-edm-g, imx8mp-axon, imx91-edm, imx91-axon,
imx91-pico, imx93-edm, imx93-axon, imx93-pico, imx95-edm, imx95-edm-r

- __Layerscape platform__:  
ls1028ardb, ls1043ardb, ls1046ardb, lx2160ardb


## Flexbuild Usage
------------------

Build all images in 3 steps:
```
$ cd flexbuild
$ make docker                                    # Step 1: Create or attach to Docker build container
$ make menuconfig (or make <machine>_defconfig)  # Step 2: Select target machine and applications (if needed)
$ make all                                       # Step 3: Build all required images (bootloader + kernel  + rootfs)
```

Most used examples with separate command:
```
$ make bsp             # Generate BSP composite firmware (primarily for Layerscape platforms)
$ make flash.bin       # Generate flash.bin composite firmware (for iMX platforms)
$ make atf             # Compile ARM Trusted Firmware (ATF) image for SD boot
$ make boot            # Generate boot partition tarball (kernel, DTB, distro boot script)
$ make linux           # Compile Linux kernel
$ make uboot           # Compile U-Boot bootloader

$ make apps            # Compile NXP-specific components with runtime dependencies
$ make merge-apps      # Merge compiled NXP components into rootfs
$ make rfs             # Generate Debian-based root filesystem
$ make packrfs         # Pack and compress rootfs as rootfs_<distro_version>_debian_<machine>_arm64.tar.zst

$ make clean-bsp       # Clean BSP components (U-Boot/ATF/firmware)
$ make clean-linux     # Clean Linux kernel build artifacts
$ make clean-apps      # Clean NXP application components
$ make clean-rfs       # Clean Debian root filesystem

$ make docker          # Create or attach to Docker build container
$ make list            # List all supported machines
$ make help            # Display detailed help information
```

## More info
------------
Please refer to [NXP Debian Linux SDK Distribution](https://www.nxp.com/nxpdebian) for more information.

The detailed user guide is available at [Debian Linux SDK User's Guide](https://www.nxp.com/docs/en/user-guide/UG10155.pdf).


## TechNexion v26.06 build

The TechNexion integration is ported from `tn_v25.12_6.12.49_2.2.0_next`
(`f2ccae1` through `53d55e0`, inclusive) to the v26.06 Kconfig build system.
Select a TechNexion board inside the build container:

```sh
make imx8mp-edm-g_defconfig
make all
make wic
```

Board selection enables `configs/technexion.yml`, the TechNexion kernel configuration,
and the board services and wireless components. The SDK configuration retains v26.06
package versions and uses Linux `3cc4c1c7c920e`, U-Boot `4fdf1e1`, and the reference
OEI revision. TechNexion Linux/U-Boot patches are selected from `patch/technexion/`.
Use a fresh source/output directory when changing between NXP and TechNexion SDK
configurations; downloaded and patched component sources are shared between boards.

Outputs are under `build_lsdk2606/images/`: `<machine>-sd-flash.bin`,
`boot_IMX_arm64_<machine>_lts_<kernel-version>.tar.zst`, and
`rootfs_lsdk2606_debian_<machine>.tar.zst`. Boot scripts use the v26.06 default
root partition 2 and preserve an explicit U-Boot `devpart_root` override.

After building the server image, `make container` generates a minimal runtime rootfs
and merges the compiled applications into it. It uses a separate
`rootfs_lsdk2606_debian_container_<machine>` directory, so compilation keeps using
the server sysroot. The `ROOTFS_CONTAINER` menuconfig option adds this packaging
step to `make all`.

The QCA firmware and VIT model GitLab repositories require access through the build
container's Git credentials. No access tokens are embedded in the build recipes.

Full cross-compilation and boot tests on hardware are still required to validate
the resulting BSP and application patches.

The v26.06 patch adaptation omits the old GStreamer `drop_frames` fix because that
code is absent in the selected source. NNStreamer camera patches are rebased onto
`062ebd1` while retaining its libcamera backend; the GoPoint model URL uses the
6.12.49 asset release, and the mwifiex debug patch is rebased without fuzz.

The 125 source commits are replayed individually in their original order, with
their original commit messages preserved. Empty commits correspond to changes
already covered by v26.06 or
obsolete interfaces; they are retained so every source commit has a counterpart.

### Debian base rootfs cache

Normal server and container rootfs builds cache successful mmdebstrap output in
`build_<version>/rfs-cache/`, before TechNexion package installation, post-configuration,
or hardware libraries are added. Each machine receives an independent extracted
copy; apps, kernel modules and final rootfs images remain machine-specific.
Server/container variants, bootstrap script contents (including suite and architecture),
package lists, mirror settings, SDK version and Debian archive keyring identify the
cache. Identical inputs can share a base even across SoCs. SSH host keys are excluded
from the archive and regenerated on restore; machine IDs are cleared for first boot.

Existing rootfs directories with `etc/buildinfo` are still reused unchanged and are
never imported into this cache. The first new rootfs must complete mmdebstrap before
another machine can benefit. Explicit base (`RFS_BASE`) and gradual installations
currently retain their original uncached path. Downloads and apps are not cached by
this feature. Switch machines with `make <machine>_defconfig` before `bld all -m
<machine>` as before; this does not enable concurrent multi-machine builds.

```sh
# Remove only the current machine's rootfs and images; retain the shared base.
make clean-rfs
make rfs

# Refresh Debian packages from the repositories for the current machine.
make clean-rfs-cache
make clean-rfs
make rfs

# Bypass cache reads and writes (an existing completed rootfs still skips creation).
make rfs RFS_CACHE=0
# Equivalent when using the wrapper:
RFS_CACHE=0 bld rfs -m imx95-edm
```

Repository updates alone do not invalidate an existing archive; use the refresh
sequence above when newer Debian packages are required. Re-run `make all` before
`make wic` after recreating a machine rootfs. Cache archives are uncompressed to
reduce CPU overhead and require additional disk space. Cache creation/restoration
and explicit cache cleanup share a lock, and failed builds never publish an archive.
`make distclean` also removes these caches; do not clean during an active build.

### EDM i.MX95 memory variants

`imx95-edm` selects LPDDR5; `imx95-edm-r` selects LPDDR4X.
Both use OEI board `edm-imx95`, `edm-imx95_defconfig`, the same kernel
configuration, and the `imx95-edm` DTB and overlays. Boot packaging keeps
variant-specific output names while copying these shared device trees.
Select the machine with `make imx95-edm-r_defconfig`, then run
`bld all -m imx95-edm-r` and `bld wic -m imx95-edm-r`.
The OEI source and DDR training configuration must support the selected memory;
a successful build does not replace LPDDR4X boot validation. The two machines
have separate output filenames and rootfs/apps directories; the software
configuration is shared, and the pristine Debian base is reused automatically
when its cache inputs match.
