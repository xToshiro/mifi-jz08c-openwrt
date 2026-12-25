/* SPDX-License-Identifier: Apache-2.0 */
'use strict';
'require baseclass';
'require ui';

/* Menu lateral do tema MiFi. Abas derivadas do menu-bootstrap (Apache License 2.0). */
const ICONS = {
	status: 'M4 19V11M10 19V5M16 19v-6M22 19H2',
	system: 'M4 7h9M19 7h1M4 17h1M11 17h9M16 4.500v5M8 14.500v5',
	services: 'M4 4h7v7H4zM13 4h7v7h-7zM4 13h7v7H4zM13 13h7v7h-7z',
	network: 'M12 4v5M5 20v-4h14v4M12 9v7M9 4h6',
	modem: 'M5 20v-4M10 20v-8M15 20V8M20 20V4',
	vpn: 'M12 3l8 3v6c0 5-4 8-8 9-4-1-8-4-8-9V6z',
	sobre: 'M12 3a9 9 0 1 0 0 18a9 9 0 1 0 0-18M12 11v5M12 7.500v.5',
	logout: 'M14 4h5v16h-5M3 12h11M10 8l4 4-4 4'
};

/* paginas do projeto que vieram sem traducao */
const NAMES = { 'Battery & Charge Limit': 'Bateria e limite de carga' };

function icon(name) {
	const s = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
	const p = document.createElementNS('http://www.w3.org/2000/svg', 'path');
	s.setAttribute('viewBox', '0 0 24 24');
	s.setAttribute('aria-hidden', 'true');
	p.setAttribute('d', ICONS[name] || 'M5 12h14M12 5v14');
	s.appendChild(p);
	return s;
}

return baseclass.extend({
	__init__() {
		ui.menu.load().then((tree) => this.render(tree));

		const btn = document.querySelector('#m-toggle');
		if (btn)
			btn.addEventListener('click', () => {
				const open = document.body.classList.toggle('m-open');
				btn.setAttribute('aria-expanded', String(open));
			});
	},

	render(tree) {
		let node = tree, url = '';

		this.renderModeMenu(tree);

		if (L.env.dispatchpath.length >= 3) {
			for (let i = 0; i < 3 && node; i++) {
				node = node.children[L.env.dispatchpath[i]];
				url = url + (url ? '/' : '') + L.env.dispatchpath[i];
			}

			if (node)
				this.renderTabMenu(node, url);
		}
	},

	renderTabMenu(tree, url, level) {
		const container = document.querySelector('#tabmenu');
		const ul = E('ul', { 'class': 'tabs' });
		let active = null;

		ui.menu.getChildren(tree).forEach((child) => {
			const on = (L.env.dispatchpath[3 + (level || 0)] == child.name);
			ul.appendChild(E('li', { 'class': 'tabmenu-item-%s%s'.format(child.name, on ? ' active' : '') },
				[ E('a', { 'href': L.url(url, child.name) }, [ _(child.title) ]) ]));
			if (on)
				active = child;
		});

		if (!ul.children.length)
			return;

		container.appendChild(ul);
		container.style.display = '';

		if (active)
			this.renderTabMenu(active, url + '/' + active.name, (level || 0) + 1);
	},

	renderMainMenu(tree, url) {
		const top = document.querySelector('#topmenu');

		ui.menu.getChildren(tree).forEach((group) => {
			const items = ui.menu.getChildren(group);
			const here = L.env.dispatchpath[1] == group.name;

			if (!items.length) {
				top.appendChild(E('li', { 'class': here ? 'active' : '' },
					[ E('a', { 'href': L.url(url, group.name) }, [ icon(group.name), _(group.title) ]) ]));
				return;
			}

			const d = E('details', {}, [
				E('summary', {}, [ icon(group.name), _(group.title) ]),
				E('ul', {}, items.map((item) => {
					const on = here && L.env.dispatchpath[2] == item.name;
					const a = E('a', { 'href': L.url(url, group.name, item.name) }, [ NAMES[item.title] || _(item.title) ]);
					if (on)
						a.setAttribute('aria-current', 'page');
					return E('li', { 'class': on ? 'active' : '' }, [ a ]);
				}))
			]);
			d.open = here;
			top.appendChild(E('li', {}, [ d ]));
		});

		top.style.display = '';
	},

	renderModeMenu(tree) {
		const ul = document.querySelector('#modemenu');

		ui.menu.getChildren(tree).forEach((child, index) => {
			const on = L.env.requestpath.length ? child.name === L.env.requestpath[0] : index === 0;
			ul.appendChild(E('li', { 'class': on ? 'active' : '' },
				[ E('a', { 'href': L.url(child.name) }, [ _(child.title) ]) ]));
			if (on)
				this.renderMainMenu(child, child.name);
		});

		if (ul.children.length > 1)
			ul.style.display = '';
	}
});
