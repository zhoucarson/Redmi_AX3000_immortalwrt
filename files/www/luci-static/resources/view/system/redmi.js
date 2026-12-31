'use strict';
'require view';
'require form';
'require fs';

var policy = '/sys/devices/system/cpu/cpufreq/policy0/scaling_';

function read(path) {
	return L.resolveDefault(fs.trimmed(path), '');
}

return view.extend({
	load: function() {
		return Promise.all([
			read('/tmp/cr880x-bdf.bound'),
			read(policy + 'max_freq'),
			read(policy + 'available_frequencies'),
			read(policy + 'available_governors')
		]);
	},

	render: function(data) {
		var m = new form.Map('redmi', 'Redmi AX3000',
			'保存并应用后，请重启路由器使无线板级数据和 CPU 设置生效。');
		m.chain('pbuf');
		var s = m.section(form.NamedSection, 'bdf', 'wireless', '2.4 GHz 无线板级数据');
		var o = s.option(form.DummyValue, '_active', '本次启动选择');
		o.cfgvalue = function() { return data[0] || '未确认，请检查系统日志'; };
		o = s.option(form.ListValue, 'mode', '下次启动模式',
			'自动模式读取 bdata。识别冲突或专用文件校验失败时使用默认数据。仅在确认主板型号后手动选择。');
		o.value('auto', '自动识别');
		o.value('m81', 'M81 / RA81 · EPA b24');
		o.value('m79a', 'M79A · IPA b10');
		o.value('default', '仓库默认');
		o.rmempty = false;

		m.chain('nss');
		s = m.section(form.NamedSection, 'general', 'nss', 'NSS 硬件加速',
			'切换加速后重启生效。可在“状态”中查看实际加速的连接。');
		s.uciconfig = 'nss';
		o = s.option(form.Flag, 'enabled', '启用 NSS');
		o.rmempty = false;
		o = s.option(form.Flag, 'wifi_offload', '无线加速', '仅在启用 NSS 后生效。');
		o.rmempty = false;
		[ 'tcp', 'udp' ].forEach(function(proto) {
			var ports = s.option(form.Value, proto + '_denied_ports',
				proto.toUpperCase() + ' 排除端口', '源或目标端口命中时交由 Linux 转发。用空格分隔，最多 32 个。');
			ports.cfgvalue = function(id) {
				var v = this.map.data.get('nss', id, this.option);
				return Array.isArray(v) ? v.join(' ') : (v || '');
			};
			ports.validate = function(id, value) {
				if (!value.trim()) return true;
				var list = value.trim().split(/\s+/);
				return (list.length <= 32 && list.every(function(p) {
					return /^\d{1,5}$/.test(p) && +p > 0 && +p <= 65535;
				})) || '请输入最多 32 个 1 到 65535 之间的端口号。';
			};
		});

		s = m.section(form.NamedSection, 'opt', 'general', 'CPU 调频');
		s.uciconfig = 'pbuf';
		o = s.option(form.DummyValue, '_limit', '当前频率上限');
		o.cfgvalue = function() { return +data[1] ? (+data[1] / 1000) + ' MHz' : '无法读取'; };
		var freqs = data[2].split(/\s+/).filter(function(f) {
			return f === '1008000' || f === '1296000';
		});
		if (freqs.length) {
			o = s.option(form.ListValue, 'scaling_max_freq', '最高频率',
				'建议保持 1008 MHz。1296 MHz 属于超频，部分设备可能出现内存错误或重启。');
			freqs.forEach(function(f) { o.value(f, (+f / 1000) + ' MHz'); });
			o.rmempty = false;
		}
		var governors = data[3].split(/\s+/).filter(function(g) {
			return g === 'schedutil' || g === 'performance';
		});
		if (governors.length) {
			o = s.option(form.ListValue, 'scaling_governor', '调度策略');
			o.value('', '内核默认');
			governors.forEach(function(g) { o.value(g); });
		}
		return m.render();
	}
});
