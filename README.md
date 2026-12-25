# OpenWrt para a MiFi JZ08C V40 (MF800)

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

O painel fica em <http://192.168.8.1>, usuário `root`. O Wi-Fi começa desligado e só liga depois que você cria uma senha.

**Guarde a pasta `backups/` em outro lugar e não publique.** Ela contém o IMEI do seu modem e é o único caminho de volta ao Android.

### Outras opções

| Comando | O que faz |
|---|---|
| `./instalar.sh --verificar` | confere os arquivos e o ambiente, sem usar o modem |
| `./instalar.sh --backup` | só faz o backup |
| `./instalar.sh --atualizar` | grava a versão desta pasta e mantém as configurações |
| `./instalar.sh --voltar-android` | devolve o sistema original a partir do backup |

### Se parar no meio

Rode `./instalar.sh` de novo. Ele acha o backup daquele modem e continua. O modo EDL fica no chip, então o modem continua acessível pelo cabo mesmo sem sistema. Se ele não responder, segure o botão de ligar por 20 segundos ou retire e recoloque a bateria.

## O que vem

- OpenWrt 25.12.6, kernel 6.12, sem serviços extras. Dá para instalar pacotes depois.
- Painel claro e escuro, no computador e no celular.
- Gráficos de bateria, temperatura, processador, tráfego, Wi-Fi e sinal da operadora.
- Registro de sinal e bateria a cada 2 minutos, para baixar em CSV. Ocupa até 8 MB e não se perde ao desligar.
- LEDs de sinal, Wi-Fi e bateria.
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

## O que já foi testado

| Item | Situação |
|---|---|
| OpenWrt nesta placa: USB, Wi-Fi, bateria, LEDs, painel | funciona em um modem real |
| Backup, gravação e IMEI mantido | feitos em um modem real, com os comandos rodados à mão |
| O script `instalar.sh` completo | só em modem simulado, incluindo queda no meio da gravação |
| A imagem desta versão | ainda não gravada em um modem |
| Internet com chip da operadora | ainda não testada |
| Volta ao Android | ainda não testada em um modem real |

O modem não tem a banda 28 (700 MHz). Onde a operadora só usa essa banda, ele cai para 3G ou fica sem sinal.

Você grava por sua conta e risco. O projeto não tem garantia.

## Segurança

- Não há senha de fábrica: crie a do painel logo no primeiro acesso.
- O modo de recuperação não pede senha. Quem tiver o modem na mão e um cabo consegue entrar nele.
- A atualização da chave de pacotes é manual: rode `apk-key-refresh` no modem se a instalação de pacotes reclamar da assinatura.

## Pastas

| Pasta | Conteúdo |
|---|---|
| `firmware/` | imagens prontas e o gravador |
| `ferramentas/` | programa de gravação e bibliotecas, sem precisar instalar |
| `codigo/` | painel, serviços, alterações no projeto base e script para recompilar |
| `testes/` | modem simulado usado para testar o instalador |
| `docs/` | imagens e [detalhes da placa](docs/hardware.md) |
| `LICENSES/` | licenças de terceiros |

Para recompilar: `./codigo/compilar.sh` (usa docker e, só neste caso, internet).

## Créditos e licenças

Criado por **Jairo Ivo - [xToshiro](https://github.com/xToshiro)**. O código próprio usa a [GPL-3.0](LICENSE).

O projeto depende do trabalho de [OpenWrt](https://openwrt.org), [msm8916-openwrt](https://github.com/akbar-npj/msm8916-openwrt), [LuCI](https://github.com/openwrt/luci), [msm8916-mainline](https://github.com/msm8916-mainline) e [edl](https://github.com/bkerler/edl). Cada parte mantém a própria licença: veja [LICENSES/README.md](LICENSES/README.md).

Este projeto não tem ligação com a Qualcomm nem com o fabricante do modem.
