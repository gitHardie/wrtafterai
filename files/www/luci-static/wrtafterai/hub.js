/**
 * WrtAfterAI Hub - self-contained renderer.
 * 固件内本地 JSON 优先（秒开，不依赖外网）→ GitHub raw / 官网回退，6 小时缓存。
 * 内容更新：访问时追加 ?wa_refresh=1 可强制从官网拉取一次并覆盖本地缓存。
 * 版式由 hub.css 的 hub-* 原语固定，文案与条目全部来自 data/*.json，
 * 因此更新内容只需改 JSON，不需要重编固件、也不需要动模板。
 * 不依赖任何主题变量或主题原语，切换 LuCI 主题后视觉保持一致。
 */
(function () {
	'use strict';

	var REMOTE = window.WA_HUB_REMOTE || 'https://wrt.afterai.tech/data';
	var SECONDARY = window.WA_HUB_SECONDARY || 'https://raw.githubusercontent.com/gitHardie/wrtafterai/gh-pages/data';
	var LOCAL = window.WA_HUB_DATA_ROOT || '/luci-static/wrtafterai/data';
	var OFFLINE = window.WA_HUB_OFFLINE === true;
	var FORCE_REMOTE = /[?&]wa_refresh=1/.test(window.location.search);
	var PREFIX = 'wrtafterai.hub.' + (window.WA_HUB_BUILD || '') + '.';
	var TTL = 6 * 60 * 60 * 1000;
	var SYNC_TTL = 24 * 60 * 60 * 1000;  // 官网内容每日最多同步一次
	var SYNC_KEY = 'wrtafterai.hub.lastSync';
	var SYNC_FILES = ['content.json', 'features.json', 'promotion.json',
		'quick-links.json', 'announcement.json', 'tools.json',
		'skills.json', 'changelog.json'];
	var PAGE = window.WA_HUB_PAGE || 'about';
	var L = { open: '打开', more: '了解更多', download: '下载 Skill', build: 'Build', source: '来源', version: '版本' };

	function readCache(key) {
		try {
			var raw = localStorage.getItem(PREFIX + key);
			if (!raw) return null;
			var entry = JSON.parse(raw);
			if (!entry || !entry.ts || Date.now() - entry.ts > (entry.ttl || TTL)) return null;
			return entry.data;
		} catch (e) { return null; }
	}

	function writeCache(key, data, ttl) {
		try { localStorage.setItem(PREFIX + key, JSON.stringify({ ts: Date.now(), ttl: ttl || TTL, data: data })); } catch (e) {}
	}

	function loadJSON(base, file) {
		var ctl = typeof AbortController !== 'undefined' ? new AbortController() : null;
		var tmr = ctl ? setTimeout(function () { ctl.abort(); }, 2500) : null;
		var opts = { cache: 'no-cache', headers: { Accept: 'application/json' } };
		if (ctl) opts.signal = ctl.signal;
		return fetch(base + '/' + file + '?_=' + Date.now(), opts).then(function (res) {
			if (tmr) clearTimeout(tmr);
			if (!res.ok) throw new Error('http ' + res.status);
			return res.json();
		}, function (e) {
			if (tmr) clearTimeout(tmr);
			throw e;
		});
	}

	function fetchJSON(file, callback) {
		var cached = readCache(file);
		if (cached && !FORCE_REMOTE) { callback(cached); return; }
		var chain;
		if (FORCE_REMOTE && !OFFLINE) {
			// 显式刷新：官网 → raw → 本地兜底
			chain = loadJSON(REMOTE, file)
				.catch(function () { return loadJSON(SECONDARY, file); })
				.catch(function () { return loadJSON(LOCAL, file); });
		} else {
			// 默认本地优先：固件内置 JSON 秒开，仅缺失时回退远程
			chain = loadJSON(LOCAL, file)
				.catch(function () {
					return OFFLINE ? Promise.reject(new Error('offline')) : loadJSON(SECONDARY, file);
				})
				.catch(function () { return loadJSON(REMOTE, file); });
		}
		chain
			.then(function (data) { writeCache(file, data); callback(data); })
			.catch(function (err) { console.log('[WrtAfterAI] ' + file + ': ' + err.message); });
	}

	function escapeHtml(value) {
		if (value === null || value === undefined) return '';
		var div = document.createElement('div');
		div.appendChild(document.createTextNode(String(value)));
		return div.innerHTML;
	}

	function safeUrl(url) {
		if (!url) return '';
		if (/^https?:\/\//i.test(url)) return url;
		if (/^\/[^\/]/.test(url)) return url;
		return '';
	}

	function attrs(url, external) {
		var isExternal = external === true || /^https?:\/\//i.test(url || '');
		return 'href="' + escapeHtml(url) + '"' + (isExternal ? ' target="_blank" rel="noopener noreferrer"' : '');
	}

	function btn(url, external, label, accent) {
		if (!url) return '';
		return '<a class="hub-btn' + (accent ? ' hub-btn-accent' : '') + '" ' + attrs(url, external) + '>' +
			escapeHtml(label || L.open) + ' →</a>';
	}

	function pathValue(obj, path) {
		var parts = String(path).split('.');
		var cur = obj;
		for (var i = 0; i < parts.length; i++) {
			if (cur === null || cur === undefined) return null;
			cur = cur[parts[i]];
		}
		return (cur === undefined || cur === null) ? null : cur;
	}

	/* All static copy lives in content.json and is bound through data-hub-text.
	   Adding a page or renaming a section never requires editing hub.ut. */
	function applyText(content) {
		var nodes = document.querySelectorAll('.hub [data-hub-text]');
		for (var i = 0; i < nodes.length; i++) {
			var v = pathValue(content, nodes[i].getAttribute('data-hub-text'));
			if (v !== null) nodes[i].textContent = String(v);
		}
	}

	function applyTheme() {
		var hub = document.querySelector('.hub');
		if (!hub) return;
		var forced = document.documentElement.getAttribute('data-theme');
		var mq = window.matchMedia('(prefers-color-scheme: dark)');
		var dark = forced === 'dark' || ((!forced || forced === 'auto') && mq.matches);
		hub.setAttribute('data-hub-theme', dark ? 'dark' : 'light');
		if (mq.addEventListener) mq.addEventListener('change', applyTheme);
		else if (mq.addListener) mq.addListener(applyTheme);
		/* wrtafterai theme switches data-theme at runtime; other themes leave
		   it unset so the system preference is used. */
		if (window.MutationObserver) {
			new MutationObserver(applyTheme).observe(document.documentElement, { attributes: true, attributeFilter: ['data-theme'] });
		}
	}

	function renderNav(content, page) {
		var nav = document.getElementById('hub-nav');
		if (!nav || !content.nav) return;
		nav.innerHTML = content.nav.map(function (item) {
			var url = safeUrl(item.url);
			if (!url) return '';
			return '<a class="hub-nav-item" ' + attrs(url, false) +
				(item.id === page ? ' aria-current="page"' : '') + '>' + escapeHtml(item.label) + '</a>';
		}).join('');
	}

	function renderBadges(content) {
		var box = document.getElementById('hub-badges');
		if (!box) return;
		var extra = (content.badges || []).map(function (b) {
			return '<span class="hub-badge">' + escapeHtml(b) + '</span>';
		}).join('');
		var build = box.getAttribute('data-hub-build');
		if (build) extra += '<span class="hub-badge">' + escapeHtml(L.build) + ' ' + escapeHtml(build) + '</span>';
		box.insertAdjacentHTML('beforeend', extra);
	}

	function renderMaintain(content) {
		var box = document.getElementById('hub-maintain');
		var items = pathValue(content, 'pages.about.maintain');
		if (!box || !items || !items.length) return;
		box.innerHTML = items.map(function (item) {
			return '<div class="hub-card">' +
				'<span class="hub-card-eyebrow">' + escapeHtml(item.tag) + '</span>' +
				'<h4 class="hub-card-title">' + escapeHtml(item.title) + '</h4>' +
				'<p class="hub-card-body">' + escapeHtml(item.body) + '</p></div>';
		}).join('');
	}

	function renderProjects(content) {
		var box = document.getElementById('hub-projects');
		var items = pathValue(content, 'pages.about.projects');
		if (!box || !items || !items.length) return;
		box.innerHTML = items.map(function (item) {
			var url = safeUrl(item.url);
			if (!url) return '';
			return '<a class="hub-btn" ' + attrs(url, true) + '>' + escapeHtml(item.name) + '</a>';
		}).join('');
	}

	function renderSteps(content) {
		var box = document.getElementById('hub-steps');
		var items = pathValue(content, 'pages.tools.steps');
		if (!box || !items || !items.length) return;
		box.innerHTML = items.map(function (item, i) {
			return '<div class="hub-step"><span class="hub-step-num">' + (i + 1) + '</span>' +
				'<h4 class="hub-step-title">' + escapeHtml(item.title) + '</h4>' +
				'<p class="hub-step-body">' + escapeHtml(item.body) + '</p></div>';
		}).join('');
	}

	function renderBoundary(content) {
		var b = pathValue(content, 'pages.skills.boundary');
		if (!b) return;
		var lead = document.getElementById('hub-boundary-lead');
		var points = document.getElementById('hub-boundary-points');
		if (lead && b.lead) lead.textContent = b.lead;
		if (points && b.points && b.points.length) {
			points.innerHTML = b.points.map(function (p) {
				return '<li>' + escapeHtml(p) + '</li>';
			}).join('');
		}
	}

	function show(section, targetId, html) {
		var sec = document.querySelector('.hub [data-hub-section="' + section + '"]');
		var box = document.getElementById(targetId);
		if (!sec || !box || !html) return;
		box.innerHTML = html;
		sec.hidden = false;
	}

	function tagsHtml(tags) {
		if (!tags || !tags.length) return '';
		return '<div class="hub-tags">' + tags.map(function (tag) {
			return '<span class="hub-tag">' + escapeHtml(tag) + '</span>';
		}).join('') + '</div>';
	}

	function metaHtml(item) {
		var sourceUrl = safeUrl(item.source_url);
		var html = '<div class="hub-meta">';
		if (item.version) html += '<span class="hub-badge">v' + escapeHtml(item.version) + '</span>';
		if (sourceUrl) html += '<a class="hub-source" ' + attrs(sourceUrl, true) + '>' + escapeHtml(item.source || L.source) + '</a>';
		else if (item.source) html += '<span class="hub-source">' + escapeHtml(item.source) + '</span>';
		return html + '</div>';
	}

	function renderFeatures(data) {
		if (!data || !data.items || !data.items.length) return;
		var html = data.items.map(function (item) {
			var url = safeUrl(item.url);
			return '<div class="hub-feed-item"><div class="hub-feed-head">' +
				'<h4 class="hub-feed-title">' + escapeHtml(item.category) + '</h4>' +
				'<span class="hub-badge">' + escapeHtml(item.status) + '</span></div>' +
				'<p class="hub-feed-body">' + escapeHtml(item.desc) + '</p>' +
				(url ? '<div class="hub-feed-foot">' + btn(url, item.external, item.action || L.open) + '</div>' : '') +
				'</div>';
		}).join('');
		show('features', 'hub-features', html);
	}

	function renderTools(data) {
		if (!data || !data.items || !data.items.length) return;
		var html = data.items.map(function (item) {
			var url = safeUrl(item.url);
			return '<div class="hub-card">' +
				'<span class="hub-card-eyebrow">' + escapeHtml(item.kind || item.source || '') + '</span>' +
				'<div class="hub-card-title"><h4>' + escapeHtml(item.title) + '</h4><span class="hub-badge hub-badge-accent">' + escapeHtml(item.status) + '</span></div>' +
				'<p class="hub-card-summary">' + escapeHtml(item.summary) + '</p>' +
				'<p class="hub-card-body">' + escapeHtml(item.description) + '</p>' +
				tagsHtml(item.tags) +
				'<div class="hub-card-foot">' + metaHtml(item) + btn(url, item.external, item.action || L.open, true) + '</div></div>';
		}).join('');
		show('tools', 'hub-tools', html);
	}

	function renderSkills(data) {
		if (!data || !data.items || !data.items.length) return;
		var html = data.items.map(function (item) {
			var url = safeUrl(item.download);
			var platforms = (item.platforms || []).map(function (p) { return escapeHtml(p); });
			var tags = (item.tags || []).concat(platforms);
			return '<div class="hub-card">' +
				'<span class="hub-card-eyebrow">' + escapeHtml(item.id || '') + '</span>' +
				'<div class="hub-card-title"><h4>' + escapeHtml(item.title) + '</h4><span class="hub-badge hub-badge-accent">' + escapeHtml(item.status) + '</span></div>' +
				'<p class="hub-card-summary">' + escapeHtml(item.summary) + '</p>' +
				'<p class="hub-card-body">' + escapeHtml(item.description) + '</p>' +
				tagsHtml(tags) +
				'<div class="hub-card-foot">' + metaHtml(item) + btn(url, false, L.download, true) + '</div></div>';
		}).join('');
		show('skills', 'hub-skills', html);
	}

	function renderPromotion(data) {
		if (!data || !data.items || !data.items.length) return;
		var html = data.items.map(function (item) {
			var url = safeUrl(item.url);
			var sourceUrl = safeUrl(item.source_url);
			var source = sourceUrl
				? '<a class="hub-source" ' + attrs(sourceUrl, true) + '>' + escapeHtml(item.source) + '</a>'
				: (item.source ? '<span class="hub-source">' + escapeHtml(item.source) + '</span>' : '');
			return '<div class="hub-card">' +
				(item.tag ? '<span class="hub-card-eyebrow">' + escapeHtml(item.tag) + '</span>' : '') +
				'<h4 class="hub-card-title">' + escapeHtml(item.title) + '</h4>' +
				'<p class="hub-card-body">' + escapeHtml(item.body) + '</p>' +
				'<div class="hub-card-foot">' + source + btn(url, item.external, item.cta || L.more) + '</div></div>';
		}).join('');
		show('promotion', 'hub-promotion', html);
	}

	function renderQuickLinks(data) {
		if (!data || !data.links || !data.links.length) return;
		var html = data.links.map(function (link) {
			var url = safeUrl(link.url);
			if (!url) return '';
			return '<a class="hub-tile" ' + attrs(url, link.external) + '>' +
				'<span class="hub-tile-icon">' + escapeHtml(link.icon || '→') + '</span>' +
				'<span class="hub-tile-name">' + escapeHtml(link.name) + '</span></a>';
		}).join('');
		show('quicklinks', 'hub-quicklinks', html);
	}

	function renderAnnouncements(data) {
		if (!data || !data.items || !data.items.length) return;
		var html = data.items.map(function (item) {
			return '<div class="hub-feed-item"><div class="hub-feed-head">' +
				'<h4 class="hub-feed-title">' + escapeHtml(item.title) + '</h4>' +
				(item.date ? '<time>' + escapeHtml(item.date) + '</time>' : '') + '</div>' +
				'<p class="hub-feed-body">' + escapeHtml(item.body) + '</p></div>';
		}).join('');
		show('announcement', 'hub-announcement', html);
	}

	/* 版本分两层：quarter 是季度代号（进固件文件名，一季度可多次发版），
	   version 是具体发版号 YYMMDD。Hub 只展示最近 recent 条，完整历史走 archive_url。
	   JSON 保持全量，离线回退与在线内容一致，展示条数由渲染层统一控制。 */
	function renderReleases(data) {
		if (!data || !data.versions || !data.versions.length) return;
		var recent = parseInt(data.recent, 10);
		if (!(recent > 0)) recent = 2;
		var shown = data.versions.slice(0, recent);
		var html = '';

		if (data.quarter) {
			html += '<div class="hub-release-series">' +
				'<span class="hub-badge hub-badge-accent">' + escapeHtml(data.quarter) + '</span>' +
				'<span class="hub-release-series-note">' + escapeHtml(data.series_label || '') + '</span>' +
				'</div>';
		}

		html += shown.map(function (ver) {
			return '<div class="hub-release"><div class="hub-release-head">' +
				'<span class="hub-release-version">v' + escapeHtml(ver.version) + '</span>' +
				(ver.quarter ? '<span class="hub-tag">' + escapeHtml(ver.quarter) + '</span>' : '') +
				'<time class="hub-release-date">' + escapeHtml(ver.date) + '</time></div>' +
				'<ul class="hub-changes">' + (ver.changes || []).map(function (c) {
					return '<li>' + escapeHtml(c) + '</li>';
				}).join('') + '</ul></div>';
		}).join('');

		var archive = safeUrl(data.archive_url);
		if (archive) {
			html += '<div class="hub-release-archive">' +
				btn(archive, true, data.archive_label || '在 GitHub 查看完整更新日志') +
				'</div>';
		}
		show('changelog', 'hub-changelog', html);
	}

	function renderGuide(content) {
		var box = document.getElementById('hub-guide');
		var items = pathValue(content, 'pages.about.guide.items');
		if (!box || !items || !items.length) return;
		box.innerHTML = items.map(function (item) {
			return '<div class="hub-card">' +
				'<span class="hub-card-eyebrow">' + escapeHtml(item.tag || '') + '</span>' +
				'<h4 class="hub-card-title">' + escapeHtml(item.title || '') + '</h4>' +
				'<p class="hub-card-body">' + escapeHtml(item.body || '') + '</p>' +
				'<div class="hub-card-foot"><code class="hub-guide-path">' + escapeHtml(item.path || '') + '</code></div></div>';
		}).join('');
	}

	function tourDone() {
		try { localStorage.setItem('wrtafterai.tour.seen', '1'); } catch (e) {}
		var box = document.getElementById('hub-tour');
		if (box) box.hidden = true;
	}

	function renderTour(content) {
		if (window.WA_HUB_TOUR_SEEN === true) return;
		try { if (localStorage.getItem('wrtafterai.tour.seen') === '1') return; } catch (e) {}
		var box = document.getElementById('hub-tour');
		if (!box) return;
		var steps = pathValue(content, 'tour.steps') || [];
		if (!steps.length) return;
		var i = 0;
		var title = document.getElementById('hub-tour-title');
		var body = document.getElementById('hub-tour-body');
		var path = document.getElementById('hub-tour-path');
		var count = document.getElementById('hub-tour-count');
		var next = document.getElementById('hub-tour-next');
		var skip = document.getElementById('hub-tour-skip');
		var close = document.getElementById('hub-tour-close');

		function paint() {
			var st = steps[i] || {};
			title.textContent = st.title || '';
			body.textContent = st.body || '';
			path.textContent = st.path || '';
			count.textContent = (i + 1) + ' / ' + steps.length;
			next.textContent = (i === steps.length - 1)
				? ((content.tour && content.tour.finish) || '完成') : ((content.tour && content.tour.next) || '下一步');
		}
		function finish() {
			if (i < steps.length - 1) { i += 1; paint(); return; }
			tourDone();
			window.location.href = '?wa_tour=1';
		}
		next.addEventListener('click', finish);
		close.addEventListener('click', function () { window.location.href = '?wa_tour=1'; });
		skip.addEventListener('click', function () { tourDone(); window.location.href = '?wa_tour=1'; });
		paint();
		box.hidden = false;
	}

	function applyContent(content) {
		if (!content) return;
		if (content.labels) {
			for (var k in content.labels)
				if (Object.prototype.hasOwnProperty.call(content.labels, k)) L[k] = content.labels[k];
		}
		applyText(content);
		renderNav(content, PAGE);
		renderBadges(content);
		if (PAGE == 'about') { renderGuide(content); renderMaintain(content); renderProjects(content); }
		else if (PAGE == 'tools') renderSteps(content);
		else if (PAGE == 'skills') renderBoundary(content);
	}

	// 后台每日同步官网内容：串行低并发、不阻塞渲染、失败静默。
	function backgroundSync() {
		if (OFFLINE || FORCE_REMOTE) return;
		var last = 0;
		try { last = parseInt(localStorage.getItem(SYNC_KEY) || '0', 10) || 0; } catch (e) {}
		if (Date.now() - last < SYNC_TTL) return;
		try { localStorage.setItem(SYNC_KEY, String(Date.now())); } catch (e) {}
		var i = 0, synced = 0;
		function next() {
			if (i >= SYNC_FILES.length) {
				console.log('[WrtAfterAI] background sync done: ' + synced + '/' + SYNC_FILES.length);
				return;
			}
			var file = SYNC_FILES[i++];
			loadJSON(REMOTE, file)
				.catch(function () { return loadJSON(SECONDARY, file); })
				.then(function (data) { writeCache(file, data, SYNC_TTL); synced++; })
				.catch(function () {})
				.then(next);
		}
		next();
	}

	function loadPage() {
		if (PAGE == 'about') {
			fetchJSON('features.json', renderFeatures);
			fetchJSON('promotion.json', renderPromotion);
			fetchJSON('quick-links.json', renderQuickLinks);
			fetchJSON('announcement.json', renderAnnouncements);
		} else if (PAGE == 'tools') {
			fetchJSON('tools.json', renderTools);
		} else if (PAGE == 'skills') {
			fetchJSON('skills.json', renderSkills);
		} else if (PAGE == 'releases') {
			fetchJSON('changelog.json', renderReleases);
			fetchJSON('announcement.json', renderAnnouncements);
		}
	}

	document.addEventListener('DOMContentLoaded', function () {
		applyTheme();
		fetchJSON('content.json', function (content) { applyContent(content); renderTour(content); });
		loadPage();
		// 首屏渲染完成后再后台同步，绝不阻塞显示
		setTimeout(backgroundSync, 1500);
	});
})();
