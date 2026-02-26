#!/usr/bin/env bash
# Setups the development environment.
#
# Usage:
#   scripts/setup.sh [env_name] [wheel_directory]
#
# Arguments:
#   env_name        - Name of the virtual environment (default: .venv)
#   wheel_directory - Optional path to directory containing locally built wheels
#                     If provided, local wheels will be installed after dependencies
#
# Examples:
#   scripts/setup.sh                                    # Basic setup with default .venv
#   scripts/setup.sh myenv                              # Setup with custom venv name
#   scripts/setup.sh .venv ../chip-wheels/connectedhomeip/out/controller/python  # With local wheels

# Stop on errors
set -e

cd "$(dirname "$0")/.."

env_name=${1:-".venv"}
wheel_directory=${2:-""}

if [ -d "$env_name" ]; then
  echo "Virtual environment '$env_name' already exists."
else
  echo "Creating Virtual environment..."
  python3 -m venv "$env_name"
fi
echo "Activating virtual environment..."
source "$env_name/bin/activate"

echo "Installing development dependencies..."

pip install -e ".[server]"
pip install -e ".[test]"

# Optionally install local wheels if wheel_directory is provided
if [ -n "$wheel_directory" ]; then
  echo ""
  echo "Installing local wheels from: $wheel_directory"
  if [ -f "scripts/install_local_wheels.sh" ]; then
    bash scripts/install_local_wheels.sh "$wheel_directory"
  else
    echo "Warning: install_local_wheels.sh not found, skipping local wheel installation"
  fi
fi

pre-commit install
