# SWE-bench Modal Fixes Patches

This directory contains patches to apply critical Modal evaluation fixes from the `ryanhoangt/SWE-bench` fork to the official SWE-bench package.

## Background

The OpenHands project currently uses a forked version of SWE-bench with branch `fix-modal-patch-eval` because it contains important fixes for:
1. **Modal platform integration** - Content slicing issues when running evaluations on Modal
2. **Report validation** - Enhanced error handling for malformed or empty report files

These fixes are not yet in the official SWE-bench 4.1.0 release.

## Patch Files

### 1. `swebench-modal-content-slicing.patch`
**Purpose**: Fixes log parsing when running on Modal platform

**Changes**:
- Adds `on_modal` parameter to `get_logs_eval()` and `get_eval_report()` functions
- Conditionally skips START_TEST_OUTPUT/END_TEST_OUTPUT delimiter splitting on Modal
- Modal handles output formatting differently than local runs

**Files modified**:
- `swebench/harness/grading.py`
- `swebench/harness/modal_eval/run_evaluation_modal.py`

### 2. `swebench-report-validation.patch`
**Purpose**: Prevents crashes from malformed report files

**Changes**:
- Validates report files are not empty before parsing
- Wraps JSON parsing in try-except to catch `json.JSONDecodeError` and `KeyError`
- Routes problematic reports to `error_ids` instead of crashing

**Files modified**:
- `swebench/harness/reporting.py`

### 3. `swebench-modal-fixes.patch`
**Combined patch** containing both fixes above in a single file.

## How to Apply Patches

### Option 1: Install official SWE-bench and apply patches

```bash
# Install official SWE-bench 4.1.0 from PyPI
pip install swebench==4.1.0

# Find where swebench is installed
SWEBENCH_PATH=$(python3 -c "import swebench; import os; print(os.path.dirname(swebench.__file__))")
cd $SWEBENCH_PATH/..

# Apply the patches
patch -p1 < /path/to/swebench-modal-fixes.patch

# Or apply individually:
# patch -p1 < /path/to/swebench-modal-content-slicing.patch
# patch -p1 < /path/to/swebench-report-validation.patch
```

### Option 2: Clone official repo and apply patches

```bash
# Clone the official SWE-bench repository
git clone https://github.com/princeton-nlp/SWE-bench.git
cd SWE-bench

# Checkout version 4.1.0
git checkout v4.1.0  # or appropriate tag/commit

# Apply patches
patch -p1 < /path/to/swebench-modal-fixes.patch

# Install from source
pip install -e .
```

### Option 3: Use pyproject.toml with git + patch

You could also modify your `pyproject.toml` to:
1. Install from git at a specific version
2. Apply patches post-install using a build script

## Verifying Patch Application

After applying patches, verify the changes:

```bash
# Check that on_modal parameter exists
python3 -c "import inspect; from swebench.harness.grading import get_logs_eval; print(inspect.signature(get_logs_eval))"
# Should show: (test_spec: 'TestSpec', log_fp: str, on_modal: bool = False) -> tuple[dict[str, str], bool]

# Check reporting.py has error handling
python3 -c "import swebench.harness.reporting; import inspect; print('try:' in inspect.getsource(swebench.harness.reporting.make_run_report))"
# Should print: True
```

## Checking for Conflicts

To check if patches will apply cleanly:

```bash
# Dry-run mode (doesn't actually apply)
patch -p1 --dry-run < swebench-modal-fixes.patch

# If successful, you'll see:
# checking file swebench/harness/grading.py
# checking file swebench/harness/modal_eval/run_evaluation_modal.py
# checking file swebench/harness/reporting.py

# If conflicts, you'll see "FAILED" messages
```

## Current Status

- **Source fork**: `ryanhoangt/SWE-bench` branch `fix-modal-patch-eval`
- **Based on version**: 4.0.4
- **Latest official version**: 4.1.0
- **Patches created**: 2025-11-09

## Updating pyproject.toml

To use the patched version in OpenHands, you could update `pyproject.toml`:

```toml
# Option 1: Use official version + document manual patching
swebench = "4.1.0"  # Note: Requires manual patch application

# Option 2: Continue using fork (current approach)
swebench = { git = "https://github.com/ryanhoangt/SWE-bench.git", rev = "fix-modal-patch-eval" }

# Option 3: Use official repo at specific tag + patch in CI/CD
# This would require a post-install script
```

## Notes

- These patches are based on commits from August 2025
- The fixes have not yet been merged into the official SWE-bench repository
- Line numbers may differ slightly if 4.1.0 has structural changes from 4.0.4
- Test thoroughly after applying patches, especially Modal-based evaluations

## Contributing

If you successfully apply these patches to 4.1.0, consider:
1. Creating a PR to the official SWE-bench repository
2. Updating this README with any adjustments needed
3. Reporting any conflicts or issues encountered
