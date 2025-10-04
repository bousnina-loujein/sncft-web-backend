class PositionDoc {
  final String trainId;
  final double latitude;
  final double longitude;
  final int ts;
  final double? hdop;
  final int? satellites;
  final String? fix;

  PositionDoc({
    required this.trainId,
    required this.latitude,
    required this.longitude,
    required this.ts,
    this.hdop,
    this.satellites,
    this.fix,
  });

  factory PositionDoc.fromJson(Map<String, dynamic> j) => PositionDoc(
    trainId: j['trainId'] as String,
    latitude: (j['latitude'] as num).toDouble(),
    longitude: (j['longitude'] as num).toDouble(),
    ts: j['ts'] is int ? j['ts'] as int : DateTime.parse(j['ts']).millisecondsSinceEpoch,
    hdop: j['hdop'] == null ? null : (j['hdop'] as num).toDouble(),
    satellites: j['satellites'] as int?,
    fix: j['fix'] as String?,
  );
}
