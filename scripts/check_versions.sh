#!/usr/bin/env bash
# Check versions of installed Matter packages

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$PROJECT_ROOT"

# Check if virtual environment exists
if [ ! -d ".venv" ]; then
    echo "Error: Virtual environment not found!"
    echo "Please run scripts/setup.sh first."
    exit 1
fi

source .venv/bin/activate

echo "Matter Package Versions:"
echo "========================"
echo ""

# Check each package
for pkg in home-assistant-matter-clusters home-assistant-matter-core home-assistant-matter-repl; do
    version=$(python -c "import importlib.metadata; print(importlib.metadata.version('$pkg'))" 2>/dev/null || echo "")
    if [ -n "$version" ]; then
        if [[ "$version" == *".dev"* ]]; then
            echo "  $pkg: $version (LOCAL BUILD)"
        else
            echo "  $pkg: $version (PYPI)"
        fi
    else
        echo "  $pkg: NOT INSTALLED"
    fi
done

echo ""
echo "Python Matter Server:"
python -c "import importlib.metadata; print('  python-matter-server:', importlib.metadata.version('python-matter-server'))" 2>/dev/null || echo "  python-matter-server: (editable install)"
