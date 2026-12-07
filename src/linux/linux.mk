#
# Copyright 2017-2023,2026 NXP
#
# SPDX-License-Identifier: BSD-3-Clause



# Kernel host tools must use host libraries, not the application sysroot.
KERNEL_HOST_PKG_CONFIG = env -u PKG_CONFIG_SYSROOT_DIR -u PKG_CONFIG_PATH -u PKG_CONFIG_LIBDIR pkg-config

dl-kernel dl-linux:
	@$(call download_repo,linux,linux)
	$(call patch_apply,linux,linux)
	$(call fbprint_b,"linux at $(or $(repo_linux_ver),$(DEFAULT_REPO_TAG))")
	# Include source identity and config contents, but preserve menuconfig changes
	# while these inputs remain unchanged.
	config_id=$$({ cat "$(KERNEL_PATH)/.flexbuild-source-id"; \
	    printf '%s\n' "$(KERNEL_CFG) $(CONFIG_LINUX_EXTRA_CONFIG)"; \
	    for cfg in $(KERNEL_CFG) $(CONFIG_LINUX_EXTRA_CONFIG); do \
	        if [ -f "$(FBDIR)/configs/linux/$$cfg" ]; then cat "$(FBDIR)/configs/linux/$$cfg"; \
	        elif [ -f "$(KERNEL_PATH)/arch/arm64/configs/$$cfg" ]; then cat "$(KERNEL_PATH)/arch/arm64/configs/$$cfg"; fi; \
	    done; } | sha256sum | cut -d' ' -f1)
	if [ -d "$(KOUTDIR)" ] && [ "$$(cat "$(KOUTDIR)/.flexbuild-config-id" 2>/dev/null)" != "$$config_id" ]; then
	    echo "[INFO] Kernel inputs changed; resetting kernel build output"
	    rm -rf "$(KOUTDIR)"
	fi
	mkdir -p $(KOUTDIR)/tmp
	if [ -f "$(FBDIR)/configs/linux/$(CONFIG_LINUX_EXTRA_CONFIG)" ]; then \
		cp -f "$(FBDIR)/configs/linux/$(CONFIG_LINUX_EXTRA_CONFIG)" $(KERNEL_PATH)/arch/arm64/configs/
	fi
	$(call fbprint_n,"Total Config List = $(KERNEL_CFG) $(CONFIG_LINUX_EXTRA_CONFIG)")
	if [ ! -f $(KOUTDIR)/.config ]; then \
	    $(MAKE) HOSTPKG_CONFIG="$(KERNEL_HOST_PKG_CONFIG)" $(KERNEL_CFG) $(CONFIG_LINUX_EXTRA_CONFIG) -C $(KERNEL_PATH) O=$(KOUTDIR) 1>/dev/null 2>&1
	fi
	printf '%s\n' "$$config_id" > "$(KOUTDIR)/.flexbuild-config-id"
	$(call FB_OUT,kernel source: $(PKGDIR)/linux/linux)


kernel-menuconfig linux-menuconfig:
	@$(MAKE) HOSTPKG_CONFIG="$(KERNEL_HOST_PKG_CONFIG)" dl-kernel
	$(MAKE) HOSTPKG_CONFIG="$(KERNEL_HOST_PKG_CONFIG)" menuconfig -C $(KERNEL_PATH) O=$(KOUTDIR)
	$(call FB_OUT,The kernel configuration is complete. Please run 'make linux' to compile the kernel)

linux $(KERNEL_IMAGE):
	@$(MAKE) HOSTPKG_CONFIG="$(KERNEL_HOST_PKG_CONFIG)" dl-kernel
	mkdir -p $(KTGT_DIR)
	[ ! -e $(FBOUTDIR)/linux/kernel ] && ln -sf linux $(FBOUTDIR)/linux/kernel || true
	$(MAKE) HOSTPKG_CONFIG="$(KERNEL_HOST_PKG_CONFIG)" all -C $(KERNEL_PATH) O=$(KOUTDIR) $(LOG_MUTE)
	$(MAKE) HOSTPKG_CONFIG="$(KERNEL_HOST_PKG_CONFIG)" zinstall INSTALL_PATH=$(KTGT_DIR) -C $(KERNEL_PATH) O=$(KOUTDIR) $(LOG_MUTE)
	cp -f $(KOUTDIR)/arch/arm64/boot/Image* $(KTGT_DIR)
	\
	$(MAKE) HOSTPKG_CONFIG="$(KERNEL_HOST_PKG_CONFIG)" modules -C $(KERNEL_PATH) O=$(KOUTDIR) $(LOG_MUTE)
	$(MAKE) HOSTPKG_CONFIG="$(KERNEL_HOST_PKG_CONFIG)" modules_install INSTALL_MOD_PATH=$(DESTDIR) -C $(KERNEL_PATH) O=$(KOUTDIR) $(LOG_MUTE)
	krelease=$$(cat "$(KOUTDIR)/include/config/kernel.release" 2>/dev/null)
	rm -rf $(DESTDIR)/lib/modules/"$$krelease"/build
	cp -f $(KOUTDIR)/arch/arm64/boot/dts/freescale/$(DTBSTR) $(KTGT_DIR)
	if [ "$(CONFIG_BOARD_TECHNEXION)" = y ]; then
		cp -f $(KOUTDIR)/arch/arm64/boot/dts/freescale/overlays/*imx*.dtbo $(KTGT_DIR)
	fi
	$(call fbprint_d,"linux at $(or $(repo_linux_ver),$(DEFAULT_REPO_TAG)) in $(KTGT_DIR)")

linux-headers $(KHEADER_FILE): $(KERNEL_IMAGE)
	@$(call download_repo,linux,linux)
	 mkdir -p $(DESTDIR)/usr
	 $(MAKE) HOSTPKG_CONFIG="$(KERNEL_HOST_PKG_CONFIG)" headers_install INSTALL_HDR_PATH=$(DESTDIR)/usr -C $(KERNEL_PATH) O=$(KOUTDIR) $(LOG_MUTE)
	 $(call fbprint_d,"linux-headers")

# ------------------------------
# Build Debian kernel packages
# ------------------------------
linux-deb: linux
	@$(call fbprint_b,linux debian packages)
	mkdebian_file=$(PKGDIR)/linux/linux/scripts/package/mkdebian
	if [ -f $$mkdebian_file ]; then \
		sed -i '/^ libssl-dev:native,/ s/, libssl-dev.*/,/' $$mkdebian_file; \
	fi
	$(MAKE) HOSTPKG_CONFIG="$(KERNEL_HOST_PKG_CONFIG)" bindeb-pkg -C $(KERNEL_PATH) O=$(KOUTDIR) $(LOG_MUTE)
	mkdir -p $(FBOUTDIR)/images
	cp -f $(KERNEL_OUTPUT_PATH)/*.deb $(FBOUTDIR)/images/
	$(call fbprint_d,"linux-deb in: $(FBOUTDIR)/images")
