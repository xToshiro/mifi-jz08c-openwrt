# SPDX-License-Identifier: GPL-3.0-or-later
"""Imita os comandos do edl usados pelo instalador, sobre um arquivo no lugar da memoria do modem.

Pasta do modem (variavel MODEM): emmc.bin, chip (hwid pk serial), usb/ (imita /sys/bus/usb/devices),
gravacoes (registro do que foi escrito), aberto (o chip ja se identificou) e falhas
("comando alvo", uma por linha: cada uma derruba esse comando uma vez, no meio).
"""
import os
import shutil
import struct
import subprocess
import sys

M = os.environ["MODEM"]
EMMC = M + "/emmc.bin"
S = 512


def gpt(f):
    f.seek(S)
    h = f.read(92)
    if h[:8] != b"EFI PART":
        return {}
    ini, n, tam = struct.unpack("<QII", h[72:88])
    f.seek(ini * S)
    d = f.read(n * tam)
    p = {}
    for i in range(n):
        e = d[i * tam:(i + 1) * tam]
        a, b = struct.unpack("<QQ", e[32:48])
        if a:
            p[e[56:128].decode("utf-16le").rstrip("\0")] = (a, b - a + 1)
    return p


def falha(cmd, alvo):
    try:
        linhas = open(M + "/falhas").read().splitlines()
    except FileNotFoundError:
        return False
    if f"{cmd} {alvo}" not in linhas:
        return False
    linhas.remove(f"{cmd} {alvo}")
    open(M + "/falhas", "w").write("\n".join(linhas))
    return True


def grava(f, setor, origem, cmd, alvo):
    d = open(origem, "rb").read()
    quebrou = falha(cmd, alvo)
    if quebrou:
        d = d[:len(d) // 2]
    f.seek(setor * S)
    f.write(d)
    open(M + "/gravacoes", "a").write(f"{cmd} {alvo}\n")
    if quebrou:
        sys.exit("USB caiu")


args = [a for a in sys.argv[1:] if not a.startswith("--memory")]
cmd = args[0]
if not os.path.isdir(M + "/usb/1"):
    sys.exit("sem modem")
if not os.path.exists(M + "/aberto"):
    hwid, pk, serie = open(M + "/chip").read().split()
    print(f"HWID:              0x{hwid}00000000 (MSM_ID:0x{hwid},OEM_ID:0x0000,MODEL_ID:0x0000)")
    print(f"PK_HASH:           0x{pk}\nSerial:            0x{serie}\n")
    open(M + "/aberto", "w")

with open(EMMC, "r+b") as f:
    if cmd == "printgpt":
        for nome, (a, n) in gpt(f).items():
            print(f"{nome + ':':20} Offset 0x{a * S:016x}, Length 0x{n * S:016x}, Flags 0x0, UUID x, Type y, Active False")
        t = os.path.getsize(EMMC)
        print(f"\nTotal disk size:0x{t:016x}, sectors:0x{t // S:016x}")
    elif cmd == "rf":
        subprocess.run(["cp", "--sparse=always", EMMC, args[1]], check=True)
        if falha("rf", "ruido"):
            with open(args[1], "r+b") as g:
                g.seek(123456789)
                g.write(b"ruido")
    elif cmd == "wf":
        open(M + "/gravacoes", "a").write("wf\n")
        if falha("wf", "tudo"):
            f.write(open(args[1], "rb").read(50_000_000))
            sys.exit("USB caiu")
        subprocess.run(["cp", "--sparse=always", args[1], EMMC], check=True)
    elif cmd == "r":
        a, n = gpt(f)[args[1]]
        f.seek(a * S)
        with open(args[2], "wb") as g:
            shutil.copyfileobj(__import__("io").BytesIO(f.read(n * S)), g)
    elif cmd == "rs":
        f.seek(int(args[1]) * S)
        open(args[3], "wb").write(f.read(int(args[2]) * S))
    elif cmd == "w":
        a, n = gpt(f)[args[1]]
        if os.path.getsize(args[2]) > n * S:
            sys.exit("arquivo maior que a particao")
        grava(f, a, args[2], "w", args[1])
    elif cmd == "ws":
        grava(f, int(args[1]), args[2], "ws", args[1])
    elif cmd == "reset":
        shutil.rmtree(M + "/usb/1")
        os.remove(M + "/aberto")
    else:
        sys.exit("comando desconhecido: " + cmd)
