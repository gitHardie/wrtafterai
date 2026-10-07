/**
 * WrtAfterAI About Page - Dynamic Content Loader
 * Fetches remote content from GitHub raw for dynamic updates
 */

(function () {
	'use strict';

	// GitHub raw content base URL - change this to your repo/branch
	var GITHUB_RAW_BASE = 'https://raw.githubusercontent.com/gitHardie/wrtafterai/main/htdocs/luci-static/wrtafterai/data';

	// Fallback: use local data if remote fetch fails
	var LOCAL_DATA_BASE = '/luci-static/wrtafterai/data';

	/**
	 * Fetch JSON from URL with fallback
	 */
	function fetchJSON(filename, callback) {
		// Try remote first, then fall back to local
		fetch(GITHUB_RAW_BASE + '/' + filename + '?_=' + Date.now(), {
			cache: 'no-cache',
			headers: { 'Accept': 'application/json' }
		})
		.then(function (res) {
			if (!res.ok) throw new Error('Remote fetch failed');
			return res.json();
		})
		.catch(function () {
			// Fallback to local data
			return fetch(LOCAL_DATA_BASE + '/' + filename + '?_=' + Date.now(), { cache: 'no-cache' })
				.then(function (res) { return res.json(); });
		})
		.then(function (data) {
			if (callback) callback(data);
		})
		.catch(function (err) {
			console.log('[WrtAfterAI] Failed to load ' + filename + ':', err.message);
		});
	}

	/**
	 * Render announcements
	 */
	function renderAnnouncements(data) {
		if (!data || !data.items || data.items.length === 0) return;

		var section = document.getElementById('announcement-section');
		var content = document.getElementById('announcement-content');
		if (!section || !content) return;

		var html = '';
		data.items.forEach(function (item) {
			html += '<div class="wrtafterai-announcement-content">';
			html += '<div class="wrtafterai-announcement-title">' + escapeHtml(item.title) + '</div>';
			if (item.date) {
				html += '<div class="wrtafterai-announcement-date">' + escapeHtml(item.date) + '</div>';
			}
			if (item.body) {
				html += '<div class="wrtafterai-announcement-body">' + escapeHtml(item.body) + '</div>';
			}
			html += '</div>';
		});

		content.innerHTML = html;
		section.style.display = 'block';
	}

	/**
	 * Render quick links
	 */
	function renderQuickLinks(data) {
		if (!data || !data.links || data.links.length === 0) return;

		var section = document.getElementById('quicklinks-section');
		var content = document.getElementById('quicklinks-content');
		if (!section || !content) return;

		var html = '';
		data.links.forEach(function (link) {
			html += '<a href="' + escapeHtml(link.url) + '" class="wrtafterai-link-card"';
			if (link.external) html += ' target="_blank"';
			html += '>';
			html += '<span class="wrtafterai-link-card-icon">' + (link.icon || '🔗') + '</span>';
			html += '<span class="wrtafterai-link-card-name">' + escapeHtml(link.name) + '</span>';
			html += '</a>';
		});

		content.innerHTML = html;
		section.style.display = 'block';
	}

	/**
	 * Render changelog
	 */
	function renderChangelog(data) {
		if (!data || !data.versions || data.versions.length === 0) return;

		var section = document.getElementById('changelog-section');
		var content = document.getElementById('changelog-content');
		if (!section || !content) return;

		var html = '';
		// Show latest 3 versions
		var versions = data.versions.slice(0, 3);
		versions.forEach(function (ver) {
			html += '<div class="wrtafterai-changelog-item">';
			html += '<span class="wrtafterai-changelog-ver">' + escapeHtml(ver.version) + '</span>';
			if (ver.date) {
				html += '<span class="wrtafterai-changelog-date">' + escapeHtml(ver.date) + '</span>';
			}
			if (ver.changes && ver.changes.length > 0) {
				html += '<ul class="wrtafterai-changelog-list">';
				ver.changes.forEach(function (change) {
					html += '<li>' + escapeHtml(change) + '</li>';
				});
				html += '</ul>';
			}
			html += '</div>';
		});

		content.innerHTML = html;
		section.style.display = 'block';
	}

	/**
	 * Basic HTML escaping
	 */
	function escapeHtml(text) {
		if (!text) return '';
		var div = document.createElement('div');
		div.appendChild(document.createTextNode(text));
		return div.innerHTML;
	}

	// Initialize
	document.addEventListener('DOMContentLoaded', function () {
		fetchJSON('announcement.json', renderAnnouncements);
		fetchJSON('quick-links.json', renderQuickLinks);
		fetchJSON('changelog.json', renderChangelog);
	});

})();
