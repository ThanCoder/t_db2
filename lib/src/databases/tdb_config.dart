// ignore_for_file: public_member_api_docs, sort_constructors_first
class TDB2Config {
  final String magic;
  final int version;
  final bool autoCompact;
  final int minDeletedSize;
  final int minDeletedCount;
  final int compactBufferSize;

  const TDB2Config({
    this.magic = 'TDB2',
    this.version = 1,
    this.autoCompact = true,
    this.minDeletedCount = 100,
    this.compactBufferSize = 64 * 1024, //64kb
    this.minDeletedSize = (1024 * 1024) * 2, //2mb
  });

  factory TDB2Config.empty() {
    return TDB2Config();
  }

  TDB2Config copyWith({
    String? magic,
    int? version,
    bool? autoCompact,
    int? minDeletedSize,
    int? minDeletedCount,
    int? compactBufferSize,
  }) {
    return TDB2Config(
      magic: magic ?? this.magic,
      version: version ?? this.version,
      autoCompact: autoCompact ?? this.autoCompact,
      minDeletedSize: minDeletedSize ?? this.minDeletedSize,
      minDeletedCount: minDeletedCount ?? this.minDeletedCount,
      compactBufferSize: compactBufferSize ?? this.compactBufferSize,
    );
  }
}
