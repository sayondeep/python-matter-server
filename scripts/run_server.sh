#!/usr/bin/env bash
# Run the Matter Server

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$PROJECT_ROOT"

# Detect virtual environment
# First, check if one is already activated
if [ -n "$VIRTUAL_ENV" ]; then
    echo "Using active virtual environment: $VIRTUAL_ENV"
    # Don't activate if already in a venv
elif [ -d ".venv" ]; then
    echo "Activating .venv..."
    source .venv/bin/activate
elif [ -d ".venv-test" ]; then
    echo "Activating .venv-test..."
    source .venv-test/bin/activate
else
    echo "Error: Virtual environment not found!"
    echo "Please run scripts/setup.sh or scripts/setup_clean_test.sh first."
    exit 1
fi

# Create storage directory if it doesn't exist
STORAGE_PATH="${STORAGE_PATH:-$HOME/.matter_server}"
if [ ! -d "$STORAGE_PATH" ]; then
    echo "Creating storage directory: $STORAGE_PATH"
    mkdir -p "$STORAGE_PATH"
fi

# Run the server with any passed arguments
echo "Starting Matter Server..."
echo "Storage path: $STORAGE_PATH"
echo "Port: ${PORT:-5580}"
echo ""
python -m matter_server.server --storage-path "$STORAGE_PATH" "$@"
