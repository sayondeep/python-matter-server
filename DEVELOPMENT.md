# Setting up your development environment

**For enabling Matter support within Home Assistant, please refer to the Home Assistant documentation. These instructions are for development only!**

Development is only possible on a (recent) Linux or MacOS machine. Other operating systems are **not supported**. See [here](docs/os_requirements.md) for a full list of requirements to the OS and network, especially if you plan on communicating with Thread based devices.

- Download/clone the repo to your local machine.
- Set-up the development environment: `scripts/setup.sh`
- Create the `/data` directory if it does not exist with permissions for the user running the python-matter-server.

### Basic Setup

```bash
# From the python-matter-server directory
scripts/setup.sh
```

This will:
- Create a virtual environment (`.venv` by default)
- Install all development dependencies
- Install pre-commit hooks

### Setup with Custom Virtual Environment Name

```bash
scripts/setup.sh myenv
```

### Setup with Locally Built Wheels

If you've built Matter wheels locally using `chip-wheels/build_local.sh`, you can install them during setup:

```bash
# Install wheels from the default location (../chip-wheels/connectedhomeip/out/controller/python)
scripts/setup.sh .venv ../chip-wheels/connectedhomeip/out/controller/python

# Or specify a custom wheel directory
scripts/setup.sh .venv /path/to/wheels
```

**Note:** The second argument is the path to the directory containing the `.whl` files.

### Clean Test Environment (No PyPI Packages)

To test with a completely clean environment using **only** locally built wheels (no PyPI packages at all):

```bash
# Create clean test environment with default name (.venv-test)
scripts/setup_clean_test.sh

# Or specify custom environment name and wheel directory
scripts/setup_clean_test.sh .venv-test ../chip-wheels/connectedhomeip/out/controller/python
```

This script will:
- Create a fresh virtual environment (removes existing one if present)
- Install **only** locally built Matter wheels (no PyPI lookups)
- Install python-matter-server dependencies (excluding Matter packages)
- Install python-matter-server in editable mode

**Use this when you want to test with 100% local builds and ensure no PyPI packages are used.**

## Start Matter server

You can check out the [example script](/scripts/example.py) in the scripts folder for generic directions to run the client and server.

### Basic Server (WebSocket only)

- To run the server in `info` log-level, you can run: `python -m matter_server.server`
- To start the server in `debug` log-level, you can run: `python -m matter_server.server --log-level debug`
- To start the server with SDK in `progress` log-level, you can run: `python -m matter_server.server --log-level-sdk progress`. This will display more information from the Matter SDK (C++) side of the Matter Server.

Use `--help` to get a list of possible log levels and other command line arguments.

### Server with Dashboard (for Home Assistant Core)

To run the server with the built-in dashboard:

```bash
# Option 1: Use the helper script (recommended)
scripts/start_with_dashboard.sh

# Option 2: Build dashboard manually, then start server
cd dashboard
bash script/setup    # First time only
bash script/build     # Builds dashboard into matter_server/dashboard/
cd ..
python -m matter_server.server
```

The dashboard will be automatically served at `http://localhost:5580/` when the server detects the built dashboard files in `matter_server/dashboard/`.

**For Home Assistant Core integration:**
1. Start the server with dashboard: `scripts/start_with_dashboard.sh`
2. In Home Assistant, go to Settings → Devices & Services → Add Integration → Matter
3. Enter the WebSocket URL: `ws://localhost:5580/ws` (or `ws://<your-server-ip>:5580/ws` if running on a different machine)
4. The dashboard will be available at `http://localhost:5580/` for debugging and device management

The server runs a Matter Controller and includes all logic for storing node information, interviews and subscriptions. To interact with this controller we've created a small Websockets API with an RPC-like interface. The library contains a client as reference implementation which in turn is used by Home Assistant. Splitting the server from the client allows the scenario where multiple consumers can communicate to the same Matter fabric and the Matter fabric can keep running while the consumer (e.g. Home Assistant is down).

### System Requirements

**Important:** The Matter SDK requires the `/data` directory to exist for factory configuration. If you see an error about `/data/chip_factory.ini`, create the directory:

```bash
sudo mkdir -p /data
sudo chown $USER:$USER /data
```

Alternatively, you can create it in your home directory and symlink it:

```bash
mkdir -p ~/matter_data
sudo ln -s ~/matter_data /data
```

If you happen to get `OSError: [Errno 105] No buffer space available.`, increase the IPv4 group limits with:
```
echo "net.ipv4.igmp_max_memberships=1024" | sudo tee -a /etc/sysctl.d/local.conf
sudo service procps force-reload
```

## Python client library only

There is also a Python client library hosted in this repository (used by Home Assistant), which consumes the Websockets API published from the server.

The client library has a dependency on the chip/matter clusters package which contains all (Cluster) models and this package is os/platform independent. The server library depends on the Matter Core SDK (still named CHIP) which is architecture and OS specific. We build (and publish) wheels for Linux (amd64 and aarch64) to pypi but for other platforms (like Macos) you will need to build those wheels yourself using the exact same version of the SDK as we use for the clusters package. Take a look at our build script for directions: https://github.com/home-assistant-libs/chip-wheels/blob/main/.github/workflows/build.yaml

To only install the client part: `pip install python-matter-server`

## Using Locally Built Wheels

If you've built the Matter wheels locally using the [chip-wheels](https://github.com/home-assistant-libs/chip-wheels) repository, you can install them into your development environment:

### Option 1: Using the install script (recommended)

After building the wheels with `chip-wheels/build_local.sh`, install them:

```bash
# From the python-matter-server directory
scripts/install_local_wheels.sh
```

Or specify a custom wheel directory:

```bash
scripts/install_local_wheels.sh /path/to/wheels
```

### Option 2: Manual installation

```bash
# Activate your virtual environment
source .venv/bin/activate

# Install the wheels (replace paths as needed)
pip install --force-reinstall --no-deps \
  ../chip-wheels/connectedhomeip/out/controller/python/home_assistant_matter_clusters-*.whl \
  ../chip-wheels/connectedhomeip/out/controller/python/home_assistant_matter_core-*.whl \
  ../chip-wheels/connectedhomeip/out/controller/python/home_assistant_matter_repl-*.whl
```

### Option 3: During initial setup

You can also install local wheels during the initial setup:

```bash
scripts/setup.sh .venv ../chip-wheels/connectedhomeip/out/controller/python
```

The `--no-deps` flag is used to prevent pip from trying to install the PyPI versions of these packages, ensuring your local builds are used.

## Websocket commands

[Websocket documentation](/docs/websockets_api.md)
