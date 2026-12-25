#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Recompila as imagens da pasta firmware/ a partir do codigo-fonte.
# So quem quer mudar o sistema precisa disto; para instalar, use ../instalar.sh.
# Precisa de Linux, docker compose, git, uns 40 GB livres e internet.
set -euo pipefail

AQUI=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
DEST=${1:-$AQUI/compilacao}
BASE=https://github.com/akbar-npj/msm8916-openwrt.git
COMMIT=490222907415cbf61f40a9dcb667a43c8f23ceef

if [ ! -d "$DEST/.git" ]; then
	git clone "$BASE" "$DEST"
	git -C "$DEST" checkout -q "$COMMIT"
	git -C "$DEST" apply "$AQUI/patches/0001-jz08c-v40.patch"
fi
rm -rf "${DEST:?}/packages/mifi-jz08c"
cp -a "$AQUI/pacote/mifi-jz08c" "$DEST/packages/"

cd "$DEST"
./build.sh prepare

# Carregador: mesmas versoes usadas nas imagens publicadas.
fixa() {
	local d=openwrt/dl/msm8916-firmware/$1
	[ -d "$d/.git" ] || git clone "https://github.com/msm8916-mainline/$1.git" "$d"
	git -C "$d" checkout -q "$2"
}
mkdir -p openwrt/dl/msm8916-firmware
fixa lk2nd     de1b35f4bf19b2ea47339fa30e2fd54ca4d0cfca
fixa qhypstub  fca3c513b6fb5e5b8fabae21dac1f4a5c0b51bc6
fixa qtestsign 0eef3b552b1ada848f22bad38ab2e40407307c5b

./build.sh build jz08c-v40
echo
echo "Imagens em $DEST/openwrt/bin/targets/msm89xx/msm8916/"
echo "Para instalar por aqui: copie para firmware/ com os mesmos nomes e rode $AQUI/somas.sh"
