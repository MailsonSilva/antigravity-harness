"""Testes de integracao do bridge antigravity-harness <-> upstream/harness2."""

from __future__ import annotations

import json
import sys
import tempfile
import unittest
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
if str(REPO_ROOT) not in sys.path:
    sys.path.insert(0, str(REPO_ROOT))

from bridge import harness2_bridge as hb  # noqa: E402
from harness2.core import context as h2_context  # noqa: E402
from harness2.core import library as h2_library  # noqa: E402
from harness2.core import tree as h2_tree  # noqa: E402
from harness2.substrate import opencode as h2_opencode  # noqa: E402


class TestHarness2Bridge(unittest.TestCase):
    def test_validate_flutter_and_web_on_both_surfaces(self) -> None:
        expected = {
            ("flutter", "opencode"): {"skills": 28, "sub_agents": 10, "scripts": 1},
            ("flutter", "codex"): {"skills": 28, "sub_agents": 10, "scripts": 1, "hooks": 1},
            ("react-native", "opencode"): {"skills": 9, "sub_agents": 10, "scripts": 1},
            ("react-native", "codex"): {"skills": 9, "sub_agents": 10, "scripts": 1, "hooks": 1},
            ("web-sites", "opencode"): {"skills": 7, "sub_agents": 10, "scripts": 1},
            ("web-sites", "codex"): {"skills": 7, "sub_agents": 10, "scripts": 1, "hooks": 1},
        }
        for (profile, surface), counts in expected.items():
            with self.subTest(profile=profile, surface=surface):
                report = hb.validate_tree(profile, surface, jinja_safe=True)
                self.assertTrue(report["ok"])
                self.assertLessEqual(report["always_on_chars"], report["always_on_cap"])
                for key, val in counts.items():
                    self.assertEqual(report[key], val)

    def test_export_and_jinja_safety_for_opencode_and_codex(self) -> None:
        with tempfile.TemporaryDirectory(prefix="h2-export-test-") as tmp:
            tmp_path = Path(tmp)
            for profile in ("flutter", "react-native", "web-sites"):
                oc_dir = tmp_path / profile / "opencode"
                res_oc = hb.export_tree(profile, "opencode", oc_dir, jinja_safe=True)
                self.assertTrue(res_oc["ok"])
                composed = h2_opencode.compose_prompt(oc_dir)
                h2_opencode.assert_jinja_safe(composed)

                cx_dir = tmp_path / profile / "codex"
                res_cx = hb.export_tree(profile, "codex", cx_dir, jinja_safe=True)
                self.assertTrue(res_cx["ok"])
                hooks_path = cx_dir / ".codex" / "hooks.json"
                self.assertTrue(hooks_path.is_file())
                hooks_doc = json.loads(hooks_path.read_text(encoding="utf-8"))
                self.assertIn("Stop", hooks_doc["hooks"])

    def test_record_experience_and_anti_leakage_guard(self) -> None:
        with tempfile.TemporaryDirectory(prefix="h2-lib-test-") as tmp:
            lib_root = Path(tmp) / "experience"
            rc = hb.main(
                [
                    "record-experience",
                    "--library-root",
                    str(lib_root),
                    "--domain",
                    "flutter",
                    "--task-id",
                    "TASK-99",
                    "--profile",
                    "flutter",
                    "--surface",
                    "opencode",
                    "--cue",
                    "When a widget uses hardcoded hex colors",
                    "--lesson",
                    "Replace Color(0x...) with context.tokens or Theme.of(context).",
                    "--evidence",
                    "Verify script flagged line 1 before edit and returned zero hits after edit.",
                ]
            )
            self.assertEqual(rc, 0)
            index_md = lib_root / "flutter" / "INDEX.md"
            exp_md = lib_root / "flutter" / "harnesses" / "TASK-99" / "EXPERIENCE.md"
            self.assertTrue(index_md.is_file())
            self.assertTrue(exp_md.is_file())
            self.assertIn("TASK-99", index_md.read_text(encoding="utf-8"))
            self.assertIn("When a widget uses hardcoded hex colors", exp_md.read_text(encoding="utf-8"))

            surface, tree, _ = hb.build_tree("flutter", "opencode", jinja_safe=True)
            lib = h2_library.Library(lib_root, "flutter", surface)
            with self.assertRaises(ValueError):
                lib.add(
                    "TASK-LEAK",
                    tree,
                    why='leaked grader payload: "pass_rate": 1.0',
                    experience={
                        "cue": "leak test",
                        "lesson": "must fail",
                        "evidence": "deterministic_eval_result",
                    },
                )
            h2_context.assert_tree_has_no_grader_verdicts(tree)

    def test_read_tree_posix_keys(self) -> None:
        with tempfile.TemporaryDirectory(prefix="h2-read-test-") as tmp:
            out = Path(tmp) / "tree"
            hb.export_tree("web-sites", "opencode", out, jinja_safe=True)
            surface = hb.get_surface("opencode")
            loaded = hb.read_tree_posix(surface, out)
            self.assertTrue(loaded)
            for rel in loaded:
                self.assertNotIn("\\", rel)
            self.assertIn("scripts/verify_harness.py", loaded)
            self.assertEqual(h2_tree.validate(surface, loaded, allow_subagents=True)["skills"], 7)

    def test_run_demo_end_to_end_parallel(self) -> None:
        with tempfile.TemporaryDirectory(prefix="h2-demo-test-") as tmp:
            out_dir = Path(tmp) / "demo"
            rc = hb.main(
                [
                    "run-demo",
                    "--profile",
                    "flutter",
                    "--output",
                    str(out_dir),
                    "--k",
                    "1",
                    "--mode",
                    "parallel",
                ]
            )
            self.assertEqual(rc, 0)
            demo_json = json.loads((out_dir / "demo.json").read_text(encoding="utf-8"))
            self.assertEqual(demo_json["done"], 1)
            self.assertEqual(demo_json["failed"], 0)
            exp_files = list((out_dir / "library").rglob("EXPERIENCE.md"))
            idx_files = list((out_dir / "library").rglob("INDEX.md"))
            self.assertGreaterEqual(len(exp_files), 1)
            self.assertGreaterEqual(len(idx_files), 1)
            self.assertIn("Color(0x...)", exp_files[0].read_text(encoding="utf-8"))


if __name__ == "__main__":
    unittest.main()
