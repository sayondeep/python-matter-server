#!/usr/bin/env bash
# Start Matter Server with Dashboard (for use with Home Assistant Core)

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$PROJECT_ROOT"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Detect virtual environment
# First, check if one is already activated
if [ -n "$VIRTUAL_ENV" ]; then
    echo -e "${GREEN}Using active virtual environment: $VIRTUAL_ENV${NC}"
    # Don't activate if already in a venv
elif [ -d ".venv" ]; then
    echo -e "${GREEN}Activating .venv...${NC}"
    source .venv/bin/activate
elif [ -d ".venv-test" ]; then
    echo -e "${GREEN}Activating .venv-test...${NC}"
    source .venv-test/bin/activate
else
    echo -e "${RED}Error: Virtual environment not found!${NC}"
    echo -e "${YELLOW}Please run scripts/setup.sh or scripts/setup_clean_test.sh first.${NC}"
    exit 1
fi

# Check if dashboard is built
DASHBOARD_DIR="matter_server/dashboard"
if [ ! -d "$DASHBOARD_DIR" ] || [ -z "$(ls -A "$DASHBOARD_DIR" 2>/dev/null)" ]; then
    echo -e "${YELLOW}Dashboard not found. Building dashboard...${NC}"
    echo ""

    # Check if Node.js is available
    if ! command -v node >/dev/null 2>&1; then
        echo -e "${RED}Error: Node.js is required to build the dashboard${NC}"
        echo -e "${YELLOW}Please install Node.js and try again.${NC}"
        exit 1
    fi

    # Build the dashboard
    cd dashboard
    if [ ! -d "node_modules" ]; then
        echo "Installing dashboard dependencies..."
        bash script/setup
    fi

    echo "Building dashboard..."
    bash script/build

    cd ..

    if [ ! -d "$DASHBOARD_DIR" ]; then
        echo -e "${RED}Error: Dashboard build failed!${NC}"
        exit 1
    fi

    echo -e "${GREEN}Dashboard built successfully!${NC}"
    echo ""
fi

# Create storage directory if it doesn't exist
STORAGE_PATH="${STORAGE_PATH:-$HOME/.matter_server}"
if [ ! -d "$STORAGE_PATH" ]; then
    echo "Creating storage directory: $STORAGE_PATH"
    mkdir -p "$STORAGE_PATH"
fi

# Check for /data directory (required by Matter SDK for factory config)
# The SDK needs /data/chip_factory.ini for factory configuration
if [ ! -d "/data" ]; then
    echo -e "${RED}Error: /data directory does not exist (required by Matter SDK)${NC}"
    echo ""
    echo -e "${YELLOW}The Matter SDK requires /data/chip_factory.ini for factory configuration.${NC}"
    echo -e "${YELLOW}Please create the directory with:${NC}"
    echo ""
    echo "  sudo mkdir -p /data"
    echo "  sudo chown $USER:$USER /data"
    echo ""
    echo -e "${YELLOW}Or create it in your home directory and symlink:${NC}"
    echo "  mkdir -p ~/matter_data"
    echo "  sudo ln -s ~/matter_data /data"
    echo ""
    exit 1
fi

# Check if /data is writable
if [ ! -w "/data" ]; then
    echo -e "${RED}Error: /data directory is not writable${NC}"
    echo -e "${YELLOW}Please fix permissions with: sudo chown $USER:$USER /data${NC}"
    exit 1
fi

# Get port from environment or use default
PORT="${PORT:-5580}"

echo -e "${GREEN}Starting Matter Server with Dashboard...${NC}"
echo ""
echo -e "${YELLOW}Server Information:${NC}"
echo "  Storage path: $STORAGE_PATH"
echo "  Port: $PORT"
echo "  WebSocket: ws://localhost:$PORT/ws"
echo "  Dashboard: http://localhost:$PORT/"
echo ""
echo -e "${YELLOW}For Home Assistant Core:${NC}"
echo "  Configure the Matter integration with URL: ws://localhost:$PORT/ws"
echo ""
echo -e "${GREEN}Press Ctrl+C to stop the server${NC}"
echo ""

# Run the server with any passed arguments
python -m matter_server.server --storage-path "$STORAGE_PATH" --port "$PORT" "$@"
