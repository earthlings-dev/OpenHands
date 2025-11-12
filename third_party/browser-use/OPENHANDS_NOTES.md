# OpenHands Notes for `browser-use`

We vendor `browser-use` under `third_party/browser-use` so we can relax the upstream
`openai` pin. Upstream `browser-use` currently constrains `openai<2.0.0`, but the
OpenHands workspace depends on features shipped in `openai>=2.0.5`. Until the
library publishes a version that supports those newer OpenAI releases, we track a
copied tree with the following adjustments:

- `pyproject.toml` now declares `openai>=2.0.5` plus matching `langchain-openai`
  requirements so the dependency graph stays compatible with our `enterprise`
  extras.
- Documentation references inside this folder are left intact so we can diff
  against upstream easily.

## Updating the vendored copy

1. Add the upstream repo as another remote or fetch a fresh archive:

   ```bash
   cd third_party/browser-use
   git fetch https://github.com/browser-use/browser-use.git main
   ```

2. Rebase or merge the desired upstream commit into this directory. Avoid
   rewriting commits outside of `third_party/browser-use`.

3. Re-apply the local changes:
   - Ensure `pyproject.toml` keeps `openai>=2.0.5`.
   - Run `uv pip compile` (or `uv lock`) from the repo root so the new dependency
     graph is captured in `uv.lock`.

4. Update this file with a short note summarizing the upstream commit hash and
   any additional adjustments (patches, file removals, etc.).

5. Run `uv sync --locked --group runtime` (repo root) to verify the vendored
   package still installs cleanly, then add the updated files to your commit.

Current upstream source: see `browser_use/__init__.py` for the embedded version.
