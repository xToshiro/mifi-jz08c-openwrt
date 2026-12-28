# OpenWrt for the JZ08C V40 MiFi (MF800)

[Português](README.md) | **English**

Replaces the Android system on this Chinese 4G MiFi with a lean OpenWrt, including its own web panel, charts and working LEDs. Download the repository and run one script: it backs up your modem, writes the new system and keeps the IMEI and calibration that already belong to it.

**The installer and the custom parts of the panel are in Brazilian Portuguese.** See [what the installer asks](#what-the-installer-asks) below. The standard OpenWrt pages can be switched to English under Sistema > Sistema > Idioma e estilo.

![Panel overview](docs/imagens/tela-visao-geral.png)

## Which modem works

Only the **JZ08C_V40_20250423** board, the version with LEDs and no screen. It is sold as MF800, but that name is also used for modems with other boards. Open the lid, remove the battery and read the text printed on the board.

| The device | The label and the board name |
|---|---|
| ![Modem](docs/imagens/modem.jpg) | ![Label](docs/imagens/placa-etiqueta.jpg) |
| ![Back of the board](docs/imagens/placa-verso.jpg) | ![Front of the board](docs/imagens/placa-frente.jpg) |

The script checks the chip, the security lock, the partitions and the original firmware. If something does not match, it stops before writing. If only the firmware version is different, it asks you to type the text printed on the board.

## Install

You need 64-bit Linux with Python 3.10 or newer, the `libusb` library, 9 GB of free space and a USB data cable. Everything else the installer uses is already in the repository.

```bash
git clone https://github.com/xToshiro/mifi-jz08c-openwrt.git
cd mifi-jz08c-openwrt
./instalar.sh
```

Connect the modem turned on, with the battery inside. The script:

1. checks the computer and the files;
2. puts the modem in flashing mode (EDL) and identifies the board;
3. copies the whole memory twice and compares the copies;
4. saves the radio data separately, which holds the IMEI and the calibration;
5. asks you to type `sim` (Portuguese for "yes");
6. writes OpenWrt, puts back the modem's own radio data and reads everything again to verify it;
7. reboots and asks for a panel password and a Wi-Fi password.

The panel is at <http://192.168.8.1>, user `root`. Wi-Fi starts turned on with the name `OpenWrt`.

**Create the passwords right away.** Until then, the panel and the Wi-Fi are open to anyone nearby. If you skip that step in the script, do it in the panel: its password under Sistema > Administração and the Wi-Fi one under Rede > Wi-Fi.

**Keep a copy of the `backups/` folder somewhere else and do not publish it.** It contains your modem's IMEI and is the only way back to Android.

### What the installer asks

| On screen | Meaning | What to type |
|---|---|---|
| `Digite o texto da placa exatamente como está` | type the board text exactly as printed; only asked if the original firmware is different | the text on **your** board; if it is not `JZ08C_V40`, stop |
| `Digite sim para continuar` | type "sim" to continue | `sim` |
| `Senha do painel (mínimo 8)` | panel password, 8 to 63 characters, no accents | your password, or Enter to do it later in the panel |
| `Senha do Wi-Fi (mínimo 8)` | Wi-Fi password, same rules | your password, or Enter to skip |
| `Repita` | repeat the password | the same password |
| `Nome da rede Wi-Fi [MiFi]` | Wi-Fi network name | a name, or Enter for `MiFi` |

### Other options

| Command | What it does |
|---|---|
| `./instalar.sh --verificar` | checks the files and the environment, without using the modem |
| `./instalar.sh --backup` | only makes the backup |
| `./instalar.sh --atualizar` | writes the version in this folder and keeps your settings |
| `./instalar.sh --voltar-android` | restores the original system from the backup |
| `--vpn`, along with the installation or `--atualizar` | uses the image [with WireGuard and Tailscale](#with-wireguard-and-tailscale) |

Until 2026-12-28, `--atualizar` could turn the old LED services back on, and they compete with this project's own LED service. The current images no longer do that, but they don't turn off what was already back on. If that is your case, disable `battery-led-monitor`, `modem-led-monitor` and `wifi-led-monitor` once under Sistema > Inicialização (startup) and restart the modem.

If you installed version 1.0.0 and never changed the address, the panel is at <http://192.168.1.1>, and it stays there after `--atualizar`.

### If it stops halfway

Run `./instalar.sh` again. It finds that modem's backup and continues. EDL mode lives in the chip itself, so the modem can still be reached over the cable even without a system. If it does not respond, hold the power button for 20 seconds or remove the battery and put it back.

If OpenWrt was already written but does not start, there is another way in: remove the cable and the battery, put the battery back and connect the cable while holding **Reset**. The modem stops in fastboot; run `sudo fastboot oem edl` and then `./instalar.sh`. `fastboot` comes from the package of the same name in your distribution.

### Logs

The screen shows each step with the time and, for the slow ones, the percentage and the time left. The script also saves everything in `trabalho/registros/`, one folder per run:

- `instalador.log`: the summary, with how long each step took and why it stopped. It holds no passwords or IMEI, so it is the right file to share when asking for help.
- the other files: the full output of the flashing program. They may contain the chip's serial number; check them before publishing.

## With WireGuard and Tailscale

The repository has two images. The standard one has no VPN. The other is the same image with [WireGuard](https://www.wireguard.com) and [Tailscale](https://tailscale.com) already installed. To use that one, add `--vpn`:

| Situation | Command |
|---|---|
| Modem still on Android | `./instalar.sh --vpn` |
| Modem already on this project's OpenWrt | `./instalar.sh --atualizar --vpn` |

The second command keeps your settings. Always use `--vpn` when updating: without it the standard image is written and the VPNs are gone.

- **WireGuard:** under Rede > Interfaces, click "Adicionar nova interface..." (add new interface) and choose the WireGuard VPN protocol. Put the interface in a firewall zone.
- **Tailscale:** starts turned off. Under Sistema > Inicialização (startup), on the `tailscale` line, enable it and then click Iniciar (start). Log in under Serviços > Tailscale, on the "Account Settings" tab.

Once Tailscale is connected, the devices in your account can reach the modem's panel. Create the panel password first.

Turned on and not logged in, Tailscale used about 35 MB of memory. Turned off, it uses nothing. Battery use with it turned on was not measured.

## What you get

- OpenWrt 25.12.6, kernel 6.12, with no extra services. You can install packages later.
- Light and dark panel, on desktop and mobile.
- Charts for battery, temperature, CPU, traffic, Wi-Fi and carrier signal.
- Signal and battery log every 2 minutes, downloadable as CSV. It uses up to 8 MB and survives power-off.
- LEDs for signal, Wi-Fi and battery, with a light that sweeps back and forth while the modem starts or shuts down.
- A power button that turns off, restarts and wakes the modem: see [Buttons](#buttons).
- APNs for the Brazilian carriers Vivo, Claro and TIM.
- Battery charge limit.

| | |
|---|---|
| ![Login](docs/imagens/tela-login.png) | ![Battery](docs/imagens/tela-bateria.png) |
| ![About](docs/imagens/tela-sobre.png) | ![Light theme](docs/imagens/tela-visao-geral-clara.png) |

<p>
  <img src="docs/imagens/tela-celular-login.png" width="260" alt="Login on a phone">
  <img src="docs/imagens/tela-celular.png" width="260" alt="Overview on a phone">
</p>

The screenshots use made-up data.

## Buttons

| What to do | What happens |
|---|---|
| Hold the power button for 3 seconds | the light starts sweeping: you can let go, the modem is shutting down |
| Tap it twice quickly, within 1 second | restarts |
| Tap it once | nothing, so it does not turn off by accident |
| With the modem off, hold it until the LEDs turn on | turns on |

**It behaves differently on a cable or charger.** The power chip on this board turns the modem back on by itself about 30 seconds after a shutdown. So, while on a cable, it only sleeps: it turns off the LEDs, Wi-Fi and 4G and keeps charging, with the battery light blinking every 5 seconds while it charges. From there:

- one tap on the button turns it back on;
- unplugging the cable turns it off completely;
- the panel can still be reached over the cable.

Plugging in a modem that is off also makes it start.

Do not hold the button for 10 seconds or more: the power chip cuts everything and restarts, without shutting the system down properly. Use that only if the modem hangs.

The **Reset** button, in the pinhole, is a different one. With the modem on, hold it until the light starts sweeping (5 seconds) and let go: this **erases the settings and the passwords**, and the modem comes back as newly installed. It is meant for when you forget the password. A short press does nothing.

Turning the modem on while holding Reset stops it in fastboot, with the LEDs off. It only leaves that mode from the computer, with `fastboot reboot`, or by removing the battery and the cable.

## What has been tested

| Item | Status |
|---|---|
| OpenWrt on this board: USB, Wi-Fi, battery, LEDs, panel | works on a real modem |
| Backup, flashing and IMEI kept | works on a real modem |
| `instalar.sh`: from Android to OpenWrt, `--atualizar` and password setup | works on a real modem |
| Interrupted flashing and other failures | simulated modem only |
| The image in this version | written to a real modem |
| Shutting down, sleeping on the cable and waking with the button | works on a real modem |
| Entering fastboot with Reset and switching to EDL | works on a real modem |
| Double tap to restart and Reset to erase the settings | work on a real modem |
| Internet with a carrier SIM | works on a real modem, with a Claro SIM on 4G |
| Going back to Android (`--voltar-android`) | works on a real modem |
| VPN image: `--atualizar --vpn`, keeping the settings | works on a real modem |
| VPN image: `--vpn` starting from Android | simulated modem only |
| WireGuard: tunnel to a laptop, over the USB port | works on a real modem, at about 100 Mbit/s |
| Tailscale: starting and staying on or off after a restart and an update | works on a real modem |
| Tailscale with an account, and VPN over 4G | not tested |

The modem does not have band 28 (700 MHz). Where the carrier only uses that band, it falls back to 3G or has no signal.

You flash it at your own risk. The project comes with no warranty.

## Security

- There is no factory password, on the panel or the Wi-Fi: create both on first access.
- Recovery mode does not ask for a password. Anyone holding the modem and a cable can get into it.
- The package key is updated manually: run `apk-key-refresh` on the modem if package installation complains about the signature.

## Folders

| Folder | Contents |
|---|---|
| `firmware/` | ready-made images and the flasher; `vpn/` holds the system with WireGuard and Tailscale |
| `ferramentas/` | flashing program and libraries, nothing to install |
| `codigo/` | panel, services, changes to the base project and the rebuild script |
| `testes/` | simulated modem used to test the installer |
| `docs/` | images and [board details](docs/hardware.md) (in Portuguese) |
| `LICENSES/` | third-party licenses |

To rebuild: `./codigo/compilar.sh`, or `./codigo/compilar.sh --vpn` (uses docker and, only in this case, the internet).

## Credits and licenses

Created by **Jairo Ivo - [xToshiro](https://github.com/xToshiro)**. The project's own code uses the [GPL-3.0](LICENSE).

It relies on the work of [OpenWrt](https://openwrt.org), [msm8916-openwrt](https://github.com/akbar-npj/msm8916-openwrt), [LuCI](https://github.com/openwrt/luci), [msm8916-mainline](https://github.com/msm8916-mainline) and [edl](https://github.com/bkerler/edl). Each part keeps its own license: see [LICENSES/README.md](LICENSES/README.md).

This project is not affiliated with Qualcomm or with the modem's manufacturer.
