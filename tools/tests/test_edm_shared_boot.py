"""Exercise boot packaging using real shared DTB files and isolated fixtures."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]


class SharedEdmBootTests(unittest.TestCase):
    def package(self, machine, dtb_machine):
        with tempfile.TemporaryDirectory(prefix="edm-boot-") as tmp:
            base = Path(tmp)
            out = base / "out"
            artifacts = out / "linux/kernel/arm64/IMX"
            artifacts.mkdir(parents=True)
            kernel = base / "kernel"
            kernel.mkdir()
            (kernel / "Makefile").write_text("VERSION = 6\nPATCHLEVEL = 12\nSUBLEVEL = 49\n")
            config = base / "kernel-output/test/include/config"
            config.mkdir(parents=True)
            (config / "kernel.release").write_text("6.12.49\n")
            for name in ["Image", "config-6.12.49", "vmlinuz-6.12.49",
                         dtb_machine + "-evm.dtb", dtb_machine + "-evm-camera.dtbo"]:
                (artifacts / name).write_text(name)
            (out / "boot").mkdir()
            (out / "boot" / (machine + "_boot.scr")).write_text("boot-script")
            env = dict(os.environ, FBDIR=str(ROOT), FBOUTDIR=str(out),
                       SOCFAMILY="IMX", MACHINE=machine,
                       CONFIG_BOARD_TECHNEXION="y", KERNEL_PATH=str(kernel),
                       KERNEL_OUTPUT_PATH=str(base / "kernel-output"),
                       KERNEL_BRANCH="test", DISTRIB_VERSION="lsdk2606")
            # Skip compression only; all artifact copying and naming execute for real.
            script = 'source "$FBDIR/tools/create_bootpartition"\ntar() { :; }\ngenerate_bootpartition_tarball\n'
            result = subprocess.run(["bash", "-e", "-c", script], env=env,
                                    text=True, capture_output=True)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            dest = out / "images" / ("boot_IMX_arm64_" + machine + "_lts_6.12.49")
            self.assertEqual((dest / (dtb_machine + "-evm.dtb")).read_text(), dtb_machine + "-evm.dtb")
            self.assertTrue((dest / (dtb_machine + "-evm-camera.dtbo")).is_file())
            self.assertEqual((dest / "boot.scr").read_text(), "boot-script")

    def test_lpddr4x_uses_shared_edm_dtbs(self):
        self.package("imx95-edm-r", "imx95-edm")

    def test_lpddr5_unchanged(self):
        self.package("imx95-edm", "imx95-edm")

    def test_unrelated_board_unchanged(self):
        self.package("imx93-pico", "imx93-pico")


if __name__ == "__main__":
    unittest.main()
