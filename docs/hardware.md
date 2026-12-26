# Placa JZ08C V40

Dados lidos do Android original de um modem com LEDs, vendido como MF800.

- Placa: `JZ08C_V40_20250423`, etiqueta `JZ08V40 13540`
- Chip: Qualcomm MSM8916, sem secure boot
- Memória: eMMC de 7634944 setores (3,9 GB), 27 partições no Android
- Android 4.4.4, kernel 3.10.28, com ADB aberto no USB (`05c6:9024`)
- Bandas LTE informadas pelo modem: 1, 2, 3, 5, 7, 8, 20, 39 e 40. Sem a 28.
- Partições próprias de cada aparelho (IMEI e calibração): `fsc fsg modem modemst1 modemst2 persist sec`

## GPIOs do TLMM (base 902 no Android)

Nomes do kernel original. O que cada LED acende está no fim da página.

| GPIO | Nome | Estado lido |
|---|---|---|
| 1 | sim3_switch | alto |
| 6 | blue_sec | baixo |
| 7 | blue | alto |
| 8 | red2 | baixo |
| 9 | yellow | baixo |
| 10 | red2_sec | baixo |
| 11 | green2 | baixo |
| 20 | sim_hotdet | baixo |
| 22 | sim1_switch | baixo |
| 23 | sim2_switch | baixo |
| 31 | yellow_sec | baixo |
| 36 | red | baixo |
| 37 | key_f2 (entrada, não reage ao Reset) | baixo |
| 107 | key_f3 (entrada, não reage ao Reset) | alto |
| 117 | green_sec | baixo |
| 119 | red_sec | baixo |
| 120 | green | baixo |
| 121 | green2_sec | baixo |

## Bateria

- O Android informa `VOLTAGE_MAX_DESIGN` de 4,20 V.
- Perfil genérico no kernel: `palladium_1500mah` (não confirma a capacidade real).
- Etiqueta: 515060AR, 3,8 V, 2100 mAh (7,98 Wh), limite de carga 4,35 V, 0 a 45 °C.
- Device tree original: carga máxima de 4,200 V. Manter 4,20 V no OpenWrt (dentro do limite da célula).

## Diferenças em relação à V50

- A V50 usa os GPIOs 119 e 112 para o SIM; aqui o 119 é um LED (`red_sec`) e o SIM usa 1, 22 e 23.
- A V50 usa o GPIO 102 como Reset; aqui o Reset é a linha RESIN do chip de energia (PM8916), a `key_f1` do Android.
- A V50 tem tela SPI; esta versão tem só LEDs.
- Conclusão: não gravar a imagem pronta da V50 sem adaptar o device tree.

## Placa parecida

A JZ0145 v33 do msm8916-openwrt usa os mesmos GPIOs de SIM (1, 20, 22 e 23) e lista o mesmo botão no 37, que aqui não é o Reset.

## Mapa dos LEDs

| Nome no kernel | GPIO | O que acende |
|---|---|---|
| blue | 7 | verde, Wi-Fi |
| blue_sec | 6 | vermelho, Wi-Fi |
| green | 120 | verde fraco, ao lado do sinal |
| green_sec | 117 | vermelho bem fraco, ao lado do sinal |
| green2 | 11 | verde forte, sinal |
| green2_sec | 121 | vermelho médio, sinal |
| yellow | 9 | verde forte, sinal |
| yellow_sec | 31 | vermelho forte, sinal |
| red | 36 | verde fraco, ao lado da bateria |
| red_sec | 119 | vermelho fraco, ao lado da bateria |
| red2 | 8 | verde forte, bateria |
| red2_sec | 10 | vermelho forte, bateria |
