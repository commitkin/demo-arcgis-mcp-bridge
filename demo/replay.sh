#!/usr/bin/env bash
# Run inside the pinned Linux test image from .github/workflows/historical.yml.
set -euo pipefail
revision=${1:?pytest revision}
source_dir=/tmp/pytest-source
mkdir -p "$source_dir" /tmp/wheels /tmp/built
python -m pip download --only-binary=:all: --require-hashes -r requirements.txt -d /tmp/wheels
python - "$revision" "$source_dir" <<'PY'
import sys
import tarfile
from pathlib import Path
from urllib.request import urlopen

revision, dest = sys.argv[1:]
with urlopen(f"https://codeload.github.com/pytest-dev/pytest/tar.gz/{revision}") as stream:
    with tarfile.open(fileobj=stream, mode="r|gz") as archive:
        archive.extractall(dest, filter="data")
assert (Path(dest) / f"pytest-{revision}").is_dir()
PY
export PIP_NO_INDEX=1 PIP_FIND_LINKS=/tmp/wheels PIP_DISABLE_PIP_VERSION_CHECK=1
export SOURCE_DATE_EPOCH=1788820000
export SETUPTOOLS_SCM_PRETEND_VERSION_FOR_PYTEST=9.2.0.dev0+replay
python -m pip wheel --no-deps -w /tmp/built "$source_dir/pytest-$revision"
python -m venv /tmp/tests
export PATH="/tmp/tests/bin:$PATH"
python -m pip install --require-hashes -r requirements.txt
python -m pip install --no-deps .
python -m pip install --no-deps --force-reinstall /tmp/built/pytest-*.whl
python -m pip check
sha256sum /tmp/built/*.whl requirements.txt
python -c 'import importlib.metadata as m, pytest; print(m.distribution("pytest").read_text("direct_url.json"), pytest.__file__)'
pytest -v
