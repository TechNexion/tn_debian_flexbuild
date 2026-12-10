# Copyright 2025-2026 NXP
#
# SPDX-License-Identifier: BSD-3-Clause

# The Optional Executable Image (OEI) is an optional plugin loaded and executed by
# Cortex-M processor ROM on many NXP i.MX processors. The Cortex-M is the boot core,
# runs the boot ROM which loads the OEI, and then branches to the OEI. The OEI then
# configures some aspects of the hardware such as DDR config, init TCM ECC, etc.
# There could be multiple OEI images in the boot container. After execution of OEI,
# the processor returns to ROM execution.



# Both EDM variants use the same OEI board; keep their DDR firmware types distinct.
EDM_IMX95_OEI_BOARD = edm-imx95
EDM_IMX95_LPDDR_TYPE = $(if $(filter y,$(CONFIG_EDM_IMX95_LPDDR4X)),lpddr4x,lpddr5)

OEI_PARA := $(if $(filter y,$(CONFIG_BOARD_EDM_IMX95)),$(EDM_IMX95_OEI_BOARD),$(if $(filter y,$(CONFIG_SOC_IMX95_15X15)),mx95lp4x-15,mx95lp5))
imx_oei:
	@$(call download_repo,imx_oei,bsp)
	$(call patch_apply,imx_oei,bsp)
	$(call fbprint_b,"imx_oei")
	[ -d "$(BSPDIR)/imx_oei/boards/$(OEI_PARA)" ] || { echo "Missing OEI board $(OEI_PARA); update the imx_oei source to a revision supporting this board"; exit 1; }
	export PATH=/usr/arm-gnu-toolchain-14.2.rel1-x86_64-arm-none-eabi/bin:$(PATH)
	$(MAKE) board=$(OEI_PARA) oei=ddr -C $(BSPDIR)/imx_oei $(if $(CONFIG_BOARD_EDM_IMX95),really-clean,clean) $(LOG_MUTE)
	$(MAKE) board=$(OEI_PARA) oei=ddr DEBUG=1 -C $(BSPDIR)/imx_oei \
		$(if $(DDR_CONFIG),DDR_CONFIG=$(DDR_CONFIG)) OEI_CROSS_COMPILE=arm-none-eabi- r=B0 $(LOG_MUTE)
	$(call fbprint_d,"imx_oei")
