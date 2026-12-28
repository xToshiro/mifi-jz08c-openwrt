#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Testa o instalar.sh com um modem simulado em arquivo. Nao usa USB nem toca em modem de verdade.
# Uso: testes/simular.sh [caso...]   (precisa de uns 15 GB livres em ${TMPDIR:-/tmp})
set -uo pipefail
REPO=$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd) || exit 1
T=$(mktemp -d "${TMPDIR:-/tmp}/mifi-teste.XXXXXX") || exit 1
trap 'rm -rf "${T:?}"' EXIT
PK=cc3153a80293939b90d02d3bf8b23e0292e452fef662c74998421adad42a380f

novo_modem() { # pasta serie [hwid] [pk]
	mkdir -p "$1"; echo "${3:-007050e1} ${4:-$PK} $2" > "$1/chip"
	python3 -I - "$1/emmc.bin" "$REPO/ferramentas/particoes-originais.txt" "$2" <<'EOF'
import hashlib, random, struct, sys, zlib
saida, partes, serie = sys.argv[1:]
T = 7634944
ent = b""
rnd = random.Random(serie)
with open(saida, "wb") as f:
    f.truncate(T * 512)
    for l in open(partes):
        n, a, t = l.split(); a = int(a, 16); t = int(t, 16)
        ent += struct.pack("<16s16sQQQ", rnd.randbytes(16), rnd.randbytes(16), a // 512, (a + t) // 512 - 1, 0) + n.encode("utf-16le").ljust(72, b"\0")
        f.seek(a); d = rnd.randbytes(min(t, 3_000_000))
        if n == "boot":
            dtb = b"\xd0\x0d\xfe\xed" + struct.pack(">I", 64) + b"placa de teste".ljust(56)
            d = b"ANDROID!".ljust(4096, b"\0") + dtb
            open(saida + ".dtb", "w").write(hashlib.sha256(dtb).hexdigest())
        f.write(d)
    ent = ent.ljust(128 * 128, b"\0")
    h = struct.pack("<8sIIIIQQQQ16sQIII", b"EFI PART", 0x10000, 92, 0, 0, 1, T - 1, 34, T - 34, b"\0" * 16, 2, 128, 128, zlib.crc32(ent))
    f.seek(512); f.write(h.ljust(512, b"\0") + ent)
EOF
	liga "$1"
}
liga() { rm -f "$1/aberto"; mkdir -p "$1/usb/1"; echo 05c6 > "$1/usb/1/idVendor"; echo 9008 > "$1/usb/1/idProduct"; }

copia() { # pasta: copia do instalador que fala com o modem simulado
	mkdir -p "$1/bin"; cp -r "$REPO/instalar.sh" "$REPO/firmware" "$REPO/ferramentas" "$1/"
	cp "$REPO/testes/edl_falso.py" "$1/ferramentas/edl/edl.py"
	sed -i -e 's|^USBSYS=.*|USBSYS=$MODEM/usb|' -e 's|^IP=.*|IP=127.0.0.1|' -e 's|\$IP/80"|$IP/$PORTA"|' \
		-e "s|^DTB_V40=.*|DTB_V40=$(cat "$MODEM/emmc.bin.dtb")|" -e 's|i < 60; i++|i < 2; i++|; s|i < 180|i < 1|' "$1/instalar.sh"
	sed -i 's/espera_edl 180/espera_edl 1/' "$1/instalar.sh"
	(cd "$1" && find firmware ferramentas instalar.sh -type f -print0 | xargs -0 sha256sum > SHA256SUMS)
	# ssh de mentira: roda o comando aqui, com uci, wifi e passwd tambem de mentira
	cat > "$1/bin/ssh" <<'EOF'
#!/bin/bash
eval "c=\${$#}"
case "$c" in *board_name*|cat) echo jz08c-v40,teste; exit ;; esac
uci() { [ "$1" = set ] && echo "$2" >> "$MODEM/uci"; return 0; }
wifi() { echo "wifi $*" >> "$MODEM/uci"; }
passwd() { cat > "$MODEM/senha"; }
eval "$c"
EOF
	chmod +x "$1/bin/ssh"
}
roda() { # entrada, opcao...
	local e=$1; shift
	printf "$e" | PATH="$P/bin:$PATH" unshare -r bash "$P/instalar.sh" "$@" >> "$P/saida" 2>&1
}
confere() { "$@" >/dev/null 2>&1 || { echo "    falhou: $*"; R=1; }; }
nega() { "$@" >/dev/null 2>&1 && { echo "    devia ter falhado: $*"; R=1; }; }
le() { MODEM=$MODEM python3 -I "$REPO/testes/edl_falso.py" r "$1" "$2" >/dev/null; }
intacto() { [ ! -e "$MODEM/gravacoes" ] && cmp "$MODEM/emmc.bin" "$MODEM/original.bin"; }
radio_igual() { # o radio gravado e o do proprio modem
	local n a t
	liga "$MODEM"
	while read -r n a t; do
		case " fsc fsg modemst1 modemst2 modem persist sec " in *" $n "*) ;; *) continue ;; esac
		le "$n" "$MODEM/p.bin" && cmp -n $((0x$t)) -i "0:$((0x$a))" "$MODEM/p.bin" "$MODEM/original.bin" || return 1
	done < "$REPO/ferramentas/particoes-originais.txt"
}
sistema_igual() {
	liga "$MODEM"; local f
	for f in boot:"$(echo "$REPO"/firmware/*-squashfs-boot.img)" rootfs:"$(echo "$REPO"/firmware${1:-}/*-squashfs-system.img)" recovery:"$REPO/firmware/recovery-jz08c-v40.img"; do
		le "${f%%:*}" "$MODEM/p.bin" && cmp -n "$(stat -c %s "${f#*:}")" "$MODEM/p.bin" "${f#*:}" || return 1
	done
}
estado_e() { [ "$(cat "$P"/backups/*/estado)" = "$1" ]; }
SEM_ACESSO='sim\n\n'

caso_instala() {
	roda 'sim\nsenha do painel\nsenha do painel\nsenha wifi 1\nsenha wifi 1\nCasa do Ze\n'; confere [ $? = 0 ]
	confere estado_e instalado; confere radio_igual; confere sistema_igual
	confere grep -qx "senha do painel" "$MODEM/senha"
	confere grep -qx "wireless.default_radio0.key=senha wifi 1" "$MODEM/uci"
	confere grep -qx "wireless.default_radio0.ssid=Casa do Ze" "$MODEM/uci"
	nega grep -q "senha wifi 1" "$P/saida"
	confere grep -q "terminou bem" "$P"/trabalho/registros/*/instalador.log
	nega grep -rq "senha wifi 1" "$P/trabalho/registros"
	# atualizar mantem as configuracoes
	liga "$MODEM"; le rootfs_data "$MODEM/antes.bin"; liga "$MODEM"
	roda 'sim\n' --atualizar; confere [ $? = 0 ]
	confere sistema_igual; liga "$MODEM"; le rootfs_data "$MODEM/depois.bin"; confere cmp "$MODEM/antes.bin" "$MODEM/depois.bin"
	# instalar por cima de um OpenWrt e recusado
	liga "$MODEM"; roda "$SEM_ACESSO"; nega [ $? = 0 ]
	# volta ao Android, com uma queda no meio
	liga "$MODEM"; echo "wf tudo" > "$MODEM/falhas"; roda 'sim\n' --voltar-android; nega [ $? = 0 ]
	liga "$MODEM"; roda 'sim\n' --voltar-android; confere [ $? = 0 ]
	confere cmp "$MODEM/emmc.bin" "$MODEM/original.bin"
}
caso_vpn() { # a queda no meio e retomada com a mesma opcao
	echo "w rootfs" > "$MODEM/falhas"; roda "$SEM_ACESSO" --vpn; nega [ $? = 0 ]; liga "$MODEM"
	roda '\n' --vpn; confere [ $? = 0 ]; confere estado_e instalado; confere radio_igual; confere sistema_igual /vpn
	liga "$MODEM"; roda 'sim\n' --atualizar; confere [ $? = 0 ]; confere sistema_igual
	liga "$MODEM"; roda 'sim\n' --vpn --atualizar; confere [ $? = 0 ]; confere sistema_igual /vpn
	liga "$MODEM"; roda 'sim\n' --voltar-android --vpn; confere [ $? = 2 ]; confere sistema_igual /vpn
}
queda() { # comandos que derrubam o modem, um por tentativa
	local f
	for f in "$@"; do
		printf '%s\n' "$f" > "$MODEM/falhas"
		case $f in w\ modem*|w\ sec|w\ fs*|w\ persist) printf '%s\n%s\n%s\n' "$f" "$f" "$f" > "$MODEM/falhas" ;; esac
		roda "$SEM_ACESSO"; nega [ $? = 0 ]; confere estado_e gravando
		liga "$MODEM"
	done
	roda '\n' --atualizar; nega [ $? = 0 ]
	liga "$MODEM"; roda '\n'; confere [ $? = 0 ]
	confere estado_e instalado; confere radio_igual; confere sistema_igual
}
caso_queda_inicio() { queda "ws 0" "ws $((7634944 - 33))" "w aboot" "w sbl1"; }
caso_queda_radio() { queda "w fsc" "w modemst2" "w sec"; }
caso_queda_fim() { queda "w boot" "w rootfs" "w recovery"; }
caso_sem_desligar() { # a queda foi no script; o modem segue em EDL e nao se identifica de novo
	echo "w tz" > "$MODEM/falhas"; roda "$SEM_ACESSO"; nega [ $? = 0 ]
	roda '\n'; confere [ $? = 0 ]; confere radio_igual; confere sistema_igual
}
caso_outro_modem() { # a instalacao de um modem parou; ligam outro
	echo "w rpm" > "$MODEM/falhas"; roda "$SEM_ACESSO"; nega [ $? = 0 ]
	local a=$MODEM; export MODEM=$a-b; novo_modem "$MODEM" bbbb; cp --sparse=always "$MODEM/emmc.bin" "$MODEM/original.bin"
	roda "$SEM_ACESSO"; confere [ $? = 0 ]; confere radio_igual
}
recusa() { roda "$SEM_ACESSO"; nega [ $? = 0 ]; confere intacto; confere grep -q "$1" "$P/saida"; }
caso_cancela() { roda 'nao\n'; nega [ $? = 0 ]; confere intacto; }
caso_leitura_ruim() { echo "rf ruido" > "$MODEM/falhas"; recusa "leituras são diferentes"; }
caso_outro_chip() { echo "009000e1 $PK aaaa" > "$MODEM/chip"; recusa "não é o MSM8916"; }
caso_secure_boot() { echo "007050e1 ${PK/cc/dd} aaaa" > "$MODEM/chip"; recusa "secure boot"; }
caso_outras_particoes() {
	sed -i 's/^sbl1 8000000/sbl1 8000200/' "$P/ferramentas/particoes-originais.txt"
	(cd "$P" && find firmware ferramentas instalar.sh -type f -print0 | xargs -0 sha256sum > SHA256SUMS); recusa "partições não são"
}
caso_radio_vazio() {
	local n a t
	while read -r n a t; do case $n in modemst*|fsg) dd if=/dev/zero of="$MODEM/emmc.bin" bs=512 seek=$((0x$a / 512)) count=$((0x$t / 512)) conv=notrunc status=none ;; esac
	done < "$REPO/ferramentas/particoes-originais.txt"
	cp --sparse=always "$MODEM/emmc.bin" "$MODEM/original.bin"; recusa "rádio estão vazios"
}
caso_outra_revisao() {
	sed -i 's/^DTB_V40=.*/DTB_V40=outra/' "$P/instalar.sh"
	(cd "$P" && find firmware ferramentas instalar.sh -type f -print0 | xargs -0 sha256sum > SHA256SUMS)
	roda 'JZ08C_V50\nsim\n'; nega [ $? = 0 ]; confere intacto
	liga "$MODEM"; roda 'JZ08C_V40_20250423\nsim\n\n'; confere [ $? = 0 ]; confere radio_igual
}
caso_arquivo_alterado() { echo x >> "$P/firmware/gravador.sh"; recusa "faltando ou alterado"; }

todos=$(declare -F | sed -n 's/^declare -f caso_//p')
export PORTA=${PORTA:-18080}
python3 -I -m http.server --bind 127.0.0.1 --directory "$T" $PORTA >/dev/null 2>&1 & W=$!
erros=0
for c in ${*:-$todos}; do
	P=$T/$c; export MODEM=$P/modem; R=0
	novo_modem "$MODEM" aaaa; cp --sparse=always "$MODEM/emmc.bin" "$MODEM/original.bin"; copia "$P"
	"caso_$c"
	if [ $R = 0 ]; then echo "ok      $c"; else echo "FALHOU  $c"; tail -n 25 "$P/saida" | sed 's/^/        /'; erros=$((erros+1)); fi
	rm -rf "${P:?}"
done
kill $W; [ $erros = 0 ]
