# OpenHands uv & bun Migration Plan

> Status: **work in progress**  
> Last updated: 2025-11-11

## Goals

1. Standardize on **Python 3.14.0** across every environment (developer machines, CI, containers, published artifacts).
2. Replace Poetry-based dependency management with **uv**, using a single workspace lock and dependency groups.
3. Replace npm-based tooling with **bun** wherever we own the code (frontend app, UI library, VS Code extension build).
4. Refresh all pinned dependencies to their latest stable releases after the toolchain changes land.

## High-Level Sequencing

| Phase | Focus | Key Outputs |
| --- | --- | --- |
| 1 | Foundation | Documentation, PEP 621 metadata, uv workspace + dependency groups, Python 3.14 plumbing |
| 2 | Tooling switch | Makefile/devcontainer/Docker/CI adopt uv & bun; redundant Poetry/npm instructions removed |
| 3 | Dependency refresh | `uv lock --upgrade` for every group, bun lock regeneration, verification + testing |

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
