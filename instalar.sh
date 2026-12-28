#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Instalador do OpenWrt para a MiFi JZ08C V40 (vendida como MF800).
# Tudo o que ele usa esta nesta pasta; nada e baixado da internet.
set -uo pipefail

RAIZ=$(cd "$(dirname "$(readlink -f "$0")")" && pwd) || exit 1
FW=$RAIZ/firmware
SISTEMA=$FW   # pasta da imagem do sistema; com --vpn, passa a ser $FW/vpn
VARIANTE="sem VPN"
FERR=$RAIZ/ferramentas
BACKUPS=$RAIZ/backups
TRAB=$RAIZ/trabalho
USBSYS=/sys/bus/usb/devices

PLACA=jz08c-v40
SETORES=7634944
HWID=007050e1
# Chave padrao da Qualcomm: indica placa sem secure boot. Com outra chave, o modem nao ligaria mais.
PK_ABERTA=cc3153a80293939b90d02d3bf8b23e0292e452fef662c74998421adad42a380f
# Device tree do firmware original da JZ08C_V40_20250423
DTB_V40=5119ed2a4f2c0868ff05fe8f59bd89e207215c0d341f287feb43f53a64ca662d
RADIO="fsc fsg modemst1 modemst2 modem persist sec"
IP=192.168.8.1
B=""

azul=$'\e[1;34m'; verde=$'\e[1;32m'; amarelo=$'\e[1;33m'; verm=$'\e[1;31m'; fim=$'\e[0m'
[ -t 1 ] || { azul=; verde=; amarelo=; verm=; fim=; }
# Tudo o que aparece por aqui vai tambem para o registro, com a hora. Senhas nunca passam por aqui.
REG=""; T_PASSO=""; T_INICIO=$SECONDS
anota() { [ -z "$REG" ] || printf '%(%H:%M:%S)T %s\n' -1 "$*" >> "$REG/instalador.log"; }
tempo() { local t=$((SECONDS - $1)); if [ $t -ge 60 ]; then echo "$((t / 60)) min $((t % 60)) s"; else echo "$t s"; fi; }
fim_passo() { [ -z "$T_PASSO" ] || anota "   (etapa: $(tempo "$T_PASSO"))"; T_PASSO=""; }
passo() { fim_passo; T_PASSO=$SECONDS; printf '\n%s== [%(%H:%M)T] %s%s\n' "$azul" -1 "$*" "$fim"; anota "== $*"; }
ok()    { printf '%s ok %s %s\n' "$verde" "$fim" "$*"; anota " ok  $*"; }
aviso() { printf '%s  ! %s %s\n' "$amarelo" "$fim" "$*"; anota "  !  $*"; }
para()  {
	printf '\n%sPAREI:%s %s\n' "$verm" "$fim" "$*" >&2; anota "PAREI: $*"; fim_passo
	[ -z "$REG" ] || echo "O que aconteceu está registrado em $REG/instalador.log" >&2
	exit 1
}

ajuda() {
	cat <<'EOF'
Uso: ./instalar.sh [opção] [--vpn]

  (sem opção)       instala o OpenWrt; se uma instalação parou no meio, continua
  --backup          só faz o backup completo, sem gravar nada
  --atualizar       grava a versão desta pasta e mantém as configurações
  --voltar-android  devolve o sistema original a partir de um backup
  --verificar       confere os arquivos e o ambiente, sem usar o modem
  --ajuda           mostra este texto

  --vpn             usa a imagem que já traz WireGuard e Tailscale. Vale na
                    instalação e com --atualizar
EOF
}

# --- ambiente ---------------------------------------------------------------

verifica_ambiente() {
	passo "Conferindo o ambiente"
	[ "$(uname -s)" = Linux ] || para "este instalador só funciona no Linux."
	case $(uname -m) in
		x86_64|aarch64) ;;
		*) para "computador $(uname -m) não suportado: use um Linux de 64 bits (x86_64 ou arm64)." ;;
	esac
	local c falta=""
	for c in python3 cmp diff dd od sha256sum find sed awk stat mktemp timeout stdbuf flock; do
		command -v "$c" >/dev/null || falta="$falta $c"
	done
	[ -z "$falta" ] || para "faltam programas neste computador:$falta"
	python3 -c 'import sys; sys.exit(sys.version_info < (3, 10))' || para "é preciso Python 3.10 ou mais novo."
	python3 -c 'import ctypes.util, sys; sys.exit(not ctypes.util.find_library("usb-1.0"))' ||
		para "falta a biblioteca libusb. No Debian/Ubuntu ela se chama libusb-1.0-0; no Fedora, libusb1; no Arch, libusb."
	ok "programas encontrados"
}

verifica_arquivos() {
	passo "Conferindo os arquivos do instalador"
	(cd "$RAIZ" && sha256sum --quiet -c SHA256SUMS) ||
		para "há arquivo faltando ou alterado. Clone o repositório de novo."
	ok "imagens e ferramentas íntegras"
}

prepara_ferramentas() {
	rm -rf "${TRAB:?}/python" "${TRAB:?}/bin" "${TRAB:?}/tmp"
	mkdir -p "$TRAB/python" "$TRAB/bin" "$TRAB/tmp" "$BACKUPS" || para "não consegui criar as pastas de trabalho."
	chmod 700 "$BACKUPS" "$TRAB"
	python3 -I - "$FERR/python" "$TRAB/python" "$(uname -m)" <<'EOF' || para "não consegui preparar as bibliotecas Python."
import glob, os, sys, tarfile, zipfile
origem, destino, maquina = sys.argv[1:]
for w in glob.glob(origem + "/*.whl"):
    if "none-any" in w or maquina in w:
        zipfile.ZipFile(w).extractall(destino)
with tarfile.open(glob.glob(origem + "/docopt-*.tar.gz")[0]) as t:
    m = next(x for x in t.getmembers() if x.name.endswith("/docopt.py"))
    open(os.path.join(destino, "docopt.py"), "wb").write(t.extractfile(m).read())
EOF
	# "edl" usado pelo gravador. O reset fica para o final, depois da conferencia.
	cat > "$TRAB/bin/edl" <<EOF
#!/bin/bash
[ "\$1" = reset ] && { echo "reinício adiado para depois da conferência"; exit 0; }
export PYTHONPATH="$TRAB/python" PYTHONWARNINGS=ignore PYTHONDONTWRITEBYTECODE=1
exec python3 -s "$FERR/edl/edl.py" "\$@" --memory=emmc
EOF
	cat > "$TRAB/bin/unzip" <<'EOF'
#!/bin/bash
# unzip minimo: so o que o gravador usa (unzip -q -j -d PASTA ARQUIVO "*.mbn")
exec python3 -I -c '
import os, sys, zipfile
z = zipfile.ZipFile(sys.argv[2])
for n in z.namelist():
    if n.endswith(".mbn"):
        open(os.path.join(sys.argv[1], os.path.basename(n)), "wb").write(z.read(n))
' "$4" "$5"
EOF
	chmod 755 "$TRAB/bin/edl" "$TRAB/bin/unzip"
	export PATH="$TRAB/bin:$PATH" TMPDIR="$TRAB/tmp"
}

# --- modo EDL ---------------------------------------------------------------

usb_tem() { # vendor[:produto]
	local d v p
	for d in "$USBSYS"/*/idVendor; do
		[ -r "$d" ] || continue
		v=$(cat "$d" 2>/dev/null); p=$(cat "${d%Vendor}Product" 2>/dev/null)
		case "$1" in "$v"|"$v:$p") return 0 ;; esac
	done
	return 1
}

espera_edl() { # segundos
	local i
	for ((i = 0; i < $1; i++)); do
		usb_tem 05c6:9008 && { sleep 2; return 0; }
		sleep 1
	done
	return 1
}

entra_em_edl() {
	passo "Procurando o modem"
	if usb_tem 05c6:9008; then ok "modem em modo EDL"; return; fi
	if usb_tem 05c6; then
		echo "Android encontrado. Pedindo para reiniciar em modo EDL..."
		# 9>&-: o adb deixa um servidor aberto, que nao pode herdar a trava deste script
		if command -v adb >/dev/null; then timeout 20 adb reboot edl >/dev/null 2>&1 9>&-
		else PYTHONPATH="$TRAB/python" timeout 30 python3 -s -B "$FERR/adb_edl.py"; fi
		espera_edl 30 && { ok "modem em modo EDL"; return; }
	fi
	cat <<EOF

O modem não está em modo EDL. Ligue-o direto no computador, com a bateria
colocada e um cabo que passe dados, e escolha o caso:

  - Android original: espere ligar por completo e rode este script de novo.
  - OpenWrt já instalado: em outro terminal, rode
        ssh root@$IP reboot-edl

Esperando o modo EDL por 3 minutos (Ctrl+C cancela)...
EOF
	espera_edl 180 || para "o modem não entrou em modo EDL. Nada foi gravado."
	ok "modem em modo EDL"
}

# Roda uma leitura ou gravacao longa e mostra o andamento, que o edl escreve no registro.
com_andamento() { # registro, comando...
	local reg=$1 pid txt; shift
	"$@" > "$reg" 2>&1 </dev/null &
	pid=$!
	local ini=$SECONDS
	# em segundo plano o edl ignora o Ctrl+C; sem isto ele seguiria sozinho
	trap 'kill "$pid" 2>/dev/null; wait "$pid"; para "interrompido."' INT TERM
	if [ -t 1 ]; then
		while kill -0 "$pid" 2>/dev/null; do
			txt=$(tail -c 400 "$reg" 2>/dev/null | tr '\r' '\n' |
				sed -nE 's/.* ([0-9]+)\.[0-9]% .*, ([0-9hms:]*) ?left\).*/\1% (faltam \2)/p' | tail -n 1)
			printf '\r    %-40s' "$txt"
			sleep 1
		done
		printf '\r%-46s\r' ""
	fi
	wait "$pid"; txt=$?
	trap - INT TERM
	anota "     $(basename "$reg" .log): $(tempo "$ini"), saída $txt"
	return $txt
}

# Le a tabela de particoes. Na primeira conversa depois de entrar em EDL o chip tambem se
# identifica; guardamos isso porque as conversas seguintes nao repetem.
le_modem() {
	echo "Identificando o modem (pode levar uns 2 minutos)..."
	GPT=$(timeout 180 edl printgpt 2>&1 | sed 's/\x1b\[[0-9;]*m//g')
	grep -q '^Total disk size' <<<"$GPT" ||
		para "não consegui ler o modem. Desligue-o, ligue, e rode de novo. Nada foi gravado agora."
	if grep -q 'HWID:' <<<"$GPT"; then
		sed -nE 's/.*MSM_ID:0x([0-9a-f]+).*/hwid=\1/p; s/^PK_HASH: *0x([0-9a-f]+).*/pk=\1/p; s/^Serial: *0x([0-9a-f]+).*/serial=\1/p' \
			<<<"$GPT" > "$TRAB/chip"
	fi
	[ -s "$TRAB/chip" ] ||
		para "o modem já estava em EDL aberto por outro programa e não se identificou. Desligue-o, ligue e rode de novo."
	CHIP_HWID=$(sed -n 's/^hwid=//p' "$TRAB/chip")
	CHIP_PK=$(sed -n 's/^pk=//p' "$TRAB/chip")
	CHIP_SERIAL=$(sed -n 's/^serial=//p' "$TRAB/chip")
	[ "$CHIP_HWID" = "$HWID" ] || para "o chip não é o MSM8916 esperado (li ${CHIP_HWID:-nada}). Nada foi gravado."
	[ -n "$CHIP_SERIAL" ] || para "não consegui ler o número do chip. Nada foi gravado."
}

campo() { sed -n "s/^$1:[[:space:]].*$2 0x\([0-9a-fA-F]*\),.*/\1/p" <<<"$GPT" | head -n 1; }
setores_do_modem() { local s; s=$(sed -n 's/.*sectors:0x\([0-9a-fA-F]*\).*/\1/p' <<<"$GPT" | tail -n 1); echo $((0x${s:-0})); }
eh_openwrt() { [ -n "$(campo rootfs Offset)" ]; }

# Compara nome, posicao e tamanho das 27 particoes com o Android original desta placa.
layout_original() {
	diff <(sed -nE 's/^([A-Za-z0-9_]+): +Offset 0x0*([0-9a-f]+), Length 0x0*([0-9a-f]+),.*/\1 \2 \3/p' <<<"$GPT") \
		"$FERR/particoes-originais.txt" >/dev/null
}

confere_placa_android() {
	passo "Identificando a placa"
	eh_openwrt && para "este modem já tem OpenWrt. Para trocar a versão, use --atualizar."
	[ "$(setores_do_modem)" = "$SETORES" ] || para "a memória tem $(setores_do_modem) setores; a JZ08C V40 tem $SETORES. Nada foi gravado."
	layout_original || para "as partições não são as da JZ08C V40. Nada foi gravado."
	[ "$CHIP_PK" = "$PK_ABERTA" ] || para "esta placa parece ter secure boot, e o OpenWrt não ligaria nela. Nada foi gravado."
	ok "chip, memória e partições iguais aos da JZ08C V40"
}

dtb_original() { # arquivo do backup completo
	python3 -I - "$1" <<'EOF'
import hashlib, struct, sys
with open(sys.argv[1], "rb") as f:
    f.seek(0xC18C000)
    d = f.read(0x1000000)
i = d.find(b"\xd0\x0d\xfe\xed")
if i >= 0:
    print(hashlib.sha256(d[i:i + struct.unpack(">I", d[i + 4:i + 8])[0]]).hexdigest())
EOF
}

confere_firmware_original() {
	[ "$(dtb_original "$B/android-completo.bin")" = "$DTB_V40" ] && { ok "firmware original reconhecido: JZ08C V40"; return; }
	aviso "o firmware original não é o mesmo da placa usada nos testes."
	echo "Pode ser outra revisão. Abra o modem e veja o texto impresso perto da antena."
	echo "Se não for JZ08C_V40, pare: a imagem não serve."
	local r
	read -r -p "Digite o texto da placa exatamente como está: " r || r=""
	[[ "$r" =~ ^JZ08C_V40(_[0-9]{8})?$ ]] || para "a placa não foi confirmada como JZ08C_V40. O backup ficou em $B; nada foi gravado."
}

# --- backup -----------------------------------------------------------------

estado() { echo "$1" > "$B/estado" || para "não consegui escrever em $B."; }

vazio() { # arquivo so com um mesmo byte
	python3 -I -c 'import sys; sys.exit(len(set(open(sys.argv[1], "rb").read())) > 1)' "$1"
}

espaco() { # GB
	local livre; livre=$(df -Pk "$BACKUPS" | awk 'NR==2 {print int($4/1024/1024)}')
	[ "$livre" -ge "$1" ] || para "são necessários $1 GB livres e aqui há $livre GB."
}

faz_backup() {
	passo "Backup completo (leva uns 15 minutos)"
	espaco 9
	B=$BACKUPS/$(date +%Y-%m-%d_%H%M%S); mkdir -p "$B/radio" || para "não consegui criar $B"
	estado incompleto
	cp "$TRAB/chip" "$B/chip"; printf '%s\n' "$GPT" > "$B/particoes.txt"
	local n p tam=$((SETORES * 512)) ini len
	for n in 1 2; do
		echo "Leitura $n de 2..."
		com_andamento "$REG/leitura-$n.log" edl rf "$B/leitura-$n.bin"
		[ "$(stat -c %s "$B/leitura-$n.bin" 2>/dev/null)" = "$tam" ] ||
			para "a leitura $n falhou ou veio incompleta (detalhes em $REG/leitura-$n.log). Nada foi gravado."
	done
	cmp "$B/leitura-1.bin" "$B/leitura-2.bin" || para "as duas leituras são diferentes. Troque o cabo ou a porta USB. Nada foi gravado."
	mv "$B/leitura-1.bin" "$B/android-completo.bin" && rm "$B/leitura-2.bin"
	ok "duas leituras iguais"

	passo "Backup separado do rádio (IMEI e calibração)"
	for p in $RADIO; do
		edl r "$p" "$B/radio/$p.bin" >> "$REG/radio.log" 2>&1 </dev/null
		ini=$((0x$(campo "$p" Offset))); len=$((0x$(campo "$p" Length)))
		[ "$(stat -c %s "$B/radio/$p.bin" 2>/dev/null)" = "$len" ] || para "não consegui ler '$p'. Nada foi gravado."
		cmp -n "$len" -i "$ini:0" "$B/android-completo.bin" "$B/radio/$p.bin" || para "'$p' não bate com o backup completo. Nada foi gravado."
	done
	if vazio "$B/radio/modemst1.bin" && vazio "$B/radio/modemst2.bin" && vazio "$B/radio/fsg.bin"; then
		para "os dados do rádio estão vazios neste modem. Sem eles não há IMEI para devolver. Nada foi gravado."
	fi
	(cd "$B" && sha256sum android-completo.bin radio/*.bin > SHA256SUMS) || para "não consegui registrar as somas do backup."
	sync
	estado pronto
	ok "backup em $B"
	aviso "ele contém o IMEI deste modem: guarde uma cópia em outro lugar e não publique."
}

confere_backup() {
	(cd "$B" && sha256sum --quiet -c SHA256SUMS) || para "o backup $B está danificado."
}

# --- gravacao ---------------------------------------------------------------

prepara_gravacao() {
	rm -rf "${TRAB:?}/gravacao"; mkdir -p "$TRAB/gravacao" || para "não consegui criar a pasta de gravação."
	find "$FW" -maxdepth 1 -type f -exec cp -t "$TRAB/gravacao/" {} + &&
		cp "$SISTEMA"/*-squashfs-system.img "$TRAB/gravacao/" || para "não consegui copiar as imagens."
}

grava() { # argumentos do gravador
	(cd "$TRAB/gravacao" && bash ./gravador.sh --yes --board "$PLACA" --device-name "$PLACA" "$@") </dev/null 2>&1 |
		tee -a "$REG/gravacao.log" | stdbuf -oL tr '\r' '\n' | grep --line-buffered -E '^(===|\[[-+!*]\]|    )'
	return "${PIPESTATUS[0]}"
}

confere_particao() { # particao arquivo
	local t="$TRAB/tmp/conferencia.bin" n
	rm -f "$t"; n=$(stat -c %s "$2") || return 1
	edl r "$1" "$t" >> "$REG/conferencia.log" 2>&1 </dev/null
	if [ "$(stat -c %s "$t" 2>/dev/null || echo 0)" -ge "$n" ] && cmp -s -n "$n" "$t" "$2"; then
		ok "$1"; rm -f "$t"; return 0
	fi
	aviso "$1 está diferente"; rm -f "$t"; return 1
}

confere_sistema() {
	local e=0
	confere_particao boot "$FW"/*-squashfs-boot.img || e=1
	confere_particao rootfs "$SISTEMA"/*-squashfs-system.img || e=1
	confere_particao recovery "$FW/recovery-$PLACA.img" || e=1
	return $e
}

reinicia() {
	PYTHONPATH="$TRAB/python" PYTHONWARNINGS=ignore timeout 60 python3 -s -B "$FERR/edl/edl.py" reset >> "$REG/conferencia.log" 2>&1 </dev/null
	rm -f "$TRAB/chip"
	local i
	for ((i = 0; i < 15; i++)); do usb_tem 05c6:9008 || return 0; sleep 1; done
	aviso "o modem não reiniciou sozinho: segure o botão de ligar por 20 segundos ou retire e recoloque a bateria."
}

confirma() {
	local r; read -r -p "$1 Digite sim para continuar: " r || r=""
	[ "$r" = sim ] || para "cancelado. Nada foi gravado."
}

grava_e_confere() {
	local f e=0 mbn
	confere_backup
	prepara_gravacao
	mkdir "$TRAB/gravacao/saved" && cp "$B"/radio/*.bin "$TRAB/gravacao/saved/" || para "não consegui copiar o backup do rádio."
	# Diz ao gravador que este backup do radio e o bom. Sem isso, ao retomar depois de uma
	# queda, ele leria o radio ainda sem restaurar e descartaria o backup verdadeiro.
	: > "$TRAB/gravacao/saved/.restore-in-progress"
	estado gravando

	passo "Gravando. Não desconecte o cabo"
	grava --mode migrate || para "a gravação parou no meio. O backup está seguro em $B.
Rode ./instalar.sh de novo: ele continua daqui. Se o modem não responder, desligue e ligue antes."

	passo "Lendo de volta para conferir"
	mbn=$(mktemp -d); "$TRAB/bin/unzip" -q -j -d "$mbn" "$FW"/*-firmware.zip
	for f in sbl1 rpm tz hyp aboot; do confere_particao "$f" "$mbn/$f.mbn" || e=1; done
	for f in $RADIO; do confere_particao "$f" "$B/radio/$f.bin" || e=1; done
	confere_sistema || e=1
	[ $e = 0 ] || para "algo gravado não confere. Não reinicie o modem: rode ./instalar.sh de novo para regravar."
	estado instalado
	ok "tudo gravado e conferido, com o IMEI e a calibração deste modem"
}

# --- primeiro acesso --------------------------------------------------------

ssh_modem() { # ainda sem senha; a chave do modem e nova a cada instalacao
	ssh -F /dev/null -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR \
		-o PreferredAuthentications=none -o ConnectTimeout=5 "root@$IP" "$@"
}

# Alguns computadores nao configuram sozinhos a rede que o modem cria no cabo USB.
rede_do_modem() {
	local d
	for d in /sys/class/net/*; do
		grep -qs 'PRODUCT=1d6b/104/' "$d/device/uevent" || continue
		d=${d##*/}
		ip -4 addr show dev "$d" | grep -q "inet ${IP%.*}." && return
		ip link set "$d" up && ip addr add "${IP%.*}.50/24" dev "$d" &&
			aviso "este computador não configurou a rede do modem ($d); dei a ela um endereço temporário."
		return
	done
}

espera_painel() {
	local i
	for ((i = 0; i < 60; i++)); do
		[ $((i % 10)) = 9 ] && command -v ip >/dev/null && rede_do_modem
		timeout 3 bash -c "exec 3<>/dev/tcp/$IP/80" 2>/dev/null && return 0
		sleep 2
	done
	return 1
}

le_senha() { # variavel, texto; em branco = desistir
	local a b
	while :; do
		read -r -s -p "$2: " a || return 1; echo
		[ -z "$a" ] && return 1
		if [ ${#a} -lt 8 ] || [ ${#a} -gt 63 ] || printf %s "$a" | LC_ALL=C grep -q '[^ -~]'; then
			echo "Use de 8 a 63 caracteres, sem acentos."; continue
		fi
		read -r -s -p "Repita: " b || return 1; echo
		[ "$a" = "$b" ] && { printf -v "$1" %s "$a"; return 0; }
		echo "As duas não são iguais."
	done
}

pelo_painel() {
	echo "Com o cabo USB ligado, abra http://$IP (usuário root, sem senha)."
	echo "Crie a senha em Sistema > Administração e ponha uma no Wi-Fi em Rede > Wi-Fi."
	aviso "até lá, a rede \"OpenWrt\" e o painel ficam abertos para quem estiver por perto."
}

primeiro_acesso() {
	passo "Ligando o OpenWrt (o primeiro início leva uns 2 minutos)"
	espera_painel || { aviso "o painel ainda não respondeu. Espere mais um pouco."; pelo_painel; return; }
	ok "painel em http://$IP (pelo cabo USB, usuário root)"
	local senha_p="" senha_w="" nome=""
	if ! command -v ssh >/dev/null || [[ "$(ssh_modem cat /tmp/sysinfo/board_name 2>/dev/null </dev/null)" != $PLACA* ]]; then
		pelo_painel; return
	fi
	echo; echo "O painel e o Wi-Fi estão abertos, sem senha. Crie as duas agora, ou aperte Enter para fazer pelo painel."
	le_senha senha_p "Senha do painel (mínimo 8)" || { pelo_painel; return; }
	if le_senha senha_w "Senha do Wi-Fi (mínimo 8)"; then
		read -r -p "Nome da rede Wi-Fi [MiFi]: " nome || nome=""
		nome=${nome:-MiFi}; nome=${nome:0:32}
	fi
	# As senhas vao pela entrada padrao, para nao aparecerem na lista de processos.
	if printf '%s\n' "$senha_p" "$nome" "$senha_w" | ssh_modem '
		IFS= read -r p; IFS= read -r n; IFS= read -r k
		if [ -n "$k" ]; then
			i=0
			until uci -q get wireless.default_radio0 >/dev/null; do
				i=$((i+1)); [ $i -gt 60 ] && exit 1; sleep 2
			done
			uci set wireless.default_radio0.ssid="$n"
			uci set wireless.default_radio0.encryption=psk2
			uci set wireless.default_radio0.key="$k"
			uci set wireless.default_radio0.ieee80211w=0
			uci set wireless.default_radio0.disabled=0
			uci set wireless.radio0.disabled=0
			uci commit wireless || exit 1
			wifi reload
		fi
		printf "%s\n%s\n" "$p" "$p" | passwd root >/dev/null 2>&1'; then
		ok "senha do painel criada"
		if [ -n "$senha_w" ]; then ok "Wi-Fi \"$nome\" com senha"
		else aviso "o Wi-Fi \"OpenWrt\" continua aberto: ponha uma senha em Rede > Wi-Fi no painel."; fi
	else
		aviso "não consegui configurar daqui."; pelo_painel
	fi
}

# --- opcoes -----------------------------------------------------------------

# Procura uma instalacao deste mesmo chip que parou depois de comecar a gravar.
acha_interrompida() {
	local d
	for d in "$BACKUPS"/*/; do
		[ "$(cat "$d/estado" 2>/dev/null)" = gravando ] || continue
		[ "$(sed -n 's/^serial=//p' "$d/chip")" = "$CHIP_SERIAL" ] && { B=${d%/}; return 0; }
	done
	return 1
}

instala() {
	entra_em_edl; le_modem
	if acha_interrompida; then
		passo "Continuando a instalação interrompida"
		echo "Usando o backup deste modem: $B"
		echo "Imagem: $VARIANTE."
	else
		confere_placa_android
		faz_backup
		confere_firmware_original
		passo "Tudo pronto para gravar"
		echo "O Android será apagado e o OpenWrt entrará no lugar. O backup permite voltar."
		echo "Imagem: $VARIANTE."
		confirma "Quer gravar?"
	fi
	grava_e_confere
	reinicia
	primeiro_acesso
}

so_backup() {
	entra_em_edl; le_modem
	confere_placa_android
	faz_backup
	reinicia
}

atualiza() {
	entra_em_edl; le_modem
	passo "Conferindo o OpenWrt instalado"
	acha_interrompida && para "a instalação deste modem parou no meio. Rode ./instalar.sh sem opções para terminar."
	eh_openwrt || para "este modem não tem OpenWrt. Rode ./instalar.sh sem opções."
	edl r boot "$TRAB/tmp/boot.bin" >> "$REG/conferencia.log" 2>&1 </dev/null
	eh_boot_v40 "$TRAB/tmp/boot.bin" || para "o OpenWrt instalado não é o da JZ08C V40. Nada foi gravado."
	ok "OpenWrt da JZ08C V40"
	echo "Imagem: $VARIANTE."
	[ "$SISTEMA" != "$FW" ] || echo "Se este modem usa a imagem com VPN, cancele e rode de novo com --vpn; senão ele perde o WireGuard e o Tailscale."
	confirma "As configurações serão mantidas."
	prepara_gravacao
	passo "Gravando. Não desconecte o cabo"
	grava --mode update --keep-config || para "a gravação parou no meio. Rode ./instalar.sh --atualizar de novo."
	passo "Lendo de volta para conferir"
	confere_sistema || para "algo não confere. Não reinicie o modem: rode ./instalar.sh --atualizar de novo."
	reinicia
	ok "atualizado. O painel volta em uns 2 minutos, no mesmo endereço de antes"
}

# O kernel vai comprimido na imagem, com o device tree da placa no fim.
eh_boot_v40() {
	python3 -I - "$1" "$PLACA" <<'EOF'
import struct, sys, zlib
d = open(sys.argv[1], "rb").read()
nome = sys.argv[2].encode()
if d[:8] != b"ANDROID!":
    sys.exit(1)
tam, pag = struct.unpack("<I", d[8:12])[0], struct.unpack("<I", d[36:40])[0]
k = d[pag:pag + tam]
if nome not in k:
    z = zlib.decompressobj(31)
    k = z.decompress(k) + z.unused_data
sys.exit(nome not in k)
EOF
}

volta_android() {
	entra_em_edl; le_modem
	passo "Escolhendo o backup"
	local d; B=""
	for d in "$BACKUPS"/*/; do   # em ordem de data: o mais antigo e o sistema de fabrica
		[ -s "$d/android-completo.bin" ] && [ -s "$d/SHA256SUMS" ] || continue
		[ "$(sed -n 's/^serial=//p' "$d/chip")" = "$CHIP_SERIAL" ] && { B=${d%/}; break; }
	done
	[ -n "$B" ] || para "não há backup deste modem em $BACKUPS."
	echo "Backup deste modem: $B"
	espaco 5
	confere_backup; ok "backup íntegro"
	confirma "O OpenWrt e as configurações serão apagados."
	passo "Gravando o Android (uns 20 minutos). Não desconecte o cabo"
	com_andamento "$REG/android.log" edl wf "$B/android-completo.bin" ||
		para "a gravação parou. Rode ./instalar.sh --voltar-android de novo."
	passo "Lendo de volta para conferir"
	com_andamento "$REG/android-conferencia.log" edl rf "$TRAB/tmp/conferencia.bin"
	cmp "$TRAB/tmp/conferencia.bin" "$B/android-completo.bin" ||
		para "o gravado não confere com o backup. Não reinicie: rode ./instalar.sh --voltar-android de novo."
	rm -f "$TRAB/tmp/conferencia.bin"
	estado android
	reinicia
	ok "Android original de volta"
}

# --- inicio -----------------------------------------------------------------

OPCAO=""; VPN=""
for a in "$@"; do
	case "$a" in
		--vpn) VPN=1 ;;
		*) [ -z "$OPCAO" ] || { ajuda; exit 2; }; OPCAO=$a ;;
	esac
done
case "$OPCAO" in
	""|--backup|--atualizar|--voltar-android|--verificar) ;;
	-h|--ajuda|--help) ajuda; exit 0 ;;
	*) ajuda; exit 2 ;;
esac
if [ -n "$VPN" ]; then
	case "$OPCAO" in ""|--atualizar|--verificar) ;; *) ajuda; exit 2 ;; esac
	SISTEMA=$FW/vpn; VARIANTE="com WireGuard e Tailscale"
fi

verifica_ambiente
verifica_arquivos
[ "$OPCAO" = --verificar ] && { echo; ok "pronto para instalar"; exit 0; }

if [ "$(id -u)" != 0 ]; then
	command -v sudo >/dev/null || para "rode como root: o acesso USB ao modem precisa disso."
	echo; echo "O acesso USB ao modem precisa de permissão de administrador."
	exec sudo -- "$BASH" "$RAIZ/instalar.sh" "$@"
fi

mkdir -p "$TRAB" || para "não consegui criar $TRAB"
exec 9>"$TRAB/trava"; flock -n 9 || para "o instalador já está aberto em outro terminal."
# Os arquivos criados ficam no nome de quem chamou o sudo.
devolve_dono() { [ -z "${SUDO_UID:-}" ] || chown -R "$SUDO_UID:${SUDO_GID:-$SUDO_UID}" "$BACKUPS" "$TRAB" 2>/dev/null; }
trap devolve_dono EXIT
REG=$TRAB/registros/$(date +%Y-%m-%d_%H%M%S); mkdir -p "$REG" || para "não consegui criar $REG"
anota "instalar.sh ${OPCAO:-(instalar)}, imagem $(sed -n 's/^mifi-jz08c - //p' "$FW"/*.manifest) $VARIANTE, $(uname -srm)"
prepara_ferramentas

case "$OPCAO" in
	"") instala ;;
	--backup) so_backup ;;
	--atualizar) atualiza ;;
	--voltar-android) volta_android ;;
esac
fim_passo
anota "terminou bem em $(tempo "$T_INICIO")"
echo; echo "Tempo total: $(tempo "$T_INICIO"). Registro em $REG/instalador.log"
