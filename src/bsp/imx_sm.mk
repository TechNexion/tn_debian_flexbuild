# Copyright 2025-2026 NXP
#
# SPDX-License-Identifier: BSD-3-Clause
# 
# The System Manager (SM) is an application that runs on a Cortex-M processor on many NXP i.MX processors.
# The Cortex-M is the boot core, runs the boot ROM which loads the SM (and other boot code),
# and then branches to the SM. The SM then configures some aspects of the hardware such as isolation
# mechanisms and then starts other cores in the system. After starting these cores, it enters a service
# mode where it provides access to clocking, power, sensor, and pin control via a client RPC API based
# on ARM's System Control and Management Interface (SCMI). To facilitate isolation between cores,
# the SM partitions the SoC into logical machines (LM) which have statically configurable access rights
# to both hardware and RPC API calls.

IMX_SM_CONFIG := $(if $(or $(filter y,$(CONFIG_BOARD_EDM_IMX95)),$(filter edge-ai-imx95 edge-ai-imx95-r,$(MACHINE))),edm-imx95,mx95evk)

imx_sm:
	@$(call download_repo,imx_sm,bsp)
	$(call patch_apply,imx_sm,bsp)
	$(call fbprint_b,"imx_sm")
	export PATH=/usr/arm-gnu-toolchain-14.2.rel1-x86_64-arm-none-eabi/bin:$(PATH)
	$(MAKE) V=1 SM_CROSS_COMPILE=arm-none-eabi- config=$(IMX_SM_CONFIG) -C $(BSPDIR)/imx_sm clean $(LOG_MUTE)
	$(MAKE) V=1 SM_CROSS_COMPILE=arm-none-eabi- config=$(IMX_SM_CONFIG) M=2 -C $(BSPDIR)/imx_sm $(LOG_MUTE)
	$(call fbprint_d,"imx_sm")
