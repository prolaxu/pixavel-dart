const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// Plain formats that need no package. An app with its own dates or money overrides
/// `PixavelHost.format` and may still call this for the rest. A value that is no date or
/// number comes back as it is.
String formatValue(String kind, String text) => switch (kind) {
  'date' => _onDate(text, _date),
  'time' => _onDate(text, _time),
  'datetime' => _onDate(text, (at) => '${_date(at)}, ${_time(at)}'),
  'number' => num.tryParse(text) == null ? text : _grouped(text),
  _ => text,
};

String _onDate(String text, String Function(DateTime) format) {
  final at = DateTime.tryParse(text);
  // Only a time that says it is UTC is moved to the phone's own zone.
  return at == null ? text : format(at.isUtc ? at.toLocal() : at);
}

String _date(DateTime at) => '${at.day} ${_months[at.month - 1]} ${at.year}';

String _time(DateTime at) => '${_two(at.hour)}:${_two(at.minute)}';

String _two(int n) => '$n'.padLeft(2, '0');

String _grouped(String number) {
  final [whole, ...fraction] = number.split('.');
  return [whole.replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},'), ...fraction].join('.');
}
