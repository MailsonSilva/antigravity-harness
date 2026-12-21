#!/usr/bin/env python3
"""Bridge oficial entre antigravity-harness e google-research/harness2 (upstream/harness2).

Subcomandos:
    validate           Valida arvore c1..c8 de flutter/web-sites/all em opencode/codex/both.
    export             Exporta arvore validada para diretorio alvo via harness2.core.tree.write_tree.
    record-experience  Registra licao estruturada via harness2.core.library.Library.
    run-demo           Executa recursao real Propose-Probe-Compose (harness2.core.schedule.run_domain).
"""

from __future__ import annotations

import argparse
import json
import os
import re
import sys
import threading
import types
from pathlib import Path
from typing import Any

REPO_ROOT = Path(__file__).resolve().parent.parent
UPSTREAM_ROOT = REPO_ROOT / "upstream" / "harness2"

if not UPSTREAM_ROOT.is_dir():
    raise RuntimeError(
        f"Submodule upstream/harness2 nao encontrado em {UPSTREAM_ROOT}. "
        "Execute: git submodule update --init upstream/harness2"
    )

if str(UPSTREAM_ROOT) not in sys.path:
    sys.path.insert(0, str(UPSTREAM_ROOT))


def _install_windows_fcntl_shim() -> None:
    """Registra shim minimo de fcntl (flock) no Windows sem alterar upstream/harness2."""
    if sys.platform != "win32":
        return
    try:
        import fcntl  # type: ignore  # noqa: F401
        return
    except ImportError:
        pass

    import msvcrt

    mod = types.ModuleType("fcntl")
    mod.LOCK_SH = 1  # type: ignore[attr-defined]
    mod.LOCK_EX = 2  # type: ignore[attr-defined]
    mod.LOCK_NB = 4  # type: ignore[attr-defined]
    mod.LOCK_UN = 8  # type: ignore[attr-defined]

    _locks_guard = threading.Lock()
    _path_locks: dict[str, threading.Lock] = {}

    def _get_lock(key: str) -> threading.Lock:
        with _locks_guard:
            lock = _path_locks.get(key)
            if lock is None:
                lock = threading.Lock()
                _path_locks[key] = lock
            return lock

    def _flock(file_obj: Any, op: int) -> None:
        fd = file_obj.fileno() if hasattr(file_obj, "fileno") else int(file_obj)
        name = getattr(file_obj, "name", None)
        key = os.path.abspath(str(name)) if name else f"fd:{fd}"
        tlock = _get_lock(key)
        is_unlock = bool(op & mod.LOCK_UN)
        is_nb = bool(op & mod.LOCK_NB)

        if is_unlock:
            try:
                if hasattr(file_obj, "seek"):
                    file_obj.seek(0)
                msvcrt.locking(fd, msvcrt.LK_UNLCK, 1)
            except OSError:
                pass
            finally:
                if tlock.locked():
                    try:
                        tlock.release()
                    except RuntimeError:
                        pass
            return

        acquired = tlock.acquire(blocking=not is_nb)
        if not acquired:
            raise BlockingIOError(f"Nao foi possivel obter lock para {key}")
        try:
            if hasattr(file_obj, "seek"):
                file_obj.seek(0)
            mode = msvcrt.LK_NBLCK if is_nb else msvcrt.LK_LOCK
            msvcrt.locking(fd, mode, 1)
        except OSError:
            tlock.release()
            raise

    mod.flock = _flock  # type: ignore[attr-defined]
    sys.modules["fcntl"] = mod


_install_windows_fcntl_shim()

from harness2 import config as h2_config  # noqa: E402
from harness2.core import context as h2_context  # noqa: E402
from harness2.core import library as h2_library  # noqa: E402
from harness2.core import tree as h2_tree  # noqa: E402
from harness2.core.proposer import Proposer, Reply  # noqa: E402
from harness2.core.schedule import mode_token, run_domain  # noqa: E402
from harness2.core.spec import BenchPrompts, BenchSpec, ChannelSpec  # noqa: E402
from harness2.substrate import codex as h2_codex  # noqa: E402
from harness2.substrate import opencode as h2_opencode  # noqa: E402


def _install_windows_read_tree_shim() -> None:
    """Normaliza separadores POSIX em harness2.core.tree.read_tree no Windows.

    No upstream, `str(p.relative_to(d))` gera '\\' no Windows, impedindo que stubs
    como `scripts/README.md` sejam ignorados e fazendo o estagio cair em fallback.
    """
    if sys.platform != "win32":
        return

    def _read_tree_posix(
        surface: h2_tree.SurfaceSpec,
        d: Path | str,
        *,
        rejected: list[str] | None = None,
    ) -> h2_tree.Tree:
        root = Path(d)
        out: h2_tree.Tree = {}
        if not root.is_dir():
            return out
        stubs = {h2_tree.normalize_rel(rel) for rel, _ in surface.stubs}
        for p in sorted(root.rglob("*")):
            if not p.is_file() or "__pycache__" in p.parts:
                continue
            rel = p.relative_to(root).as_posix()
            if rel in stubs:
                continue
            if not h2_tree.is_allowed(surface, rel):
                if rejected is not None:
                    rejected.append(rel)
                continue
            out[rel] = p.read_text(encoding="utf-8", errors="replace")
        return out

    h2_tree.read_tree = _read_tree_posix  # type: ignore[assignment]


_install_windows_read_tree_shim()

PROFILE_ALIASES = {
    "flutter": "flutter",
    "mobile": "flutter",
    "react-native": "react-native",
    "rn": "react-native",
    "expo": "react-native",
    "web": "web-sites",
    "web-sites": "web-sites",
}

EXPECTED_SKILL_COUNTS = {
    "flutter": 28,  # 4 core + 24 flutter
    "react-native": 9,  # 4 core + 5 react-native
    "web-sites": 7,  # 4 core + 3 web-sites
}

_JINJA_TOKENS = (
    ("{{", "{ {"),
    ("}}", "} }"),
    ("{%", "{ %"),
    ("%}", "% }"),
    ("{#", "{ #"),
    ("#}", "# }"),
)


def resolve_profile_name(profile: str) -> str:
    key = profile.strip().lower()
    if key not in PROFILE_ALIASES:
        raise ValueError(f"Perfil invalido: {profile!r}. Use: flutter, react-native, web-sites.")
    return PROFILE_ALIASES[key]


def resolve_profiles(profile: str) -> list[str]:
    if profile.strip().lower() == "all":
        return ["flutter", "react-native", "web-sites"]
    return [resolve_profile_name(profile)]


def get_surface(surface_name: str) -> h2_tree.SurfaceSpec:
    key = surface_name.strip().lower()
    if key == "opencode":
        return h2_opencode.OPENCODE_SURFACE
    if key == "codex":
        return h2_codex.CODEX_SURFACE
    raise ValueError(f"Superficie invalida: {surface_name!r}. Use: opencode, codex.")


def resolve_surfaces(surface: str) -> list[str]:
    if surface.strip().lower() == "both":
        return ["opencode", "codex"]
    get_surface(surface)
    return [surface.strip().lower()]


def sanitize_jinja(text: str) -> str:
    """Neutraliza delimitadores Jinja para compatibilidade com assert_jinja_safe."""
    out = text
    for old, new in _JINJA_TOKENS:
        out = out.replace(old, new)
    return out


def read_tree_posix(surface: h2_tree.SurfaceSpec, directory: Path | str) -> h2_tree.Tree:
    """Le uma arvore via upstream garantindo chaves POSIX ('/') tambem no Windows."""
    raw = h2_tree.read_tree(surface, directory)
    return {h2_tree.normalize_rel(k): v for k, v in raw.items()}


def parse_profile_yaml(yaml_path: Path) -> dict[str, Any]:
    """Parser leve em Python puro para profiles/*/profile.yaml (zero deps externas)."""
    result: dict[str, Any] = {
        "name": "",
        "aliases": [],
        "display_name": "",
        "gemini_file": "",
        "mcps_default": [],
        "mcps_optional": [],
        "skills": [],
    }
    section = ""
    sub_section = ""
    for raw_line in yaml_path.read_text(encoding="utf-8").splitlines():
        line = re.sub(r"\s+#.*$", "", raw_line)
        if not line.strip():
            continue
        top = re.match(r"^([a-zA-Z0-9_]+):\s*(.*)$", line)
        if top:
            key, val = top.group(1), top.group(2).strip().strip('"').strip("'")
            section = key
            sub_section = ""
            if key in ("name", "display_name", "gemini_file") and val:
                result[key] = val
            continue
        sub = re.match(r"^\s{2}([a-zA-Z0-9_]+):\s*(.*)$", line)
        if sub:
            sub_key, sub_val = sub.group(1), sub.group(2).strip()
            sub_section = sub_key
            if sub_val == "[]":
                continue
        item_m = re.match(r"^\s+-\s+(.+)$", line)
        if item_m:
            item = item_m.group(1).strip().strip('"').strip("'")
            if section == "aliases":
                result["aliases"].append(item)
            elif section == "skills":
                result["skills"].append(item)
            elif section == "mcps" and sub_section == "default":
                result["mcps_default"].append(item)
            elif section == "mcps" and sub_section == "optional":
                result["mcps_optional"].append(item)
    return result


def extract_description(skill_md: str) -> str:
    head = skill_md[:600]
    m = re.search(r"^description:\s*(.+)$", head, re.M)
    if not m:
        return "workflow tecnico aplicavel"
    desc = m.group(1).strip().strip('"').strip("'").rstrip(".")
    return re.sub(r"\s+", " ", desc)


def shorten(text: str, limit: int) -> str:
    text = re.sub(r"\s+", " ", text).strip()
    if len(text) <= limit:
        return text
    cut = text[: max(1, limit - 3)].rsplit(" ", 1)[0].rstrip(",;:")
    return cut + "..."


def _build_tool_guidance(profile_meta: dict[str, Any]) -> str:
    default_mcps = ", ".join(f"`{m}`" for m in profile_meta["mcps_default"]) or "nenhum"
    opt_mcps = ", ".join(f"`{m}`" for m in profile_meta["mcps_optional"]) or "nenhum"
    return (
        "# Tool Guidance (Harness² c4)\n\n"
        f"- MCPs padrao (`default`): {default_mcps}.\n"
        f"- MCPs opcionais (`opt-in`): {opt_mcps}.\n"
        "- Validacao estrutural leve: `python3 scripts/verify_harness.py`.\n"
        "- Quality Gate no projeto consumidor: `.agents/scripts/verify.ps1` (Windows) "
        "ou `.agents/scripts/verify.sh` (Linux/macOS).\n"
        "- Nunca declare testes verdes sem execucao real da ferramenta.\n"
    )


def _load_skills(profile_name: str, profile_meta: dict[str, Any]) -> list[tuple[str, str]]:
    skills: dict[str, str] = {}
    core_skills_dir = REPO_ROOT / "core" / "skills"
    if core_skills_dir.is_dir():
        for skill_dir in sorted(p for p in core_skills_dir.iterdir() if p.is_dir()):
            skill_md = skill_dir / "SKILL.md"
            if skill_md.is_file():
                skills[skill_dir.name] = skill_md.read_text(encoding="utf-8")

    profile_skills_dir = REPO_ROOT / "profiles" / profile_name / "skills"
    for skill_name in profile_meta["skills"]:
        skill_md = profile_skills_dir / skill_name / "SKILL.md"
        if not skill_md.is_file():
            raise FileNotFoundError(f"Skill declarada em profile.yaml nao encontrada: {skill_md}")
        skills[skill_name] = skill_md.read_text(encoding="utf-8")

    return sorted(skills.items(), key=lambda kv: kv[0])


def _load_subagents() -> list[tuple[str, str]]:
    subagents: list[tuple[str, str]] = []
    sub_dir = REPO_ROOT / "core" / "sub_agents"
    if sub_dir.is_dir():
        for agent_dir in sorted(p for p in sub_dir.iterdir() if p.is_dir()):
            agent_md = agent_dir / "AGENT.md"
            if agent_md.is_file():
                subagents.append((agent_dir.name, agent_md.read_text(encoding="utf-8")))
    return subagents


def _build_codex_agents_md(
    profile_name: str,
    profile_meta: dict[str, Any],
    skills: list[tuple[str, str]],
) -> str:
    if profile_name == "flutter":
        stack_block = (
            "## Stack & Guardrails (Flutter / Dart 3)\n"
            "- Clean Architecture: `presentation/` -> `domain/` (puro) <- `data/`.\n"
            "- 4 estados de UI obrigatorios: Loading, Empty, Error, Success.\n"
            "- Tokens apenas via `Theme.of(context)` / `context.tokens`; zero cor hardcoded fora do tema.\n"
            "- Quality Gate: `verify.ps1` / `verify.sh` (`dart format`, `dart analyze`, `flutter test -j 1`).\n"
        )
    elif profile_name == "react-native":
        stack_block = (
            "## Stack & Guardrails (React Native / Expo / TypeScript)\n"
            "- Feature-first com Expo Router (`src/app/` fino, regras em `src/features/`), `strict: true` e Zod.\n"
            "- Estado: TanStack Query (server) + Zustand (client) + SecureStore/MMKV/expo-sqlite.\n"
            "- 4 estados de UI obrigatorios com NativeWind + tokens e `FlashList`/`FlatList`.\n"
            "- Quality Gate: `npx tsc --noEmit`, `npm run lint` e `npm test -- --ci --watchAll=false`.\n"
        )
    else:
        stack_block = (
            "## Stack & Guardrails (Web / Next.js / Tailwind)\n"
            "- Mobile-first, acessibilidade semantica, SEO tecnico e Core Web Vitals.\n"
            "- Componentes coesos com design tokens; zero estilos duplicados.\n"
            "- Quality Gate: `npm run lint` e `npm run build` com exit code 0.\n"
        )

    default_mcps = ", ".join(profile_meta["mcps_default"]) or "nenhum"
    header = (
        f"# Antigravity Harness — {profile_meta['display_name']} (Codex)\n\n"
        "## Core Protocol\n"
        "- Idioma: pt-BR, direto e tecnico.\n"
        "- Stop Gate: antes de criar/editar arquivos, apresente plano e peca aprovacao explicita.\n"
        "- Fluxo: SDD (Micro-Spec) -> Tasks em `_specs/board.json` -> TDD (`RED -> GREEN`) -> QA Independente (`review` -> `done`).\n"
        "- Subagentes: `architect-carbon`, `orchestrator-argon`, `worker-hydrogen`, `qa-independent` (somente leitura no SO real).\n"
        "- Memoria: `.agents/PROJECT_BRAIN.md` e `.agents/experience/INDEX.md`.\n"
        f"- MCPs default: {default_mcps}. Script c7: `python3 scripts/verify_harness.py`.\n\n"
        f"{stack_block}\n"
        "## Skill Triggers (read .agents/skills/<name>/SKILL.md)\n"
    )

    # Ajusta limite de descricao dinamicamente para manter sempre <= 7.900 chars.
    for desc_limit in (110, 80, 55, 35, 0):
        lines = []
        for name, content in skills:
            if desc_limit == 0:
                lines.append(f"- `{name}`")
            else:
                desc = shorten(extract_description(content), desc_limit)
                lines.append(f"- `{name}`: {desc}")
        candidate = header + "\n".join(lines) + "\n"
        if len(candidate) <= 7900:
            return candidate

    return candidate


def _sanitize_skill_frontmatter(content: str) -> str:
    if len(content) <= 600:
        return sanitize_jinja(content)
    return sanitize_jinja(content[:600]) + content[600:]


def build_tree(
    profile_name: str,
    surface_name: str,
    *,
    project_brain_path: Path | None = None,
    jinja_safe: bool = False,
) -> tuple[h2_tree.SurfaceSpec, h2_tree.Tree, dict[str, Any]]:
    profile = resolve_profile_name(profile_name)
    surface = get_surface(surface_name)
    profile_dir = REPO_ROOT / "profiles" / profile
    profile_meta = parse_profile_yaml(profile_dir / "profile.yaml")

    skills = _load_skills(profile, profile_meta)
    subagents = _load_subagents()
    verify_script_path = REPO_ROOT / "bridge" / "scripts" / "verify_harness.py"
    verify_script = verify_script_path.read_text(encoding="utf-8")

    tree: h2_tree.Tree = {}

    if surface.name == "opencode":
        base_md = (REPO_ROOT / "core" / "GEMINI.base.md").read_text(encoding="utf-8").strip()
        profile_md = (profile_dir / profile_meta["gemini_file"]).read_text(encoding="utf-8").strip()
        brain_src = project_brain_path or (REPO_ROOT / "core" / "templates" / "PROJECT_BRAIN.md")
        brain_md = brain_src.read_text(encoding="utf-8").strip()
        tool_md = _build_tool_guidance(profile_meta).strip()

        trigger_lines = [
            f"- When {shorten(extract_description(content), 95)}, load the `{name}` skill."
            for name, content in skills
        ]
        guardrails_md = (
            f"{profile_md}\n\n"
            "## Skill Triggers (Harness²)\n"
            + "\n".join(trigger_lines)
            + "\n"
        )

        # Fallback defensivo caso novas skills elevem o texto acima do cap de 24k.
        total_len = len(base_md) + len(guardrails_md) + len(brain_md) + len(tool_md) + 6
        if total_len > surface.always_on_max:
            compact_triggers = [f"- Load `{name}` when relevant." for name, _ in skills]
            guardrails_md = (
                f"{profile_md}\n\n"
                "## Skill Triggers (Harness²)\n"
                + "\n".join(compact_triggers)
                + "\n"
            )

        tree[h2_tree.normalize_rel("systemprompt.md")] = base_md + "\n"
        tree[h2_tree.normalize_rel("guardrails.md")] = guardrails_md
        tree[h2_tree.normalize_rel("LongTermMEMORY.md")] = brain_md + "\n"
        tree[h2_tree.normalize_rel("tool_descriptions/tool_guidance.md")] = tool_md + "\n"
    else:
        agents_md = _build_codex_agents_md(profile, profile_meta, skills)
        tree[h2_tree.normalize_rel("AGENTS.md")] = agents_md
        hooks = {
            "hooks": {
                "Stop": [
                    {
                        "matcher": "*",
                        "hooks": [
                            {
                                "type": "command",
                                "command": "python3 scripts/verify_harness.py --quick",
                            }
                        ],
                    }
                ]
            }
        }
        tree[h2_tree.normalize_rel(".codex/hooks.json")] = json.dumps(hooks, indent=2) + "\n"

    for name, content in skills:
        rel = h2_tree.normalize_rel(f"{surface.skill_dir}/{name}/SKILL.md")
        tree[rel] = _sanitize_skill_frontmatter(content) if jinja_safe else content

    for name, content in subagents:
        rel = h2_tree.normalize_rel(f"sub_agents/{name}/AGENT.md")
        tree[rel] = _sanitize_skill_frontmatter(content) if jinja_safe else content

    tree[h2_tree.normalize_rel("scripts/verify_harness.py")] = verify_script

    if jinja_safe:
        for rel in surface.always_on:
            if rel in tree:
                tree[rel] = sanitize_jinja(tree[rel])

    return surface, tree, profile_meta


def validate_tree(
    profile_name: str,
    surface_name: str,
    *,
    project_brain_path: Path | None = None,
    jinja_safe: bool = False,
) -> dict[str, Any]:
    profile = resolve_profile_name(profile_name)
    surface, tree, _ = build_tree(
        profile, surface_name, project_brain_path=project_brain_path, jinja_safe=jinja_safe
    )
    census = h2_tree.validate(surface, tree, allow_subagents=True)
    h2_context.assert_tree_has_no_grader_verdicts(tree)

    expected_skills = EXPECTED_SKILL_COUNTS.get(profile)
    if expected_skills is not None and census["skills"] != expected_skills:
        raise ValueError(
            f"Paridade de skills falhou para {profile}: esperado {expected_skills}, "
            f"obtido {census['skills']}"
        )

    return {
        "ok": True,
        "profile": profile,
        "surface": surface.name,
        "always_on_cap": surface.always_on_max,
        "jinja_safe": jinja_safe,
        **census,
    }


def export_tree(
    profile_name: str,
    surface_name: str,
    output_dir: Path,
    *,
    project_brain_path: Path | None = None,
    jinja_safe: bool = False,
) -> dict[str, Any]:
    profile = resolve_profile_name(profile_name)
    surface, tree, _ = build_tree(
        profile, surface_name, project_brain_path=project_brain_path, jinja_safe=jinja_safe
    )
    census = h2_tree.validate(surface, tree, allow_subagents=True)
    h2_context.assert_tree_has_no_grader_verdicts(tree)
    dest = h2_tree.write_tree(surface, tree, output_dir, stubs=True)
    return {
        "ok": True,
        "profile": profile,
        "surface": surface.name,
        "output": str(dest),
        **census,
    }


class AntigravityHarnessAdapter:
    """Adapter local (zero credenciais) que exercita o loop real Propose-Probe-Compose."""

    def __init__(self, root: Path, profile_name: str):
        self.root = root.resolve()
        self.profile = resolve_profile_name(profile_name)
        self.substrate = h2_opencode.OpencodeSubstrate()
        channel = ChannelSpec("opencode", "local/deterministic")
        self.spec = BenchSpec(
            name=f"antigravity-{self.profile}",
            runs_root=self.root / "runs",
            install_mode="workspace_config",
            prompts=BenchPrompts(
                work=(
                    f"verify UI guardrail adherence in {self.profile} components "
                    "using scripts/audit_guardrails.py"
                ),
                domain_word="profile",
                deliverable_word="audit report",
            ),
            channels={"proposer": channel, "selector": channel},
            allow_subagents=True,
        )
        self.execution_count = 0

        _, base_tree, _ = build_tree(self.profile, "opencode", jinja_safe=True)
        base_tree[h2_tree.normalize_rel("scripts/audit_guardrails.py")] = (
            "import re\n"
            "import sys\n"
            "from pathlib import Path\n\n"
            "text = Path(sys.argv[1]).read_text(encoding='utf-8')\n"
            "hits = []\n"
            "for i, line in enumerate(text.splitlines(), 1):\n"
            "    if re.search(r'\\bColors\\.(?!transparent\\b)[a-zA-Z0-9_]+', line):\n"
            "        hits.append(f'line {i}: {line.strip()}')\n"
            "print(f'Violations: {len(hits)}')\n"
            "for h in hits:\n"
            "    print(h)\n"
        )
        h2_tree.write_tree(self.substrate.surface(), base_tree, self.base_harness(), stubs=False)

        sample = self.task_files("guardrail-sample-1")
        sample.mkdir(parents=True, exist_ok=True)
        (sample / "sample_widget.dart").write_text(
            "final bg = Color(0xFF123456);\n"
            "final fg = Colors.red;\n"
            "final ok = Colors.transparent;\n",
            encoding="utf-8",
        )

    def tasks(self, split: str = "all") -> list[str]:
        return ["guardrail-sample-1"]

    def domain_of(self, task_id: str) -> str:
        return self.profile

    def task_prompt(self, task_id: str) -> str:
        return (
            "Audit sample_widget.dart for both named Colors constants and literal "
            "Color(0x...) hex values, ignoring Colors.transparent."
        )

    def task_files(self, task_id: str) -> Path:
        return self.root / "sources" / task_id

    def base_harness(self) -> Path:
        return self.root / "base"

    def validate_tree(self, harness: h2_tree.Tree) -> None:
        if "scripts/audit_guardrails.py" not in harness:
            raise ValueError("Harness local requer scripts/audit_guardrails.py")

    def execute(
        self, task_id: str, harness_dir: Path | None, run_id: str, *, timeout: int | None = None
    ) -> Path:
        import subprocess

        self.execution_count += 1
        run_dir = self.root / "executions" / run_id
        run_dir.mkdir(parents=True, exist_ok=True)
        script = (harness_dir or self.base_harness()) / "scripts" / "audit_guardrails.py"
        target = self.task_files(task_id) / "sample_widget.dart"
        proc = subprocess.run(
            [sys.executable, str(script), str(target)],
            capture_output=True,
            text=True,
            check=True,
            timeout=timeout or 15,
            env=h2_config.scrub_env(),
        )
        (run_dir / "report.txt").write_text(proc.stdout, encoding="utf-8")
        (run_dir / "trajectory.md").write_text(
            "[ACTION] Run scripts/audit_guardrails.py on sample_widget.dart\n"
            "[OBSERVATION]\n"
            + proc.stdout,
            encoding="utf-8",
        )
        return run_dir

    def delivered(self, run_dir: Path) -> bool:
        return (run_dir / "report.txt").is_file()

    def trajectory(self, run_dir: Path, *, obs_trunc: int) -> str:
        return (run_dir / "trajectory.md").read_text(encoding="utf-8")

    def deliverable_text(self, run_dir: Path) -> str:
        return (run_dir / "report.txt").read_text(encoding="utf-8")

    def deliverable_files(self, run_dir: Path) -> dict[str, str]:
        return {"report.txt": self.deliverable_text(run_dir)}


class AntigravityDemoProposer(Proposer):
    """Editor deterministico para validar Propose-Probe-Compose sem chamadas de API."""

    _PATCHED_SCRIPT = (
        "import re\n"
        "import sys\n"
        "from pathlib import Path\n\n"
        "text = Path(sys.argv[1]).read_text(encoding='utf-8')\n"
        "hits = []\n"
        "for i, line in enumerate(text.splitlines(), 1):\n"
        "    if re.search(r'\\bColors\\.(?!transparent\\b)[a-zA-Z0-9_]+|\\bColor\\(\\s*0x[0-9a-fA-F]{6,8}\\s*\\)', line):\n"
        "        hits.append(f'line {i}: {line.strip()}')\n"
        "print(f'Violations: {len(hits)}')\n"
        "for h in hits:\n"
        "    print(h)\n"
    )

    def call(self, mission, context_dir, label, **kwargs) -> Reply:
        ctx = Path(context_dir)
        workspace = None
        if label.startswith("select."):
            candidates = sorted((ctx / "candidates").glob("*.md"))
            chosen = next(
                (p.stem for p in candidates if "Violations: 2" in p.read_text(encoding="utf-8")),
                candidates[0].stem,
            )
            text = (
                "<why>The patched detector caught both the literal hex Color and named Colors constant.</why>\n"
                f"```choice\n{chosen}\n```"
            )
        elif label.startswith("experience."):
            cur = (ctx / "harness" / "scripts" / "audit_guardrails.py").read_text(encoding="utf-8")
            base = (ctx / "base_harness" / "scripts" / "audit_guardrails.py").read_text(encoding="utf-8")
            changed = cur != base
            text = (
                "<edits>\ncomponent: scripts/audit_guardrails.py\ncandidates: inv1\n"
                "change: added hex Color(0x...) literal detection alongside named Colors constants\n"
                "observed: the probe report went from 1 violation to 2 violations on the same widget\n"
                f"verdict: {'helped' if changed else 'no observed effect'}\n</edits>\n\n"
            ) + (
                "<experience>\ncue: When auditing Flutter widgets for hardcoded colors\n"
                "lesson: Check both Colors.<name> and Color(0x...) literals while ignoring Colors.transparent.\n"
                "evidence: In the behavioral contrast, adding Color(0x...) detected line 1 alongside line 2.\n"
                "confidence: high\n</experience>"
                if changed
                else "NO_ENTRY"
            )
        else:
            workspace = ctx / "harness"
            script = workspace / "scripts" / "audit_guardrails.py"
            script.write_text(self._PATCHED_SCRIPT, encoding="utf-8")
            text = "<notes>Extend audit_guardrails.py to also catch Color(0x...) hex literals.</notes>"

        reply = Reply(label=label, text=text, ok=True, attempts=1, workspace=workspace)
        self._calls.append(reply)
        return reply


def _cmd_validate(args: argparse.Namespace) -> int:
    results = []
    ok = True
    for profile in resolve_profiles(args.profile):
        for surface in resolve_surfaces(args.surface):
            try:
                results.append(validate_tree(profile, surface, jinja_safe=args.jinja_safe))
            except Exception as exc:
                ok = False
                results.append(
                    {"ok": False, "profile": profile, "surface": surface, "error": str(exc)}
                )
    print(json.dumps(results, ensure_ascii=False, indent=2))
    return 0 if ok else 1


def _cmd_export(args: argparse.Namespace) -> int:
    profiles = resolve_profiles(args.profile)
    out_root = args.output.expanduser().resolve()
    results = []
    for profile in profiles:
        dest = out_root / profile if len(profiles) > 1 else out_root
        results.append(
            export_tree(
                profile,
                args.surface,
                dest,
                project_brain_path=args.project_brain,
                jinja_safe=args.jinja_safe,
            )
        )
    print(json.dumps(results, ensure_ascii=False, indent=2))
    return 0


def _cmd_record_experience(args: argparse.Namespace) -> int:
    surface, tree, _ = build_tree(
        args.profile,
        args.surface,
        project_brain_path=args.project_brain,
        jinja_safe=args.jinja_safe,
    )
    h2_tree.validate(surface, tree, allow_subagents=True)
    lib = h2_library.Library(args.library_root.expanduser().resolve(), args.domain, surface)
    entry_dir = lib.add(
        args.task_id,
        tree,
        why=args.why,
        label=args.label,
        run_id=args.run_id,
        experience={
            "cue": args.cue,
            "lesson": args.lesson,
            "evidence": args.evidence,
            "confidence": args.confidence,
            "edits": args.edits,
        },
    )
    if entry_dir is None:
        raise ValueError("Campos obrigatorios cue, lesson e evidence devem ser nao vazios.")
    print(
        json.dumps(
            {
                "ok": True,
                "entry_dir": str(entry_dir),
                "experience_md": str(entry_dir / "EXPERIENCE.md"),
                "index_md": str(lib.index),
            },
            ensure_ascii=False,
            indent=2,
        )
    )
    return 0


def _cmd_run_demo(args: argparse.Namespace) -> int:
    if args.k < 1:
        raise ValueError("--k deve ser >= 1")
    root = args.output.expanduser().resolve()
    adapter = AntigravityHarnessAdapter(root, args.profile)
    proposer = AntigravityDemoProposer(adapter.spec.channels["proposer"])
    modes = ("agg", "seq") if args.mode == "both" else (mode_token(args.mode),)
    result = run_domain(
        adapter.profile,
        adapter.tasks(),
        args.k,
        adapter=adapter,
        prop=proposer,
        runs_root=adapter.spec.runs_root,
        library_root=root / "library" / f"k{args.k}",
        modes=modes,
    )
    result["execution_count"] = adapter.execution_count
    result["editor_calls"] = len(proposer._calls)
    report_path = root / "demo.json"
    report_path.write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(result, ensure_ascii=False, indent=2))
    return 0 if result["failed"] == 0 else 1


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="command", required=True)

    p_val = sub.add_parser("validate", help="Valida arvore c1..c8 com harness2.core.tree.validate.")
    p_val.add_argument("--profile", default="all", help="flutter | react-native | web-sites | all")
    p_val.add_argument("--surface", default="both", help="opencode | codex | both")
    p_val.add_argument("--jinja-safe", action="store_true")
    p_val.set_defaults(func=_cmd_validate)

    p_exp = sub.add_parser("export", help="Exporta arvore validada para o formato Harness².")
    p_exp.add_argument("--profile", required=True, help="flutter | react-native | web-sites | all")
    p_exp.add_argument("--surface", required=True, choices=("opencode", "codex"))
    p_exp.add_argument("--output", required=True, type=Path)
    p_exp.add_argument("--project-brain", type=Path, default=None)
    p_exp.add_argument("--jinja-safe", action="store_true")
    p_exp.set_defaults(func=_cmd_export)

    p_rec = sub.add_parser("record-experience", help="Registra licao em Experience Library.")
    p_rec.add_argument("--library-root", required=True, type=Path)
    p_rec.add_argument("--domain", required=True)
    p_rec.add_argument("--task-id", required=True)
    p_rec.add_argument("--profile", required=True)
    p_rec.add_argument("--surface", default="opencode", choices=("opencode", "codex"))
    p_rec.add_argument("--cue", required=True)
    p_rec.add_argument("--lesson", required=True)
    p_rec.add_argument("--evidence", required=True)
    p_rec.add_argument("--confidence", default="high")
    p_rec.add_argument("--why", default="")
    p_rec.add_argument("--edits", default="")
    p_rec.add_argument("--label", default="adopted")
    p_rec.add_argument("--run-id", default="")
    p_rec.add_argument("--project-brain", type=Path, default=None)
    p_rec.add_argument("--jinja-safe", action="store_true")
    p_rec.set_defaults(func=_cmd_record_experience)

    p_demo = sub.add_parser("run-demo", help="Roda demo local Propose-Probe-Compose via upstream.")
    p_demo.add_argument("--profile", default="flutter")
    p_demo.add_argument("--output", required=True, type=Path)
    p_demo.add_argument("--k", type=int, default=1)
    p_demo.add_argument("--mode", choices=("parallel", "sequential", "both"), default="parallel")
    p_demo.set_defaults(func=_cmd_run_demo)

    return parser


def main(argv: list[str] | None = None) -> int:
    parser = build_parser()
    args = parser.parse_args(argv)
    return args.func(args)


if __name__ == "__main__":
    raise SystemExit(main())
