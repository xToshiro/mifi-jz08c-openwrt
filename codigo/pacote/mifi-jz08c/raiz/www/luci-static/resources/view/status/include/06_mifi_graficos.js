/* SPDX-License-Identifier: GPL-3.0-or-later */
'use strict';
'require baseclass';
'require fs';

/* Graficos do MiFi. Dados de /usr/sbin/mifi-stats; uma medida por grafico. */
const NS = 'http://www.w3.org/2000/svg';
const RANGES = [ [ 3, '3 h' ], [ 12, '12 h' ], [ 48, '48 h' ], [ 168, '7 dias' ], [ 720, '30 dias' ] ];
const POWER = [ 'na tomada', 'carregando', 'na bateria' ];
const SERVICE = [ 'Sem chip', 'Conectado', 'Registrado, sem internet', 'Sem serviço', 'Modem parado' ];
const TECH = { lte: '4G', umts: '3G', hsdpa: '3G', hsupa: '3G', hspa: '3G', 'hspa-plus': '3G', gsm: '2G', gprs: '2G', edge: '2G', 'gsm-compact': '2G' };
const KEEP = 'Uma linha a cada 2 min, guardada mesmo com o aparelho desligado. Ocupa até 8 MB, uns 5 meses; depois disso, as mais antigas saem.';
const RELOGIN = 'Sem permissão de leitura. Saia e entre de novo no painel.';
const num = (v, d) => v.toFixed(d || 0).replace('.', ',');
const rate = (v) => v >= 1e6 ? num(v / 1e6, 1) + ' MB/s' : v >= 1000 ? num(v / 1000) + ' kB/s' : num(v) + ' B/s';

const span = (s) => s < 60 ? num(s) + ' s' : s < 5400 ? num(s / 60) + ' min' : '%d h %02d min'.format(Math.floor(s / 3600), Math.round(s % 3600 / 60) % 60);
const out = (r) => r.fora > 0;
const chip = (r) => r.n > 0 || out(r);

const CHARTS = [
	{ id: 'op', group: 'op', title: 'Sinal da operadora', wide: true, band: true, get: (r) => r.q, fmt: (v) => num(v) + '%', scale: () => [ 0, 100 ],
		extra: (r) => [ r.dbm != null ? num(r.dbm) + ' dBm' : '', TECH[r.tec] || '', r.op ].filter(Boolean).join(', '),
		state: (r) => out(r) ? '%s sem serviço'.format(span(r.fora)) : SERVICE[r.srv] },
	{ id: 'dbm', group: 'op', title: 'Força do sinal', half: true, get: (r) => r.dbm, fmt: (v) => num(v) + ' dBm', scale: dbs },
	{ id: 'snr', group: 'op', title: 'Qualidade (SNR)', half: true, get: (r) => r.snr, fmt: (v) => num(v) + ' dB', scale: (lo, hi) => [ Math.min(0, Math.floor(lo / 5) * 5), Math.max(20, Math.ceil(hi / 5) * 5) ] },
	{ id: 'bat', title: 'Bateria', wide: true, get: (r) => r.cap, fmt: (v) => num(v) + '%', scale: () => [ 0, 100 ], extra: (r) => '%s V, %s'.format(num(r.mv / 1000, 2), POWER[r.st]) },
	{ id: 'temp', title: 'Temperatura', get: (r) => r.temp, fmt: (v) => num(v) + ' °C', scale: (lo, hi) => [ Math.floor((lo - 2) / 5) * 5, Math.ceil((hi + 2) / 5) * 5 ] },
	{ id: 'cpu', title: 'Processador', get: (r) => r.cpu, fmt: (v) => num(v) + '%', scale: () => [ 0, 100 ] },
	{ id: 'wifi', title: 'Tráfego no Wi-Fi', get: (r) => r.wifi, fmt: rate, scale: (lo, hi) => [ 0, nice(hi) ] },
	{ id: 'wsig', title: 'Sinal no Wi-Fi', get: (r) => r.wsig, fmt: (v) => num(v) + ' dBm', scale: dbs, extra: (r) => r.cli > 1 ? '%d aparelhos, pior %s dBm'.format(r.cli, num(r.wmin)) : '1 aparelho' },
	{ id: 'lte', title: 'Tráfego no 4G', get: (r) => r.lte, fmt: rate, scale: (lo, hi) => [ 0, nice(hi) ] }
];

function dbs(lo, hi) { return [ Math.floor((lo - 3) / 10) * 10, Math.ceil((hi + 3) / 10) * 10 ]; }

function nice(v) {
	const m = Math.max(v, 1000), p = Math.pow(10, Math.floor(Math.log10(m)));
	return [ 1, 2, 4, 10 ].map((k) => k * p).find((x) => x >= m);
}

function svg(name, attrs, text) {
	const n = document.createElementNS(NS, name);
	for (const k in attrs) n.setAttribute(k, attrs[k]);
	if (text != null) n.textContent = text;
	return n;
}

/* A hora exibida segue o relogio do navegador: o do modem pode estar errado sem internet. */
const clock = (ms, day) => new Date(ms).toLocaleString('pt-BR', day ? { day: '2-digit', month: '2-digit', hour: '2-digit', minute: '2-digit' } : { hour: '2-digit', minute: '2-digit' });

function parse(csv) {
	const opt = (v) => v === '' || v == null || !isFinite(v) ? null : +v;
	const rows = String(csv || '').trim().split('\n').map((l) => l.split(',')).filter((a) => a.length == 21 && +a[0] > 0)
		.map((a) => ({ t: +a[0], cap: +a[3], mv: +a[4], st: +a[5], temp: +a[6], cpu: +a[7], wifi: +a[8], lte: +a[9], srv: opt(a[10]), fora: opt(a[11]) || 0, q: opt(a[12]), dbm: opt(a[13]), snr: opt(a[15]),
			tec: a[16], op: a[17], cli: opt(a[18]) || 0, wsig: opt(a[19]), wmin: opt(a[20]), n: +(a[10] >= 1 && a[10] <= 3) }));
	const end = rows.length ? rows[rows.length - 1].t : 0;
	const base = Date.now() - end * 1000;
	rows.forEach((r) => r.ms = r.t * 1000 + base);
	return rows;
}

/* Resumo de 7 e 30 dias: medias por bloco; o tempo sem servico e somado. */
function shrink(rows, size) {
	const res = [], mean = (l, k) => { const v = l.map((r) => r[k]).filter((x) => x != null); return v.length ? v.reduce((a, b) => a + b, 0) / v.length : null; };
	let block = [];
	const close = () => {
		if (!block.length) return;
		const z = block[block.length - 1], o = Object.assign({}, z), on = block.filter((r) => r.q != null).pop();
		[ 'cap', 'mv', 'temp', 'cpu', 'wifi', 'lte', 'q', 'dbm', 'snr', 'wsig' ].forEach((k) => o[k] = mean(block, k));
		if (on) { o.tec = on.tec; o.op = on.op; }
		o.wmin = block.reduce((m, r) => r.wmin == null ? m : m == null ? r.wmin : Math.min(m, r.wmin), null);
		o.cli = Math.max(...block.map((r) => r.cli));
		o.fora = block.reduce((t, r) => t + r.fora, 0);
		o.n = block.reduce((t, r) => t + (chip(r) ? 1 : 0), 0);
		res.push(o); block = [];
	};
	rows.forEach((r, i) => {
		if (i && (Math.floor(r.t / size) != Math.floor(rows[i - 1].t / size) || r.t - rows[i - 1].t > 400)) close();
		block.push(r);
	});
	close();
	return res;
}

/* CSV para planilha em portugues: ponto e virgula e virgula decimal. */
const SHEETS = {
	bateria: [ 'carga_%;tensao_V;estado;temperatura_processador_C;uso_processador_%', (a) => [ a[3], (a[4] / 1000).toFixed(3), POWER[a[5]], a[6], a[7] ] ],
	operadora: [ 'servico;segundos_sem_servico;sinal_%;sinal_dBm;RSRQ_dB;SNR_dB;tecnologia;operadora;trafego_B_s', (a) => a[10] === '' ? null : [ SERVICE[a[10]], a[11], a[12], a[13], a[14], a[15], a[16], a[17], a[9] ] ],
	wifi: [ 'aparelhos;sinal_medio_dBm;sinal_do_pior_dBm;trafego_B_s', (a) => a[18] === '' ? null : [ a[18], a[19], a[20], a[8] ] ]
};
function sheet(kind, raw) {
	const [ head, pick ] = SHEETS[kind], res = [ 'data;relogio_certo;' + head ], p = (v) => String(v).padStart(2, '0');
	let last = '';
	String(raw || '').split('\n').forEach((l) => {
		const a = l.split(',');
		if (a.length != 21 || !(+a[0] > 0) || a[0] == last) return;
		last = a[0];
		const v = pick(a), d = new Date(a[0] * 1000);
		if (v) res.push([ '%d-%s-%s %s:%s:%s'.format(d.getFullYear(), p(d.getMonth() + 1), p(d.getDate()), p(d.getHours()), p(d.getMinutes()), p(d.getSeconds())), +a[2] ? 'sim' : 'não' ]
			.concat(v.map((x) => /^-?\d+\.\d+$/.test(x) ? x.replace('.', ',') : x)).join(';'));
	});
	return res.join('\r\n') + '\r\n';
}

/* Tempo restante: so com 20 min seguidos na bateria e queda de pelo menos 2%. */
function forecast(rows) {
	const z = rows[rows.length - 1];
	if (!z || z.st != 2) return z ? 'Agora %s.'.format(POWER[z.st]) : '';
	let i = rows.length - 1;
	while (i > 0 && rows[i - 1].st == 2 && rows[i].t - rows[i - 1].t < 400 && z.t - rows[i - 1].t <= 7200) i--;
	const mins = (z.t - rows[i].t) / 60, drop = rows[i].cap - z.cap;
	if (mins < 20 || drop < 2) return 'Na bateria. Ainda sem dados para estimar a duração.';
	const left = Math.round(z.cap * mins / drop);
	return 'Na bateria. Restam cerca de %d h %02d min neste ritmo.'.format(Math.floor(left / 60), left % 60);
}

/* intervalo entre linhas acima do qual o modem estava desligado */
const gapOf = (hours) => hours > 168 ? 7500 : hours > 48 ? 1900 : 400;

/* um periodo sem servico junta as linhas seguidas; "ms" e o comeco aproximado */
function outages(rows, gap) {
	const list = [];
	rows.forEach((r, i) => {
		if (!out(r)) return;
		const p = rows[i - 1], near = p && r.t - p.t <= gap;
		if (near && out(p)) list[list.length - 1].s += r.fora;
		else list.push({ ms: r.ms - r.fora * 1000, s: r.fora });
	});
	return list;
}

function draw(c, host, all, hours) {
	const band = c.band ? 26 : 0, gap = gapOf(hours), rows = all.filter((r) => c.get(r) != null);
	const W = Math.max(240, host.clientWidth), H = (c.wide ? 230 : 160) + band, L0 = c.id == 'dbm' || c.id == 'wsig' ? 72 : 58, R = 12, T = 10, B = 26 + band;
	const t1 = all[all.length - 1].ms, first = all[0].ms, t0 = Math.max(t1 - hours * 36e5, Math.min(first, t1 - 6e5));
	const vals = rows.map(c.get), [ lo, hi ] = vals.length ? c.scale(Math.min(...vals), Math.max(...vals)) : c.scale(0, 0);
	const x = (t) => L0 + (t - t0) / (t1 - t0) * (W - L0 - R), y = (v) => T + (hi - v) / (hi - lo) * (H - T - B);
	const s = svg('svg', { width: W, height: H, tabindex: 0, role: 'img', 'aria-label': !vals.length ? c.title + ', sem leitura.' : '%s, de %s a %s. Agora %s.'.format(c.title, c.fmt(Math.min(...vals)), c.fmt(Math.max(...vals)), c.fmt(vals[vals.length - 1])) });

	[ lo, (lo + hi) / 2, hi ].forEach((v) => {
		s.appendChild(svg('line', { x1: L0, x2: W - R, y1: y(v), y2: y(v), 'class': 'grid' }));
		s.appendChild(svg('text', { x: L0 - 8, y: y(v) + 4, 'text-anchor': 'end' }, c.fmt(v)));
	});
	const ticks = W < 420 ? 2 : 4, day = t1 - t0 > 864e5;
	for (let i = 0; i <= ticks; i++) {
		const t = t0 + (t1 - t0) * i / ticks;
		s.appendChild(svg('text', { x: x(t), y: H - 6, 'text-anchor': i == 0 ? 'start' : i == ticks ? 'end' : 'middle' }, day && W <= 560 ? new Date(t).toLocaleDateString('pt-BR', { day: '2-digit', month: '2-digit' }) : clock(t, day)));
	}

	/* a linha quebra quando o modem ficou desligado */
	const runs = [];
	rows.forEach((r, i) => { if (!i || r.t - rows[i - 1].t > gap) runs.push([]); runs[runs.length - 1].push(r); });
	runs.forEach((run) => {
		const pts = run.map((r) => '%s %s'.format(x(r.ms).toFixed(1), y(c.get(r)).toFixed(1)));
		if (run.length == 1) { s.appendChild(svg('circle', { cx: x(run[0].ms), cy: y(c.get(run[0])), r: 3, 'class': 'dot' })); return; }
		if (lo == 0) s.appendChild(svg('path', { 'class': 'area', d: 'M%s L%s L%s %s L%s %s Z'.format(pts[0], pts.slice(1).join(' L'), x(run[run.length - 1].ms).toFixed(1), y(lo), x(run[0].ms).toFixed(1), y(lo)) }));
		s.appendChild(svg('path', { 'class': 'line', d: 'M' + pts.join(' L') }));
	});

	/* faixa de servico: verde baixa com servico, vermelha inteira sem servico, cinza sem chip */
	if (band) all.forEach((r, i) => {
		const p = all[i - 1], from = p && r.t - p.t <= gap ? p.ms : r.ms - 1000, x0 = Math.max(L0, x(from)), w = Math.max(1, x(r.ms) - x0);
		if (r.srv == null) return;
		const k = out(r) ? 'bad' : r.srv == 1 || r.srv == 2 ? 'good' : 'off', h = k == 'bad' ? 16 : 6;
		const red = k == 'bad' ? Math.max(3, w) : w;
		s.appendChild(svg('rect', { x: x0 + w - red, y: H - B + 10 + 16 - h, width: red + (k == 'bad' ? 0 : .4), height: h, 'class': 'band ' + k }));
	});

	const cross = svg('line', { y1: T, y2: H - 26, 'class': 'cross', visibility: 'hidden' }), dot = svg('circle', { r: 5, 'class': 'dot ring', visibility: 'hidden' });
	s.append(cross, dot);
	const tip = E('div', { 'class': 'm-tip', 'hidden': '' });
	const pick = band ? all : rows;
	let at = pick.length - 1;
	const show = (i) => {
		at = Math.max(0, Math.min(pick.length - 1, i));
		if (!pick.length) return;
		const r = pick[at], px = x(r.ms), has = c.get(r) != null;
		cross.setAttribute('x1', px); cross.setAttribute('x2', px);
		cross.setAttribute('visibility', 'visible');
		dot.setAttribute('visibility', has ? 'visible' : 'hidden');
		if (has) { dot.setAttribute('cx', px); dot.setAttribute('cy', y(c.get(r))); }
		tip.replaceChildren(E('strong', {}, [ has ? c.fmt(c.get(r)) : 'Sem sinal' ]), E('span', {}, [ clock(r.ms, day) ]));
		if (c.state && r.srv != null) tip.appendChild(E('span', {}, [ c.state(r) ]));
		if (c.extra && has) tip.appendChild(E('span', {}, [ c.extra(r) ]));
		tip.hidden = false;
		tip.style.left = Math.max(0, Math.min(W - tip.offsetWidth, px + (px > W / 2 ? -tip.offsetWidth - 12 : 12))) + 'px';
	};
	const hide = () => { tip.hidden = true; [ cross, dot ].forEach((n) => n.setAttribute('visibility', 'hidden')); };
	s.addEventListener('pointermove', (ev) => {
		const px = ev.clientX - s.getBoundingClientRect().left;
		let best = 0;
		pick.forEach((r, i) => { if (Math.abs(x(r.ms) - px) < Math.abs(x(pick[best].ms) - px)) best = i; });
		show(best);
	});
	s.addEventListener('pointerleave', hide);
	s.addEventListener('blur', hide);
	s.addEventListener('keydown', (ev) => {
		const k = { ArrowLeft: -1, ArrowRight: 1 }[ev.key];
		if (k) { ev.preventDefault(); show(at + k); }
	});
	host.replaceChildren(s, tip);
}

return baseclass.extend({
	title: 'Histórico',
	hours: 12,
	rows: [],
	stamp: 0,

	load() {
		/* a tela atualiza a cada 5 s; o historico so muda a cada 2 min */
		if (this.stamp && Date.now() - this.stamp < 60000) return Promise.resolve(null);
		return L.resolveDefault(fs.read('/tmp/mifi/historico.csv'), '').then((csv) => { this.stamp = Date.now(); return csv; });
	},

	pick(h) {
		this.hours = h;
		this.mark();
		if (h <= 48) { this.err = ''; return this.paint(); }
		const days = String(h / 24), old = this.far[h];
		if (old && Date.now() - old.at < 6e5) { this.err = ''; return this.paint(); }
		this.note.textContent = 'Carregando %s dias…'.format(days);
		return fs.exec_direct('/usr/sbin/mifi-csv', [ days ]).then((csv) => { this.far[h] = { at: Date.now(), rows: shrink(parse(csv), h > 168 ? 3600 : 840) }; this.err = ''; })
			.catch(() => { this.err = RELOGIN; }).then(() => { if (this.hours == h) this.paint(); });
	},

	save(kind, btn) {
		btn.disabled = true;
		this.dlnote.textContent = 'Preparando o arquivo…';
		return fs.exec_direct('/usr/sbin/mifi-csv', [ 'tudo' ]).then((raw) => {
			const url = URL.createObjectURL(new Blob([ '\ufeff' + sheet(kind, raw) ], { type: 'text/csv;charset=utf-8' })), d = new Date(), p = (v) => String(v).padStart(2, '0');
			const a = E('a', { 'href': url, 'download': 'mifi-%s-%d-%s-%s.csv'.format(kind, d.getFullYear(), p(d.getMonth() + 1), p(d.getDate())) });
			document.body.appendChild(a); a.click(); a.remove();
			setTimeout(() => URL.revokeObjectURL(url), 30000);
			this.dlnote.textContent = KEEP;
		}).catch(() => { this.dlnote.textContent = RELOGIN; }).then(() => { btn.disabled = false; });
	},

	mark() { this.root.querySelectorAll('[data-h]').forEach((b) => b.setAttribute('aria-pressed', String(+b.dataset.h == this.hours))); },

	paintOp(rows) {
		const seen = rows.some(chip), z = rows[rows.length - 1], gap = gapOf(this.hours), sum = (f) => rows.reduce((t, r) => t + f(r), 0);
		this.opgrid.hidden = this.legend.hidden = !seen;
		this.events.hidden = true;
		if (!seen) { this.opnote.textContent = z.srv == 4 ? 'O modem 4G não respondeu.' : 'Sem chip. O gráfico começa quando você colocar um.'; return; }
		/* cada linha cobre 2 min; "n" conta as linhas com chip dentro do resumo */
		const list = outages(rows, gap), lost = sum((r) => r.fora), total = Math.max(lost, sum((r) => Math.max(r.n, out(r) ? 1 : 0) * 120));
		const pct = 100 * (1 - lost / total);
		this.opnote.textContent = !list.length ? 'Com serviço o tempo todo neste período.'
			: 'Com serviço em %s%% do tempo. %s sem serviço, em %s.'.format(num(Math.min(pct, 99.9), 1), span(lost), list.length == 1 ? '1 período' : list.length + ' períodos');
		this.events.hidden = !list.length;
		this.events.lastChild.replaceChildren(E('table', { 'class': 'table' }, [ E('tr', { 'class': 'tr table-titles' }, [ 'Começo aproximado', 'Tempo sem serviço' ].map((h) => E('th', { 'class': 'th' }, [ h ]))) ]
			.concat(list.slice(-50).reverse().map((o) => E('tr', { 'class': 'tr' }, [ clock(o.ms, true), span(o.s) ].map((v) => E('td', { 'class': 'td' }, [ v ])))))));
	},

	paint() {
		const src = this.hours > 48 ? (this.far[this.hours] || { rows: [] }).rows : this.rows;
		const end = src.length ? src[src.length - 1].ms : 0;
		const rows = src.filter((r) => r.ms >= end - this.hours * 36e5);
		const ready = rows.length > 1;

		this.mark();
		this.note.textContent = this.err || (ready ? forecast(this.rows) : this.rows.length ? 'Coletando. O gráfico aparece em alguns minutos.' : 'Sem leitura. Saia e entre de novo no painel.');
		this.body.hidden = !ready;
		if (!ready) return;
		this.paintOp(rows);

		CHARTS.forEach((c) => {
			const box = this.boxes[c.id], vals = rows.filter((r) => c.get(r) != null), z = rows[rows.length - 1], last = c.get(z);
			box.hidden = c.id == 'lte' ? !rows.some((r) => r.lte > 0) : !c.band && !vals.length;
			box.querySelector('strong').textContent = last != null ? c.fmt(last) : c.band ? SERVICE[z.srv] || 'Sem leitura' : 'Sem leitura';
			if (!box.hidden && box.lastChild.clientWidth) draw(c, box.lastChild, rows, this.hours);
		});

		const step = Math.ceil(rows.length / 24);
		this.tab.lastChild.replaceChildren(E('table', { 'class': 'table' }, [
			E('tr', { 'class': 'tr table-titles' }, [ 'Hora', 'Bateria', 'Tensão', 'Estado', 'Temperatura', 'Processador', 'Tráfego Wi-Fi', 'Tráfego 4G', 'Sinal da operadora', 'Sinal do Wi-Fi' ].map((h) => E('th', { 'class': 'th' }, [ h ])))
		].concat(rows.filter((r, i) => (rows.length - 1 - i) % step == 0).reverse().map((r) => E('tr', { 'class': 'tr' },
			[ clock(r.ms, true), num(r.cap) + '%', num(r.mv / 1000, 2) + ' V', POWER[r.st], num(r.temp) + ' °C', num(r.cpu) + '%', rate(r.wifi), rate(r.lte),
				r.q != null ? num(r.q) + '%' : SERVICE[r.srv] || '', r.wsig != null ? num(r.wsig) + ' dBm' : '' ].map((v) => E('td', { 'class': 'td' }, [ v ])))))));
	},

	build() {
		this.boxes = {};
		this.far = {};
		const grid = (g) => E('div', { 'class': 'm-charts' }, CHARTS.filter((c) => c.group == g).map((c) => this.boxes[c.id] = E('div', { 'class': 'm-chart' + (c.wide ? ' wide' : c.half ? ' half' : '') }, [
			E('div', { 'class': 'm-chead' }, [ E('span', {}, [ c.title ]), E('strong', {}) ]), E('div', { 'class': 'm-plot' }) ])));
		this.note = E('p', { 'class': 'm-note' });
		this.opnote = E('p', { 'class': 'm-note' });
		this.opgrid = grid('op');
		this.legend = E('ul', { 'class': 'm-legend' }, [ [ 'good', 'Com serviço' ], [ 'bad', 'Sem serviço' ], [ 'off', 'Sem chip ou modem parado' ] ].map(([ k, t ]) => E('li', {}, [ E('i', { 'class': k }), t ])));
		this.events = E('details', { 'class': 'm-table' }, [ E('summary', {}, [ 'Ver períodos sem serviço' ]), E('div', {}) ]);
		this.tab = E('details', { 'class': 'm-table' }, [ E('summary', {}, [ 'Ver em tabela' ]), E('div', {}) ]);
		this.dlnote = E('p', { 'class': 'm-note', 'role': 'status' }, [ KEEP ]);
		this.body = E('div', {}, [ grid(), this.tab,
			E('div', { 'class': 'm-part' }, [ E('h3', {}, [ 'Operadora' ]), this.opnote, this.opgrid, this.legend, this.events ]) ]);
		this.root = E('div', { 'class': 'm-hist' }, [
			E('div', { 'class': 'm-hbar' }, [ this.note, E('div', { 'class': 'm-seg', 'role': 'group', 'aria-label': 'Período' }, RANGES.map(([ h, label ]) => {
				const b = E('button', { 'type': 'button', 'data-h': h }, [ label ]);
				b.addEventListener('click', () => this.pick(h));
				return b;
			})) ]), this.body,
			E('div', { 'class': 'm-part' }, [ E('h3', {}, [ 'Baixar registros' ]), E('div', { 'class': 'm-dl' }, [ [ 'bateria', 'Bateria' ], [ 'operadora', 'Operadora' ], [ 'wifi', 'Wi-Fi' ] ].map(([ k, t ]) => {
				const b = E('button', { 'type': 'button', 'class': 'btn cbi-button' }, [ t + ' (CSV)' ]);
				b.addEventListener('click', () => this.save(k, b));
				return b;
			})), this.dlnote ]) ]);
		let w = 0;
		new ResizeObserver(() => { if (this.root.clientWidth && this.root.clientWidth != w) { w = this.root.clientWidth; requestAnimationFrame(() => this.paint()); } }).observe(this.root);
	},

	render(csv) {
		if (!this.root) this.build();
		if (csv != null) { this.rows = parse(csv); if (this.hours <= 48) this.paint(); }
		return this.root;
	}
});
