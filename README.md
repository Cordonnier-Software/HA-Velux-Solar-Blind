# HA Velux Solar Blind

Control a 2.4 GHz Velux **solar blind** (io-homecontrol, KLI 312 remote; AU/NZ/US/CA)
from Home Assistant, using a ~$10 Seeed Studio **XIAO MG24** running
[0x464c4f/xiao-mg24-iohc-24ghz](https://github.com/0x464c4f/xiao-mg24-iohc-24ghz).

The XIAO doesn't need to be plugged into the Home Assistant machine. It sits on any
Linux host near the blind, and **ser2net** shares its serial port with HA over the LAN.

```
Home Assistant ──TCP 4001──► ser2net (docker) ──USB──► XIAO MG24 ──2.4 GHz──► blind
```

## What's here

| Path | Purpose |
| --- | --- |
| `scripts/build_firmware.sh` | Headless firmware build (slc-cli + Simplicity SDK 2025.6.3 + Arm GCC 12.2) |
| `scripts/flash_firmware.sh` | Flash via the XIAO's built-in CMSIS-DAP with pyOCD |
| `udev/` | Lets non-root users flash the XIAO |
| `ser2net/` | Docker container exposing the board on TCP 4001, with an IP allowlist |
| `homeassistant/` | `velux_ha_ctl.py` (upstream script + `tcp://` support) and a HA package |
| `patches/` | The `tcp://` change as a patch against upstream, with tests |

## Setup

1. **Build & flash.** Clone upstream into `xiao-mg24-iohc-24ghz/`. Unpack the Simplicity SDK and Arm GCC
   into `tools/`, install slc-cli with Silicon Labs' SLT installer, and set up a pyOCD venv in
   `tools/venv`. Then:
   ```bash
   sudo cp udev/99-xiao-mg24-cmsis-dap.rules /etc/udev/rules.d/ && sudo udevadm control --reload && sudo udevadm trigger
   scripts/build_firmware.sh && scripts/flash_firmware.sh
   ```
2. **ser2net.**
   ```bash
   cd ser2net && cp .env.example .env   # set ALLOW_HOSTS = HA IP + this host's LAN IP
   docker compose up -d --build
   ```
3. **Pair the blind** by cloning the KLI 312. Get the 1-Way transfer key from the community docs
   linked in the upstream README.
   ```bash
   CTL="python3 homeassistant/velux_ha_ctl.py --port=tcp://<ser2net-host>:4001"
   $CTL set_transfer_key <32-hex>
   $CTL pair blind        # then briefly press the rear "linked squares" button on the KLI 312
   $CTL blind pos 50
   ```
4. **Home Assistant** (packages enabled): copy `homeassistant/velux_ha_ctl.py` to `/config/` and
   `homeassistant/packages/velux.yaml` to `/config/packages/`, replace `SER2NET_HOST`, then restart.
   You get `cover.velux_solar_blind` (open/close/stop/position) and `sensor.velux_blind_position`.

The wall switch keeps working after pairing, and the board tracks its rolling code.

## Security

Port 4001 has no authentication: anyone who can reach it can move the blind. The container only
accepts hosts listed in `ALLOW_HOSTS`. Clients going through docker-proxy, such as `localhost` and
other containers, are refused, so test from the docker host using its LAN IP.

## Credits & license

Firmware and the original `velux_ha_ctl.py` are by
[0x464c4f/xiao-mg24-iohc-24ghz](https://github.com/0x464c4f/xiao-mg24-iohc-24ghz), licensed under Apache-2.0
(see `LICENSES/Apache-2.0.txt`). Not affiliated with VELUX, Somfy or io-homecontrol. Motorized
skylight hardware can cause injury or water damage, so use at your own risk.
