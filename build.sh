#!/bin/bash

set -euo pipefail

cd -- "$(dirname -- "${BASH_SOURCE[0]}")"

build_interpreter=python3.12
for tool in "$build_interpreter" patchelf; do
    if ! command -v "$tool" >/dev/null; then
        printf 'Build prerequisite missing: %s\n' "$tool" >&2
        exit 1
    fi
done

if [[ -e LinkScope || -L LinkScope ]]; then
    printf 'Move the existing LinkScope output directory before rebuilding.\n' >&2
    exit 1
fi

build_dir=$(mktemp -d "$PWD/.linkscope-build.XXXXXX")
trap 'rm -rf -- "$build_dir"' EXIT

"$build_interpreter" -m venv "$build_dir/buildEnv"
build_python="$build_dir/buildEnv/bin/python"

"$build_python" -m pip install --upgrade wheel pip 'nuitka[onefile]' ordered-set -r requirements.txt
"$build_python" -m pip check

"$build_python" -m nuitka --mode=standalone --output-dir="$build_dir" --output-filename=LinkScope \
    --noinclude-pytest-mode=nofollow \
    --noinclude-setuptools-mode=nofollow --noinclude-custom-mode=setuptools:error --noinclude-IPython-mode=nofollow \
    --noinclude-unittest-mode=nofollow --enable-plugin=pyside6 --assume-yes-for-downloads --remove-output \
    --nofollow-import-to=tkinter \
    --include-data-dir="Resources=Resources" --include-package=Core \
    --include-data-dir="Core/Entities=Core/Entities" \
    --warn-unusual-code --include-data-files="Icon.ico=Icon.ico" \
    --playwright-include-browser=none \
    --include-package-data=requests \
    --include-package-data=folium --include-package-data=branca \
    --include-package=dns \
    --include-package-data=pycountry \
    --include-package=jellyfish \
    --include-package=ipwhois \
    --include-package=openpyxl --include-package=odf --include-package=xlrd \
    LinkScope.py

"$build_python" -m nuitka --mode=onefile --output-dir="$build_dir" --output-filename=UpdaterUtil \
    --noinclude-pytest-mode=nofollow \
    --noinclude-setuptools-mode=nofollow --noinclude-custom-mode=setuptools:error --noinclude-IPython-mode=nofollow \
    --noinclude-unittest-mode=nofollow --assume-yes-for-downloads --remove-output \
    --nofollow-import-to=tkinter \
    --warn-unusual-code \
    UpdaterUtil.py

# The client loads the resolution source files at runtime.
cp -r Core/Resolutions "$build_dir/LinkScope.dist/Core/"
mv -- "$build_dir/UpdaterUtil" "$build_dir/LinkScope.dist/UpdaterUtil"
# The Linux installer uses this marker to select the Python packages.
touch "$build_dir/LinkScope.dist/$build_interpreter-runtime"
mv -T -- "$build_dir/LinkScope.dist" LinkScope
