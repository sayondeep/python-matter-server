#!/usr/bin/env bash
# Set up a clean test environment with ONLY locally built wheels (no PyPI packages)
#
# Usage:
#   scripts/setup_clean_test.sh [env_name] [wheel_directory]
#
# Arguments:
#   env_name        - Name of the virtual environment (default: .venv-test)
#   wheel_directory - Path to directory containing locally built wheels
#                     (default: ../chip-wheels/connectedhomeip/out/controller/python)
#
# Example:
#   scripts/setup_clean_test.sh .venv-test ../chip-wheels/connectedhomeip/out/controller/python

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR/.."

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

env_name=${1:-".venv-test"}
wheel_directory=${2:-"../chip-wheels/connectedhomeip/out/controller/python"}

echo -e "${GREEN}Setting up clean test environment: ${env_name}${NC}"
echo ""

# Remove existing venv if it exists
if [ -d "$env_name" ]; then
    echo -e "${YELLOW}Removing existing virtual environment: ${env_name}${NC}"
    rm -rf "$env_name"
fi

# Create new virtual environment
echo -e "${YELLOW}Creating new virtual environment: ${env_name}${NC}"
python3 -m venv "$env_name"

# Activate virtual environment
echo -e "${YELLOW}Activating virtual environment...${NC}"
source "$env_name/bin/activate"

# Upgrade pip
echo -e "${YELLOW}Upgrading pip...${NC}"
pip install --upgrade pip setuptools wheel

# Check if wheels exist
if [ ! -d "$wheel_directory" ]; then
    echo -e "${RED}Error: Wheel directory not found: ${wheel_directory}${NC}"
    echo -e "${YELLOW}Please build wheels first using chip-wheels/build_local.sh${NC}"
    exit 1
fi

CLUSTERS_WHEEL=$(ls -t "$wheel_directory"/home_assistant_matter_clusters-*.whl 2>/dev/null | head -1)
CORE_WHEEL=$(ls -t "$wheel_directory"/home_assistant_matter_core-*.whl 2>/dev/null | head -1)
REPL_WHEEL=$(ls -t "$wheel_directory"/home_assistant_matter_repl-*.whl 2>/dev/null | head -1)

if [ -z "$CLUSTERS_WHEEL" ] || [ -z "$CORE_WHEEL" ]; then
    echo -e "${RED}Error: Required wheels not found in ${wheel_directory}${NC}"
    echo -e "${YELLOW}Expected files:${NC}"
    echo "  - home_assistant_matter_clusters-*.whl"
    echo "  - home_assistant_matter_core-*.whl"
    echo ""
    echo -e "${YELLOW}Please build wheels first using chip-wheels/build_local.sh${NC}"
    exit 1
fi

echo -e "${GREEN}Found locally built wheels:${NC}"
echo "  - $(basename "$CLUSTERS_WHEEL")"
echo "  - $(basename "$CORE_WHEEL")"
if [ -n "$REPL_WHEEL" ]; then
    echo "  - $(basename "$REPL_WHEEL")"
fi
echo ""

# Install wheel dependencies first (these come from PyPI but are required)
echo -e "${YELLOW}Installing wheel dependencies (from PyPI)...${NC}"
pip install aenum dacite construct coloredlogs cryptography deprecation ecdsa ipdb pyyaml rich ipython rich pyobjc-framework-corebluetooth dbus-python pygobject 2>/dev/null || {
    # Install only the essential ones if some fail (platform-specific packages may not be available)
    pip install aenum dacite construct coloredlogs cryptography deprecation ecdsa pyyaml rich
}

# Install local wheels with --no-deps to avoid dependency resolution issues
# We've already installed the dependencies above
echo -e "${YELLOW}Installing locally built wheels (using --no-deps)...${NC}"
echo ""

# Install clusters first (core depends on it)
echo -e "${YELLOW}Installing: $(basename "$CLUSTERS_WHEEL")${NC}"
pip install --no-deps "$CLUSTERS_WHEEL"

echo -e "${YELLOW}Installing: $(basename "$CORE_WHEEL")${NC}"
pip install --no-deps "$CORE_WHEEL"

if [ -n "$REPL_WHEEL" ]; then
    echo -e "${YELLOW}Installing: $(basename "$REPL_WHEEL")${NC}"
    pip install --no-deps "$REPL_WHEEL"
fi

echo ""
echo -e "${GREEN}Installed Matter packages:${NC}"
pip list | grep -E "home-assistant-matter|home_assistant_matter" || true

# Install python-matter-server dependencies (but NOT the Matter packages from PyPI)
echo ""
echo -e "${YELLOW}Installing python-matter-server dependencies...${NC}"
echo -e "${YELLOW}(Skipping Matter packages - using local builds instead)${NC}"

# Install dependencies manually, excluding Matter packages
pip install \
    aiohttp==3.13.3 \
    aiorun==2025.1.1 \
    atomicwrites==1.4.1 \
    coloredlogs==15.0.1 \
    cryptography==46.0.5 \
    orjson==3.11.7 \
    zeroconf==0.148.0

# Install python-matter-server in editable mode (but skip dependencies)
echo ""
echo -e "${YELLOW}Installing python-matter-server (editable mode, skipping dependencies)...${NC}"
pip install --no-deps -e .

echo ""
echo -e "${GREEN}✓ Clean test environment setup complete!${NC}"
echo ""
echo -e "${YELLOW}Installed packages:${NC}"
pip list | grep -E "home-assistant-matter|python-matter-server|aiohttp|aiorun" || true

echo ""
echo -e "${GREEN}To activate this environment:${NC}"
echo "  source ${env_name}/bin/activate"
echo ""
echo -e "${GREEN}To verify Matter packages:${NC}"
echo "  python -c \"from matter_server.common.helpers.util import chip_clusters_version, chip_core_version; print('Clusters:', chip_clusters_version()); print('Core:', chip_core_version())\""
echo ""
echo -e "${GREEN}To run the server:${NC}"
echo "  python -m matter_server.server"
