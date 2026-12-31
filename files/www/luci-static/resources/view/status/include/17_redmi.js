'use strict';
'require baseclass';
'require fs';

return baseclass.extend({
	title: 'Redmi AX3000',

	load: function() {
		return Promise.all([
			L.resolveDefault(fs.trimmed('/sys/devices/system/cpu/cpufreq/policy0/scaling_cur_freq'), ''),
			L.resolveDefault(fs.trimmed('/tmp/cr880x-bdf.bound'), '')
		]);
	},

	render: function(data) {
		return E('table', { 'class': 'table' }, [
			[ 'CPU 频率', +data[0] ? (+data[0] / 1000) + ' MHz' : '—' ],
			[ '2.4 GHz BDF', data[1] || '—' ]
		].map(function(row) {
			return E('tr', { 'class': 'tr' }, [
				E('td', { 'class': 'td left', 'width': '33%' }, row[0]),
				E('td', { 'class': 'td left' }, row[1])
			]);
		}));
	}
});
