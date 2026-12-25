/* SPDX-License-Identifier: GPL-3.0-or-later */
'use strict';
'require view';
'require rpc';

const VERSAO = '@VERSAO@';
const REPO = 'https://github.com/xToshiro/mifi-jz08c-openwrt';

const callBoard = rpc.declare({ object: 'system', method: 'board' });

function link(url, text) {
	return E('a', { 'href': url, 'target': '_blank', 'rel': 'noopener noreferrer' }, [ text ]);
}

function linha(nome, valor) {
	return E('div', {}, [ E('dt', {}, [ nome ]), E('dd', {}, [ valor ]) ]);
}

return view.extend({
	load() {
		return L.resolveDefault(callBoard(), {});
	},

	render(board) {
		const rel = board.release || {};

		return E('div', { 'class': 'm-sobre' }, [
			E('h2', {}, [ 'Sobre' ]),
			E('div', { 'class': 'cbi-section' }, [
				E('div', { 'class': 'm-sobre-topo' }, [
					E('img', { 'src': L.resource('../mifi/logo.svg'), 'alt': '', 'width': 56, 'height': 56 }),
					E('div', {}, [
						E('h3', {}, [ 'MiFi JZ08C V40' ]),
						E('p', {}, [ 'OpenWrt enxuto, com painel próprio, para o modem 4G vendido como MF800.' ])
					])
				]),
				E('dl', {}, [
					linha('Versão', VERSAO),
					linha('Criado por', link('https://github.com/xToshiro', 'Jairo Ivo - xToshiro')),
					linha('Código e instalador', link(REPO, 'github.com/xToshiro/mifi-jz08c-openwrt')),
					linha('Sistema', rel.description || '—'),
					linha('Kernel', board.kernel || '—')
				]),
				E('div', { 'class': 'm-sobre-acoes' }, [
					E('a', { 'class': 'btn cbi-button cbi-button-action important', 'href': REPO, 'target': '_blank', 'rel': 'noopener noreferrer' }, [ 'Abrir o repositório' ]),
					E('a', { 'class': 'btn cbi-button', 'href': REPO + '/issues', 'target': '_blank', 'rel': 'noopener noreferrer' }, [ 'Relatar um problema' ])
				])
			]),
			E('div', { 'class': 'cbi-section' }, [
				E('h3', {}, [ 'Projetos usados' ]),
				E('dl', {}, [
					linha(link('https://openwrt.org', 'OpenWrt'), 'Sistema base. GPL-2.0.'),
					linha(link('https://github.com/akbar-npj/msm8916-openwrt', 'msm8916-openwrt'), 'Suporte ao chip MSM8916, bateria e modem, por akbar-npj. GPL-2.0.'),
					linha(link('https://github.com/openwrt/luci', 'LuCI'), 'Painel e tema Bootstrap, base deste tema. Apache-2.0.')
				]),
				E('p', {}, [ 'A interface, os LEDs e o registro de sinal deste projeto usam a licença GPL-3.0. Software livre, sem garantia.' ])
			])
		]);
	},

	handleSave: null,
	handleSaveApply: null,
	handleReset: null
});
