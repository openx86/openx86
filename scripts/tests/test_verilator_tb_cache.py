#!/usr/bin/env python3
"""Exercise the shared Verilator runner's cache without compiling a design."""

import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
RUNNER = ROOT / "scripts/sim_tb_verilator.sh"


class VerilatorCacheTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="openx86-cache-test-")
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.tb = self.root / "cache_probe_tb.sv"
        self.tb.write_text("module cache_probe_tb; endmodule\n", encoding="utf-8")
        self.build_log = self.root / "builds.log"
        mock = self.root / "verilator"
        mock.write_text("""#!/bin/sh
if [ "$1" = "--version" ]; then
  echo "mock verilator ${MOCK_VERSION:-1}"
  exit 0
fi
echo build >> "$MOCK_BUILD_LOG"
if [ "${MOCK_FAIL:-0}" = 1 ]; then exit 1; fi
while [ "$#" -gt 0 ]; do
  case "$1" in
    -Mdir) dir=$2; shift 2 ;;
    --top-module) top=$2; shift 2 ;;
    *) shift ;;
  esac
done
sleep 1
printf '#!/bin/sh\\necho PASS\\n' > "$dir/V$top"
chmod +x "$dir/V$top"
""", encoding="utf-8")
        mock.chmod(0o755)
        self.env = os.environ.copy()
        self.env.update({"PATH": f"{self.root}:{self.env['PATH']}",
                         "VERILATOR_TB_CACHE_DIR": str(self.root / "cache"),
                         "MOCK_BUILD_LOG": str(self.build_log)})
        self.env.pop("VERILATOR_TB_BUILD_ARGS", None)

    def run_tb(self, *args, env=None, check=True):
        return subprocess.run([str(RUNNER), "--tb", str(self.tb), *args], cwd=ROOT,
                              env=env or self.env, text=True, capture_output=True, check=check)

    def builds(self):
        return len(self.build_log.read_text().splitlines()) if self.build_log.exists() else 0

    def test_reuse_invalidation_and_force(self):
        self.assertIn("cache: miss", self.run_tb().stdout)
        self.assertIn("cache: hit", self.run_tb("--", "+VALUE=2").stdout)
        self.assertEqual(self.builds(), 1)
        self.tb.write_text("module cache_probe_tb; // changed\nendmodule\n", encoding="utf-8")
        self.assertIn("cache: miss", self.run_tb().stdout)
        header = self.root / "extra.svh"
        header.write_text("// header\n", encoding="utf-8")
        self.assertIn("cache: miss", self.run_tb().stdout)
        header.unlink()
        self.assertIn("cache: hit", self.run_tb().stdout)
        self.assertIn("cache: miss", self.run_tb("--top", "other_top").stdout)
        changed_version = dict(self.env, MOCK_VERSION="2")
        self.assertIn("cache: miss", self.run_tb(env=changed_version).stdout)
        self.assertIn("cache: miss", self.run_tb("--rebuild").stdout)
        custom_args = dict(self.env, VERILATOR_TB_BUILD_ARGS="-DTEST")
        self.assertIn("cache: disabled", self.run_tb(env=custom_args).stdout)

    def test_concurrent_failure_and_corruption(self):
        command = [str(RUNNER), "--tb", str(self.tb)]
        first = subprocess.Popen(command, cwd=ROOT, env=self.env, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
        second = subprocess.Popen(command, cwd=ROOT, env=self.env, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
        outputs = [process.communicate(timeout=120) for process in (first, second)]
        self.assertEqual((first.returncode, second.returncode), (0, 0), outputs)
        self.assertEqual(self.builds(), 1)
        self.assertIn("cache: hit", outputs[0][0] + outputs[1][0])
        failed = self.run_tb("--rebuild", env=dict(self.env, MOCK_FAIL="1"), check=False)
        self.assertNotEqual(failed.returncode, 0)
        self.assertIn("cache: hit", self.run_tb().stdout)
        binary = next((self.root / "cache").glob("*/sim"))
        binary.write_text("corrupted", encoding="utf-8")
        self.assertIn("cache: miss", self.run_tb().stdout)


if __name__ == "__main__":
    unittest.main()
