#!/usr/bin/env bash
# Install locally built chip wheels into python-matter-server
# This script installs wheels built from chip-wheels repository

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$PROJECT_ROOT"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Default wheel directory (relative to chip-wheels repo)
WHEEL_DIR="${1:-../chip-wheels/connectedhomeip/out/controller/python}"

# Check if virtual environment exists
if [ ! -d ".venv" ]; then
    echo -e "${RED}Error: Virtual environment not found!${NC}"
    echo -e "${YELLOW}Please run scripts/setup.sh first to create the virtual environment.${NC}"
    exit 1
fi

echo -e "${GREEN}Activating virtual environment...${NC}"
source .venv/bin/activate

# Check if wheel directory exists
if [ ! -d "$WHEEL_DIR" ]; then
    echo -e "${RED}Error: Wheel directory not found: ${WHEEL_DIR}${NC}"
    echo -e "${YELLOW}Please build the wheels first using chip-wheels/build_local.sh${NC}"
    echo -e "${YELLOW}Or specify the wheel directory as the first argument:${NC}"
    echo "  $0 /path/to/wheels"
    exit 1
fi

# Find the latest wheels (in case there are multiple builds)
CLUSTERS_WHEEL=$(ls -t "$WHEEL_DIR"/home_assistant_matter_clusters-*.whl 2>/dev/null | head -1)
CORE_WHEEL=$(ls -t "$WHEEL_DIR"/home_assistant_matter_core-*.whl 2>/dev/null | head -1)
REPL_WHEEL=$(ls -t "$WHEEL_DIR"/home_assistant_matter_repl-*.whl 2>/dev/null | head -1)

if [ -z "$CLUSTERS_WHEEL" ] || [ -z "$CORE_WHEEL" ]; then
    echo -e "${RED}Error: Required wheels not found in ${WHEEL_DIR}${NC}"
    echo -e "${YELLOW}Expected files:${NC}"
    echo "  - home_assistant_matter_clusters-*.whl"
    echo "  - home_assistant_matter_core-*.whl"
    exit 1
fi

echo -e "${GREEN}Installing locally built wheels...${NC}"
echo ""

# Uninstall old PyPI packages if they exist (they conflict with local builds)
echo -e "${YELLOW}Removing old PyPI packages (if present)...${NC}"
pip uninstall -y home-assistant-chip-clusters home-assistant-chip-core 2>/dev/null || true

echo -e "${YELLOW}Installing: $(basename "$CLUSTERS_WHEEL")${NC}"
pip install --force-reinstall --no-deps "$CLUSTERS_WHEEL"

echo -e "${YELLOW}Installing: $(basename "$CORE_WHEEL")${NC}"
pip install --force-reinstall --no-deps "$CORE_WHEEL"

if [ -n "$REPL_WHEEL" ]; then
    echo -e "${YELLOW}Installing: $(basename "$REPL_WHEEL")${NC}"
    pip install --force-reinstall --no-deps "$REPL_WHEEL"
fi

echo ""
echo -e "${GREEN}Successfully installed local wheels!${NC}"
echo ""
echo -e "${YELLOW}Installed packages:${NC}"
pip list | grep -E "home-assistant-matter|home_assistant_matter" || true

echo ""
echo -e "${GREEN}You can now run the server with:${NC}"
echo "  python -m matter_server.server"
