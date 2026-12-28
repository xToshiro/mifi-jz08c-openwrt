# Licenças por parte

| Parte | Origem | Licença |
|---|---|---|
| `instalar.sh`, `testes/`, `codigo/*.sh`, painel, LEDs e registro em `codigo/pacote/` | Jairo Ivo - xToshiro | GPL-3.0-or-later (`../LICENSE`) |
| `header.ut`, `footer.ut` e `menu-mifi.js` do painel | adaptados do LuCI | Apache-2.0 (`Apache-2.0.txt`) |
| `codigo/patches/`, `codigo/pacote/mifi-jz08c/po/`, `firmware/gravador.sh` | adaptados do msm8916-openwrt | GPL-2.0-only (`GPL-2.0.txt`) |
| APNs do Brasil, dentro do patch | Android (AOSP) | Apache-2.0 (`Apache-2.0.txt`) |
| Imagens em `firmware/` | OpenWrt, Linux e pacotes | GPL-2.0 e outras, conforme cada pacote |
| WireGuard (kernel e `wireguard-tools`), em `firmware/vpn/` | [WireGuard](https://www.wireguard.com) | GPL-2.0 (`GPL-2.0.txt`) |
| Tailscale, em `firmware/vpn/` | [tailscale](https://github.com/tailscale/tailscale) | BSD-3-Clause (`Tailscale.txt`) |
| lk2nd, dentro de `*-firmware.zip` | msm8916-mainline | MIT, BSD e outras (`lk2nd.txt`) |
| qhypstub, dentro de `*-firmware.zip` | msm8916-mainline | GPL-2.0 (`GPL-2.0.txt`) |
| `sbl1`, `rpm` e `tz`, dentro de `*-firmware.zip` | Qualcomm, pacote DragonBoard 410c | redistribuição só em binário (`Qualcomm-DragonBoard-410c.txt`) |
| `ferramentas/edl/` | [bkerler/edl](https://github.com/bkerler/edl), commit `2ce7cf2d8e7767e0d7f1bba9b25905a5095f85c4`, sem os arquivos de Windows e com o envio USB corrigido em `usblib.py` e `firehose.py` para não perder dados quando o modem demora a receber | GPL-3.0 (`../ferramentas/edl/LICENSE`) |
| `ferramentas/edl/Loaders/` | [bkerler/Loaders](https://github.com/bkerler/Loaders) | programa da Qualcomm, sem licença declarada na origem |
| `ferramentas/python/` | PyPI | pyusb, pyserial e colorama: BSD; docopt: MIT; pycryptodomex: BSD e domínio público (texto dentro de cada pacote) |

## Código-fonte das imagens

As imagens saem de `codigo/compilar.sh`, que usa estas versões:

| Projeto | Commit |
|---|---|
| [msm8916-openwrt](https://github.com/akbar-npj/msm8916-openwrt) | `490222907415cbf61f40a9dcb667a43c8f23ceef` |
| [OpenWrt](https://github.com/openwrt/openwrt) v25.12.6 | `64900e756efa667774214f9c6b17c113222e01f7` |
| [lk2nd](https://github.com/msm8916-mainline/lk2nd) | `de1b35f4bf19b2ea47339fa30e2fd54ca4d0cfca` |
| [qhypstub](https://github.com/msm8916-mainline/qhypstub) | `fca3c513b6fb5e5b8fabae21dac1f4a5c0b51bc6` |
| [qtestsign](https://github.com/msm8916-mainline/qtestsign) | `0eef3b552b1ada848f22bad38ab2e40407307c5b` |

As alterações próprias estão em `codigo/patches/` e `codigo/pacote/`.
