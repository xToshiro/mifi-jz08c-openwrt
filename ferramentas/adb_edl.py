#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Pede ao Android original que reinicie em modo EDL, sem precisar do programa adb."""
import struct
import sys

import usb.core
import usb.util


def pacote(cmd, a, b, dados=b""):
    c = int.from_bytes(cmd, "little")
    return struct.pack("<6I", c, a, b, len(dados), sum(dados) & 0xFFFFFFFF, c ^ 0xFFFFFFFF)


def pede_edl(sai, entra):
    def envia(cmd, a, b, dados=b""):
        sai.write(pacote(cmd, a, b, dados), 3000)
        if dados:
            sai.write(dados, 3000)

    envia(b"CNXN", 0x01000000, 4096, b"host::\0")
    for _ in range(20):
        resposta = bytes(entra.read(4096, 5000))
        if len(resposta) != 24:
            continue
        if resposta[:4] == b"AUTH":
            print("O Android pediu autorização de depuração USB.")
            return 1
        if resposta[:4] == b"CNXN":
            envia(b"OPEN", 1, 0, b"reboot:edl\0")
            return 0
    return 1


def main():
    for dev in usb.core.find(find_all=True, idVendor=0x05C6):
        for cfg in dev:
            for itf in cfg:
                if (itf.bInterfaceClass, itf.bInterfaceSubClass, itf.bInterfaceProtocol) == (0xFF, 0x42, 1):
                    usb.util.claim_interface(dev, itf.bInterfaceNumber)
                    return pede_edl(
                        usb.util.find_descriptor(itf, custom_match=lambda e: not e.bEndpointAddress & 0x80),
                        usb.util.find_descriptor(itf, custom_match=lambda e: e.bEndpointAddress & 0x80),
                    )
    print("Nenhuma interface ADB encontrada.")
    return 1


if __name__ == "__main__":
    try:
        sys.exit(main())
    except usb.core.USBError as e:
        print("Falha no USB:", e)
        sys.exit(1)
