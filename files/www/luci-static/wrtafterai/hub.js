/**
 * WrtAfterAI Hub - shared data loader and primitive renderers.
 * 官网 gh-pages 主源 → GitHub raw 次选 → 固件内本地回退，6 小时缓存。
 * 全部走 JSON 动态加载并用主题原语渲染；不使用 iframe，避免跨源框中框、
 * 主题变量不共享、明暗不同步与离线空白。
 */
(function () {
	'use strict';

	var REMOTE = window.WA_HUB_REMOTE || 'https://wrt.afterai.tech/data';
	var SECONDARY = window.WA_HUB_SECONDARY || 'https://raw.githubusercontent.com/gitHardie/wrtafterai/main/files/www/luci-static/wrtafterai/data';
	var LOCAL = window.WA_HUB_DATA_ROOT || '/luci-static/wrtafterai/data';
	var OFFLINE = window.WA_HUB_OFFLINE === true;
	var PREFIX = 'wrtafterai.hub.';
	var TTL = 6 * 60 * 60 * 1000;

	function readCache(key) {
		try {
			var raw = localStorage.getItem(PREFIX + key);
			if (!raw) return null;
			var entry = JSON.parse(raw);
			if (!entry || !entry.ts || Date.now() - entry.ts > TTL) return null;
			return entry.data;
		} catch (e) { return null; }
	}

	function writeCache(key, data) {
		try { localStorage.setItem(PREFIX + key, JSON.stringify({ ts: Date.now(), data: data })); } catch (e) {}
	}

	function loadJSON(base, file) {
		return fetch(base + '/' + file + '?_=' + Date.now(), {
			cache: 'no-cache',
			headers: { Accept: 'application/json' }
		}).then(function (res) {
			if (!res.ok) throw new Error('http ' + res.status);
			return res.json();
		});
	}

	function fetchJSON(file, callback) {
		var cached = readCache(file);
		if (cached) { callback(cached); return; }
		var chain = OFFLINE ? Promise.reject(new Error('offline')) : loadJSON(REMOTE, file);
		chain
			.catch(function () {
				return OFFLINE ? Promise.reject(new Error('offline')) : loadJSON(SECONDARY, file);
			})
			.catch(function () { return loadJSON(LOCAL, file); })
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

	function cta(url, external, label) {
		if (!url) return '';
		return '<a class="cbi-button wa-hub-cta wa-badge primary" ' + attrs(url, external) + '>' + escapeHtml(label || '打开') + ' →</a>';
	}

	function show(sectionId, contentId, html) {
		var section = document.getElementById(sectionId);
		var content = document.getElementById(contentId);
		if (!section || !content || !html) return;
		content.innerHTML = html;
		section.style.display = 'block';
	}

	function tagsHtml(tags) {
		if (!tags || !tags.length) return '';
		return '<div class="wa-cluster wa-hub-tags">' + tags.map(function (tag) {
			return '<span class="wa-badge">' + escapeHtml(tag) + '</span>';
		}).join('') + '</div>';
	}

	function renderFeatures(data) {
		if (!data || !data.items || !data.items.length) return;
		var html = data.items.map(function (item) {
			var url = safeUrl(item.url);
			return '<div class="wa-feed-item">' +
				'<div class="wa-feed-head"><h4>' + escapeHtml(item.category) + '</h4><span class="wa-badge">' + escapeHtml(item.status) + '</span></div>' +
				'<p class="wa-feed-body">' + escapeHtml(item.desc) + '</p>' +
				(url ? cta(url, item.external, item.action || '入口') : '') +
				'</div>';
		}).join('');
		show('features-section', 'features-content', html);
	}

	function renderTools(data) {
		if (!data || !data.items || !data.items.length) return;
		var html = data.items.map(function (item) {
			var url = safeUrl(item.url);
			var sourceUrl = safeUrl(item.source_url);
			return '<article class="wa-feed-item">' +
				'<div class="wa-feed-head"><h4>' + escapeHtml(item.title) + '</h4><span class="wa-badge">' + escapeHtml(item.status) + '</span></div>' +
				'<p class="wa-feed-summary">' + escapeHtml(item.summary) + '</p>' +
				'<p class="wa-feed-body">' + escapeHtml(item.description) + '</p>' +
				tagsHtml(item.tags) +
				'<div class="wa-cluster"><span class="wa-badge">v' + escapeHtml(item.version) + '</span>' +
				(sourceUrl ? '<a class="wa-badge" ' + attrs(sourceUrl, true) + '>' + escapeHtml(item.source) + '</a>' : '<span class="wa-badge">' + escapeHtml(item.source) + '</span>') +
				cta(url, item.external, item.action || '打开') + '</div></article>';
		}).join('');
		show('tools-section', 'tools-content', html);
	}

	function renderSkills(data) {
		if (!data || !data.items || !data.items.length) return;
		var html = data.items.map(function (item) {
			var url = safeUrl(item.download);
			var sourceUrl = safeUrl(item.source_url);
			var platforms = (item.platforms || []).map(function (p) { return '<span class="wa-badge">' + escapeHtml(p) + '</span>'; }).join('');
			return '<article class="wa-feed-item">' +
				'<div class="wa-feed-head"><h4>' + escapeHtml(item.title) + '</h4><span class="wa-badge">' + escapeHtml(item.status) + '</span></div>' +
				'<p class="wa-feed-summary">' + escapeHtml(item.summary) + '</p>' +
				'<p class="wa-feed-body">' + escapeHtml(item.description) + '</p>' +
				tagsHtml(item.tags) +
				(platforms ? '<div class="wa-cluster">' + platforms + '</div>' : '') +
				'<div class="wa-cluster"><span class="wa-badge">v' + escapeHtml(item.version) + '</span>' +
				(sourceUrl ? '<a class="wa-badge" ' + attrs(sourceUrl, true) + '>' + escapeHtml(item.source) + '</a>' : '<span class="wa-badge">' + escapeHtml(item.source) + '</span>') +
				cta(url, false, '下载 Skill') + '</div></article>';
		}).join('');
		show('skills-section', 'skills-content', html);
	}

	function renderPromotion(data) {
		if (!data || !data.items || !data.items.length) return;
		var html = data.items.map(function (item) {
			var url = safeUrl(item.url);
			var sourceUrl = safeUrl(item.source_url);
			return '<article class="wa-object">' +
				'<div class="wa-object-body">' +
				(item.tag ? '<span class="wa-badge primary">' + escapeHtml(item.tag) + '</span>' : '') +
				'<h4>' + escapeHtml(item.title) + '</h4>' +
				'<p class="wa-feed-body">' + escapeHtml(item.body) + '</p>' +
				'<div class="wa-hub-reco-foot">' +
				(sourceUrl ? '<a class="wa-hub-source" ' + attrs(sourceUrl, true) + '>' + escapeHtml(item.source) + '</a>' : (item.source ? '<span class="wa-hub-source">' + escapeHtml(item.source) + '</span>' : '')) +
				cta(url, item.external, item.cta || '了解更多') + '</div>' +
				'</div></article>';
		}).join('');
		show('promotion-section', 'promotion-content', html);
	}

	function renderQuickLinks(data) {
		if (!data || !data.links || !data.links.length) return;
		var html = data.links.map(function (link) {
			var url = safeUrl(link.url);
			if (!url) return '';
			return '<a class="wa-hub-link-card" ' + attrs(url, link.external) + '><span>' + escapeHtml(link.icon || '→') + '</span><strong>' + escapeHtml(link.name) + '</strong></a>';
		}).join('');
		show('quicklinks-section', 'quicklinks-content', html);
	}

	function renderAnnouncements(data) {
		if (!data || !data.items || !data.items.length) return;
		var html = data.items.map(function (item) {
			return '<div class="wa-feed-item"><div class="wa-feed-head"><h4>' + escapeHtml(item.title) + '</h4>' +
				(item.date ? '<time>' + escapeHtml(item.date) + '</time>' : '') + '</div>' +
				'<p class="wa-feed-body">' + escapeHtml(item.body) + '</p></div>';
		}).join('');
		show('announcement-section', 'announcement-content', html);
	}

	function renderReleases(data) {
		if (!data || !data.versions || !data.versions.length) return;
		var html = data.versions.map(function (ver) {
			return '<article class="wa-feed-item"><div class="wa-feed-head"><h4>v' + escapeHtml(ver.version) + '</h4><time>' + escapeHtml(ver.date) + '</time></div>' +
				'<ul>' + (ver.changes || []).map(function (change) { return '<li>' + escapeHtml(change) + '</li>'; }).join('') + '</ul></article>';
		}).join('');
		show('changelog-section', 'changelog-content', html);
	}

	document.addEventListener('DOMContentLoaded', function () {
		var page = window.WA_HUB_PAGE || 'about';
		if (page == 'about') {
			fetchJSON('features.json', renderFeatures);
			fetchJSON('promotion.json', renderPromotion);
			fetchJSON('quick-links.json', renderQuickLinks);
			fetchJSON('announcement.json', renderAnnouncements);
		} else if (page == 'tools') {
			fetchJSON('tools.json', renderTools);
		} else if (page == 'skills') {
			fetchJSON('skills.json', renderSkills);
		} else if (page == 'releases') {
			fetchJSON('changelog.json', renderReleases);
			fetchJSON('announcement.json', renderAnnouncements);
		}
	});
})();
