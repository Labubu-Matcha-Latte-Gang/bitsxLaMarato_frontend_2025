const String _demoNowRaw = String.fromEnvironment('DEMO_NOW');
final DateTime? _demoNow =
    _demoNowRaw.isEmpty ? null : DateTime.tryParse(_demoNowRaw)?.toLocal();

/// Returns the current local time, or the fixed `DEMO_NOW` define when set.
DateTime now() => _demoNow ?? DateTime.now();
