# OpenHands uv & bun Migration Plan

> Status: **work in progress**  
> Last updated: 2025-11-11

## Goals

1. Standardize on **Python 3.14.0** across every environment (developer machines, CI, containers, published artifacts).
2. Replace Poetry-based dependency management with **uv**, using a single workspace lock and dependency groups.
3. Replace npm-based tooling with **bun** wherever we own the code (frontend app, UI library, VS Code extension build).
4. Refresh all pinned dependencies to their latest stable releases after the toolchain changes land.

## Status Snapshot _(2025-11-11)_

**Baseline**

- **Python**: 3.14 everywhere (Makefile, CI, containers, docs).
- **Package manager**: `uv` is the canonical tool for sync/build/publish. Any legacy Poetry instructions must be replaced with `uv sync`, `uv run`, `uv build`, or `uv publish` equivalents.
- **JS tooling**: `bun` is the default package manager for frontend, UI, and VS Code extension builds. `npm` is allowed only when interacting with external registries (e.g., `npm publish`).

**Completed migrations**

1. **Metadata & packaging**
   - `pyproject.toml` and `enterprise/pyproject.toml` use PEP 621 metadata + `[dependency-groups]`; build backend is `setuptools.build_meta` with explicit package-data config.
   - `build.sh` runs `python build_vscode.py && uv build`; `build_vscode.py` is treated as a standalone pre-build script.
   - Runtime builder/tests updated to read `[project].version` and to expect `/openhands/.venv` paths.
2. **Tooling & environments**
   - `Makefile`, `.openhands/pre-commit.sh`, `.openhands/microagents/repo.md`, enterprise Makefile, and all developer docs reference `uv`/`bun` workflows only.
   - Devcontainer, app, and runtime Dockerfiles install uv directly and hydrate `/app/.venv` via `uv sync`; no Poetry/micromamba remains in those images.
   - `uv.lock` regenerated without Poetry packages; repo no longer tracks `poetry.lock`.
   - PyPI workflow builds/publishes with uv (`uv build`, `uv publish`).
3. **Runtime behavior**
   - Runtime templates, launch commands, and tests were updated to use `/openhands/.venv/bin/python` and `UV_PROJECT_ENVIRONMENT` semantics.
   - Frontend terminal parsers/tests expect uv-style interpreter paths.
4. **Evaluation scripts**
   - All `evaluation/benchmarks/**/scripts/*.sh` now call `uv run python …` (staged changes cover aider, algotune, SWE-Bench, etc.).
   - ScienceAgentBench evaluator Dockerfile switched from `mambaorg/micromamba` to `python:3.10-slim` + uv.
5. **Fallback policy for remaining Conda tooling**
   - Certain upstream harnesses (SWE-Bench `prepare_data`, TestGenEval, nocode-bench) still require Conda commands. Until those upstream scripts are ported, we use **micromamba** as the single sanctioned compatibility tool. Any reference to Conda/Miniforge/Miniconda must be prefaced with “use micromamba instead” in docs/scripts.

**Context requirements for future contributors**

If you pick up this migration mid-stream, read this section to know the expectations:

- Whenever you touch a shell script, Dockerfile, or doc that still mentions Poetry/Conda, you must either:
  1. Convert it fully to uv/bun; or
  2. If upstream tooling forces Conda semantics, rewrite it to use micromamba and document the reason inline.
- After editing any file, immediately reflect the change in this doc (add a bullet under “Completed” or explain why it’s still “In progress”). This keeps the audit trail intact for the next session.

**In progress / to finish**

1. **Documentation sweep**
   - Re-read every contributor-facing doc (README, Development, VS Code, evaluation guides) and ensure each command uses uv/bun unless explicitly justified. For evaluation harnesses that still mention micromamba, add a short note explaining why (upstream dependency) and link back to this migration plan.
2. **Workflow audit**
   - Remaining GitHub workflows (`.github/workflows/vscode-extension-build.yml`, npm publish jobs, etc.) must either run via uv/bun or explicitly state why npm is still required (e.g., `npm publish`). Open a checklist item in this doc after each workflow is converted.
3. **Evaluation harness conversions**
   - SWE-Bench/TestGenEval/nocode-bench setup scripts currently source `/opt/miniconda3` or `miniforge3`. Replace each with micromamba equivalents (`micromamba create …`, `micromamba run …`) until a full uv port is feasible. Document the remaining blockers inline and in this plan.
4. **VS Code tooling**
   - Update `build_vscode.py`, VS Code docs, and `.github/workflows/vscode-extension-build.yml` to use bun for install/build steps. Add instructions to the doc once the pipeline is fully migrated.
5. **Final verification**
   - Perform a clean-clone smoke test: `uv sync --locked`, `bun install`, `make build`, `make test`. Record the run plus any platform caveats here.

## High-Level Sequencing

| Phase | Focus | Key Outputs |
| --- | --- | --- |
| 1 | Foundation | Documentation, PEP 621 metadata, uv workspace + dependency groups, Python 3.14 plumbing |
| 2 | Tooling switch | Makefile/devcontainer/Docker/CI adopt uv & bun; documentation matches the tooling state |
| 3 | Dependency refresh | `uv lock --upgrade` for every group, bun lock regeneration, verification + testing |

> **Documentation coverage** (running list)
>
> - Root developer docs (`README.md`, `Development.md`) now call out uv + Python 3.14, Bun, and how to add dependencies.
> - Runtime + resolver docs (`openhands/resolver/README.md`, `openhands/agenthub/...`) reference uv commands instead of Poetry.
> - Enterprise + evaluation docs (`enterprise/enterprise_local/README.md`, `tests/e2e/README.md`, `evaluation/benchmarks/*/README.md`) list uv/Bun prerequisites.
> - Vendored dependencies are explained in-place (`third_party/browser-use/OPENHANDS_NOTES.md`).
> - Build tooling (`build.sh`, runtime Dockerfile template, runtime builders) now invoke `uv build/sync` exclusively.

Work through the phases in dependency order: establish metadata + runtimes first, then swap the tooling that consumes that metadata, then upgrade libraries.

## Python → uv Migration Tasks

1. **Metadata & workspace**
   - Add `[project]` metadata + `[dependency-groups]` to `pyproject.toml` (`pyproject.toml:1-205`).
   - Mirror the same structure in `enterprise/pyproject.toml` (`enterprise/pyproject.toml:1-95`).
   - Introduce `[tool.uv.workspace]` to describe members and the shared Python requirement.
   - Keep `tool.poetry` temporarily for build-backend compatibility until we switch to Hatch/Setuptools.
2. **Python 3.14.0 everywhere**
   - Update `PYTHON_VERSION` in the `Makefile` and derived scripts (`Makefile:14-200`).
   - Update `containers/dev/Dockerfile`, runtime templates, config docs, and tests that reference `python3.12` (`containers/dev/Dockerfile:60-125`, `openhands/runtime/utils/runtime_templates/Dockerfile.j2:248-305`, `tests/runtime/conftest.py:198`).
   - Align dependency docs + scripts (`Development.md:13-68`, `.github/workflows/py-tests.yml:40-58`).
3. **Tooling + scripts**
   - Replace `poetry install`/`poetry run …` in the `Makefile`, scripts, and docs with `uv sync`/`uv run`.
   - Remove Poetry-specific environment variables (`POETRY_*`) from Dockerfiles after uv is in place.
   - Update runtime bootstrap code that shells into micromamba + Poetry to instead run `uv` (`third_party/runtime/impl/runloop/runloop_runtime.py:106-154`, `openhands/runtime/utils/runtime_templates/Dockerfile.j2:248-305`).
4. **CI / workflows**
   - Swap `pipx install poetry` steps for `astral-sh/setup-uv` + `uv sync` (`.github/workflows/py-tests.yml:40-65`, `.github/workflows/ghcr-build.yml:127-176`).
   - Ensure `uv lock` artifacts are cached between runs.
5. **Lockfiles + dependency update**
   - Generate a repo-root `uv.lock` (and `enterprise/uv.lock` if we keep independent envs) once the above plumbing exists.
   - Use `uv pip compile --upgrade` or `uv lock --upgrade` to bump every dependency to the latest release.
   - `daytona` (third-party runtimes) is temporarily removed from the extras because its `obstore` dependency does not publish `cp314` wheels yet. Re-add once upstream gains Python 3.14 support.

## JS → bun Migration Tasks

1. **Package managers & lockfiles**
   - Set `"packageManager": "bun@<version>"` in `frontend/package.json` (`frontend/package.json:1-160`).
   - Replace `package-lock.json` with Bun’s `bun.lock`; update `.gitignore` and add instructions for contributors.
   - Ensure `openhands-ui` continues to source-control `bun.lock` (already present) and align versions (`openhands-ui/package.json:58-105`, `openhands-ui/bun.lock:24-50`).
2. **Scripts & tooling**
   - Convert `Makefile` targets (`install-frontend-dependencies`, `lint-frontend`, `start-frontend`, `build-frontend`) to use `bun install` / `bun run …` (`Makefile:177-264`).
   - Update `build_vscode.py` and the VS Code extension package scripts to call bun (`build_vscode.py:37-78`, `openhands/integrations/vscode/package.json:1-90`).
   - Modify CI workflows to install bun and use `bun run lint/test` (`.github/workflows/lint.yml:20-38`, `.github/workflows/fe-unit-tests.yml:34-44`).
3. **Docs & onboarding**
   - Update `Development.md` and `frontend/README.md` to list bun as the default package manager and document npm only for publishing (`Development.md:11-78`, `frontend/README.md:21-78`).
   - Add troubleshooting notes for bun install (e.g., enabling Corepack, using the official installer).
4. **Publishing**
   - Retain `npm publish` for the `@openhands/ui` package but ensure its `prepublishOnly` script works under bun (`openhands-ui/package.json:70-105`, `.github/workflows/npm-publish-ui.yml:82-108`).
5. **Runtime images**
   - Replace `npm ci` in `containers/app/Dockerfile` and other Docker assets with `bun install --frozen-lockfile` equivalents.

## Dependency Refresh

Once uv + bun are authoritative:

1. Run `uv lock --upgrade --all` (or per dependency group) to pull the latest Python package versions; split changes by area (core/runtime/evaluation) so regressions are easier to triage.
2. Regenerate `bun.lockb` (frontend) and `bun.lock` (UI library) after bumping all JS dependencies via `bun update`.
3. Re-run automated + manual tests (backend pytests, runtime integration tests, frontend vitest/playwright, enterprise suites) to validate compatibility.
4. Update documentation snippets (e.g., sample stack traces mentioning `/python3.12/`) to reflect the Python 3.14 runtime.

## Tracking

- Use this document as a checklist; convert bullet points to `[x]`/`[ ]` state as tasks complete.
- Cross-link PRs/commits next to each bullet for traceability.
