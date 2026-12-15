"""Phase 06 FileOps regression: no access to production data."""
import importlib.util
import json
import os
from pathlib import Path
import tempfile
import unittest
import zipfile

MODULE = Path(__file__).resolve().parents[1] / "runtime" / "remote-growth-stable" / "FILEOPS_ENGINE" / "fileops_engine.py"

class BackupRegression(unittest.TestCase):
    def test_internal_backup_does_not_grant_public_archive_write(self):
        with tempfile.TemporaryDirectory(prefix="otak-phase06-") as td:
            root = Path(td)
            fixture = root / "fixture"
            runtime = root / "runtime"
            fixture.mkdir()
            runtime.mkdir()
            (fixture / "a.txt").write_text("phase06 synthetic", encoding="utf-8")
            vars = {
                "REMOTE_GROWTH_ROOT": str(runtime),
                "REMOTE_GROWTH_BACKUP_ROOT": str(runtime / "backups"),
                "REMOTE_GROWTH_ALLOWED_ROOTS_JSON": json.dumps([str(fixture)]),
                "REMOTE_GROWTH_PROTECTED_ROOTS_JSON": json.dumps([str(runtime)]),
            }
            old = {k: os.environ.get(k) for k in vars}
            try:
                os.environ.update(vars)
                spec = importlib.util.spec_from_file_location("fileops_regression", MODULE)
                engine = importlib.util.module_from_spec(spec)
                spec.loader.exec_module(engine)
                self.assertEqual(engine.ALLOWED_ROOTS, [fixture])
                with self.assertRaises(engine.EngineError):
                    engine.archive_create([str(fixture / "a.txt")], str(runtime / "forbidden.zip"))
                a = engine.workspace_backup(str(fixture), "regression")
                b = engine.workspace_backup(str(fixture), "regression")
                self.assertNotEqual(a["backup"]["output"], b["backup"]["output"])
                self.assertTrue(Path(a["manifest_file"]).is_file())
                with zipfile.ZipFile(a["backup"]["output"]) as z:
                    self.assertIsNone(z.testzip())
                    self.assertEqual(z.read("fixture/a.txt"), b"phase06 synthetic")
                with self.assertRaises(engine.EngineError):
                    engine.hash_manifest(str(runtime), True, 10)
            finally:
                for key, value in old.items():
                    if value is None:
                        os.environ.pop(key, None)
                    else:
                        os.environ[key] = value

if __name__ == "__main__":
    unittest.main()
