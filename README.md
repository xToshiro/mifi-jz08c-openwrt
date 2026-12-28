# OpenWrt para a MiFi JZ08C V40 (MF800)

**Português** | [English](README.en.md)

Troca o Android da MiFi 4G chinesa por um OpenWrt enxuto, com painel próprio em português, gráficos e LEDs funcionando. Baixe o repositório e rode um script: ele faz o backup do seu modem, grava o sistema novo e mantém o IMEI e a calibração que já são dele.

![Visão geral do painel](docs/imagens/tela-visao-geral.png)

## Qual modem serve

Só a placa **JZ08C_V40_20250423**, a versão com LEDs e sem tela. O modelo é vendido como MF800, mas esse nome também aparece em modems com outra placa. Abra a tampa, tire a bateria e leia o texto impresso na placa.

| O aparelho | A etiqueta e o nome da placa |
|---|---|
| ![Modem](docs/imagens/modem.jpg) | ![Etiqueta](docs/imagens/placa-etiqueta.jpg) |
| ![Verso da placa](docs/imagens/placa-verso.jpg) | ![Frente da placa](docs/imagens/placa-frente.jpg) |

O script confere o chip, a trava de segurança, as partições e o firmware original. Se algo não bater, ele para antes de gravar. Se só a versão do firmware for diferente, ele pede que você digite o texto da placa.

## Instalar

Você precisa de um Linux de 64 bits com Python 3.10 ou mais novo, da biblioteca `libusb`, de 9 GB livres e de um cabo USB de dados. Tudo o que o instalador usa já está no repositório.

```bash
git clone https://github.com/xToshiro/mifi-jz08c-openwrt.git
cd mifi-jz08c-openwrt
./instalar.sh
```

Conecte o modem ligado, com a bateria dentro. O script:

1. confere o computador e os arquivos;
2. coloca o modem em modo de gravação (EDL) e identifica a placa;
3. copia a memória inteira duas vezes e compara as cópias;
4. guarda à parte o rádio, onde ficam o IMEI e a calibração;
5. pede que você digite `sim`;
6. grava o OpenWrt, devolve o rádio do próprio modem e lê tudo de volta para conferir;
7. reinicia e pede a senha do painel e a do Wi-Fi.

O painel fica em <http://192.168.8.1>, usuário `root`. O Wi-Fi nasce ligado com o nome `OpenWrt`.

**Crie as senhas logo.** Até lá, o painel e o Wi-Fi ficam abertos para quem estiver por perto. Se você pular essa parte no script, faça no painel: a senha dele em Sistema > Administração e a do Wi-Fi em Rede > Wi-Fi.

**Guarde a pasta `backups/` em outro lugar e não publique.** Ela contém o IMEI do seu modem e é o único caminho de volta ao Android.

### Outras opções

| Comando | O que faz |
|---|---|
| `./instalar.sh --verificar` | confere os arquivos e o ambiente, sem usar o modem |
| `./instalar.sh --backup` | só faz o backup |
| `./instalar.sh --atualizar` | grava a versão desta pasta e mantém as configurações |
| `./instalar.sh --voltar-android` | devolve o sistema original a partir do backup |
| `--vpn`, junto da instalação ou do `--atualizar` | usa a imagem [com WireGuard e Tailscale](#com-wireguard-e-tailscale) |

Até 28/12/2026, o `--atualizar` podia religar os serviços antigos de LED, que disputam os LEDs com os deste projeto. As imagens atuais não fazem mais isso, mas não desligam o que já foi religado. Se for o seu caso, desative uma vez `battery-led-monitor`, `modem-led-monitor` e `wifi-led-monitor` em Sistema > Inicialização e reinicie o modem.

Quem instalou a versão 1.0.0 e nunca mudou o endereço encontra o painel em <http://192.168.1.1>, e continua assim depois do `--atualizar`.

### Se parar no meio

Rode `./instalar.sh` de novo. Ele acha o backup daquele modem e continua. O modo EDL fica no chip, então o modem continua acessível pelo cabo mesmo sem sistema. Se ele não responder, segure o botão de ligar por 20 segundos ou retire e recoloque a bateria.

Se o OpenWrt já foi gravado mas não abre, há outra entrada: tire o cabo e a bateria, recoloque a bateria e conecte o cabo com o **Reset** apertado. O modem para em fastboot; rode `sudo fastboot oem edl` e depois o `./instalar.sh`. O `fastboot` vem do pacote de mesmo nome da sua distribuição.

### Registros

A tela mostra cada etapa com a hora e, nas demoradas, a porcentagem e o tempo que falta. O script também guarda tudo em `trabalho/registros/`, uma pasta por execução:

- `instalador.log`: o resumo, com a duração de cada etapa e o motivo de uma parada. Não leva senha nem IMEI, então é o arquivo certo para pedir ajuda.
- os outros arquivos: a saída completa do programa de gravação. Podem ter o número de série do chip; olhe antes de publicar.

## Com WireGuard e Tailscale

O repositório traz duas imagens. A normal vem sem VPN. A outra é a mesma, com o [WireGuard](https://www.wireguard.com) e o [Tailscale](https://tailscale.com) já instalados. Para usar essa, acrescente `--vpn`:

| Situação | Comando |
|---|---|
| Modem ainda com Android | `./instalar.sh --vpn` |
| Modem já com o OpenWrt deste projeto | `./instalar.sh --atualizar --vpn` |

O segundo comando mantém as configurações. Use sempre o `--vpn` ao atualizar: sem ele entra a imagem normal, e as VPNs somem.

- **WireGuard:** em Rede > Interfaces, clique em "Adicionar nova interface..." e escolha o protocolo WireGuard VPN. Ponha a interface em uma zona do firewall.
- **Tailscale:** vem desligado. Em Sistema > Inicialização, na linha `tailscale`, ative e depois clique em Iniciar. A conta entra em Serviços > Tailscale, na aba "Account Settings". Essa página está em inglês.

Com o Tailscale conectado, os aparelhos da sua conta alcançam o painel do modem. Crie a senha do painel antes.

Ligado e ainda sem conta, o Tailscale ocupou uns 35 MB de memória. Desligado, não usa nada. O gasto de bateria com ele ligado não foi medido.

## O que vem

- OpenWrt 25.12.6, kernel 6.12, sem serviços extras. Dá para instalar pacotes depois.
- Painel claro e escuro, no computador e no celular.
- Gráficos de bateria, temperatura, processador, tráfego, Wi-Fi e sinal da operadora.
- Registro de sinal e bateria a cada 2 minutos, para baixar em CSV. Ocupa até 8 MB e não se perde ao desligar.
- LEDs de sinal, Wi-Fi e bateria, com uma luz que vai e volta enquanto o modem liga ou desliga.
- Botão de ligar que desliga, reinicia e acorda o modem: veja [Botões](#botões).
- APNs da Vivo, Claro e TIM.
- Limite de carga da bateria.

| | |
|---|---|
| ![Login](docs/imagens/tela-login.png) | ![Bateria](docs/imagens/tela-bateria.png) |
| ![Sobre](docs/imagens/tela-sobre.png) | ![Tema claro](docs/imagens/tela-visao-geral-clara.png) |

<p>
  <img src="docs/imagens/tela-celular-login.png" width="260" alt="Login no celular">
  <img src="docs/imagens/tela-celular.png" width="260" alt="Visão geral no celular">
</p>

As telas usam dados inventados.

## Botões

| O que fazer | O que acontece |
|---|---|
| Segurar o botão de ligar por 3 segundos | começa a luz que vai e volta: pode soltar, o modem vai desligar |
| Dar dois toques rápidos nele, em menos de 1 segundo | reinicia |
| Dar um toque só | nada, para não desligar por acidente |
| Com o modem desligado, segurar até os LEDs acenderem | liga |

**No cabo ou no carregador é diferente.** O chip de energia desta placa religa o modem sozinho uns 30 segundos depois de um desligamento. Por isso, no cabo ele só dorme: apaga os LEDs, desliga o Wi-Fi e o 4G e continua carregando, com a luz da bateria piscando a cada 5 segundos enquanto carrega. A partir daí:

- um toque no botão liga de novo;
- tirar o cabo desliga de vez;
- o painel continua acessível pelo cabo.

Ligar um modem desligado na tomada também faz ele iniciar.

Não segure por 10 segundos ou mais: o chip de energia corta tudo e reinicia, sem fechar o sistema direito. Use isso só se o modem travar.

O botão **Reset**, no furo, é outro. Com o modem ligado, segure até começar a luz que vai e volta (5 segundos) e solte: isso **apaga as configurações e as senhas**, e ele volta como recém-instalado. Serve para quem esqueceu a senha. Um toque curto não faz nada.

Ligar o modem com o Reset apertado para em fastboot, com os LEDs apagados. Ele só sai de lá pelo computador, com `fastboot reboot`, ou tirando a bateria e o cabo.

## O que já foi testado

| Item | Situação |
|---|---|
| OpenWrt nesta placa: USB, Wi-Fi, bateria, LEDs, painel | funciona em um modem real |
| Backup, gravação e IMEI mantido | funciona em um modem real |
| `instalar.sh`: do Android ao OpenWrt, `--atualizar` e criação das senhas | funciona em um modem real |
| Queda no meio da gravação e outras falhas | só em modem simulado |
| A imagem desta versão | gravada em um modem real |
| Desligar, dormir no cabo e religar pelo botão | funciona em um modem real |
| Entrar em fastboot com o Reset e passar para EDL | funciona em um modem real |
| Dois toques para reiniciar e Reset para apagar as configurações | funcionam em um modem real |
| Internet com chip da operadora | funciona em um modem real, com chip da Claro no 4G |
| Volta ao Android (`--voltar-android`) | funciona em um modem real |
| Imagem com VPN: `--atualizar --vpn`, mantendo as configurações | funciona em um modem real |
| Imagem com VPN: `--vpn` a partir do Android | só em modem simulado |
| WireGuard: túnel com um notebook, pelo cabo USB | funciona em um modem real, a uns 100 Mbit/s |
| Tailscale: iniciar e continuar ligado ou desligado depois de reiniciar e atualizar | funciona em um modem real |
| Tailscale com uma conta, e VPN pelo 4G | não testado |

O modem não tem a banda 28 (700 MHz). Onde a operadora só usa essa banda, ele cai para 3G ou fica sem sinal.

Você grava por sua conta e risco. O projeto não tem garantia.

## Segurança

- Não há senha de fábrica, nem no painel nem no Wi-Fi: crie as duas logo no primeiro acesso.
- O modo de recuperação não pede senha. Quem tiver o modem na mão e um cabo consegue entrar nele.
- A atualização da chave de pacotes é manual: rode `apk-key-refresh` no modem se a instalação de pacotes reclamar da assinatura.

## Pastas

| Pasta | Conteúdo |
|---|---|
| `firmware/` | imagens prontas e o gravador; em `vpn/`, o sistema com WireGuard e Tailscale |
| `ferramentas/` | programa de gravação e bibliotecas, sem precisar instalar |
| `codigo/` | painel, serviços, alterações no projeto base e script para recompilar |
| `testes/` | modem simulado usado para testar o instalador |
| `docs/` | imagens e [detalhes da placa](docs/hardware.md) |
| `LICENSES/` | licenças de terceiros |

Para recompilar: `./codigo/compilar.sh`, ou `./codigo/compilar.sh --vpn` (usa docker e, só neste caso, internet).

## Créditos e licenças

Criado por **Jairo Ivo - [xToshiro](https://github.com/xToshiro)**. O código próprio usa a [GPL-3.0](LICENSE).

O projeto depende do trabalho de [OpenWrt](https://openwrt.org), [msm8916-openwrt](https://github.com/akbar-npj/msm8916-openwrt), [LuCI](https://github.com/openwrt/luci), [msm8916-mainline](https://github.com/msm8916-mainline) e [edl](https://github.com/bkerler/edl). Cada parte mantém a própria licença: veja [LICENSES/README.md](LICENSES/README.md).

Este projeto não tem ligação com a Qualcomm nem com o fabricante do modem.
