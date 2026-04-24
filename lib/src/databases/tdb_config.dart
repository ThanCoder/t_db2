class TDB2Config {
  final String magic;
  final int version;
  final bool autoCompact;

  const TDB2Config({
    this.magic = 'TDB2',
    this.version = 1,
    this.autoCompact = true,
  });

  factory TDB2Config.empty() {
    return TDB2Config();
  }

  TDB2Config copyWith({String? magic, int? version, bool? autoCompact}) {
    return TDB2Config(
      magic: magic ?? this.magic,
      version: version ?? this.version,
      autoCompact: autoCompact ?? this.autoCompact,
    );
  }
}
