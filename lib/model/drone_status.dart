class DroneStatus {
  final bool isConnected;
  final bool isPx4Connected;
  final bool isArmed;
  final String flightMode;
  final String missionStatus;
  final double x;
  final double y;
  final double z;
  final List<String> armErrors;

  DroneStatus({
    this.isConnected = false,
    this.isPx4Connected = false,
    this.isArmed = false,
    this.flightMode = '-',
    this.missionStatus = 'IDLE',
    this.x = 0.0,
    this.y = 0.0,
    this.z = 0.0,
    this.armErrors = const [],
  });

  DroneStatus copyWith({
    bool? isConnected,
    bool? isPx4Connected,
    bool? isArmed,
    String? flightMode,
    String? missionStatus,
    double? x,
    double? y,
    double? z,
    List<String>? armErrors,
  }) {
    return DroneStatus(
      isConnected: isConnected ?? this.isConnected,
      isPx4Connected: isPx4Connected ?? this.isPx4Connected,
      isArmed: isArmed ?? this.isArmed,
      flightMode: flightMode ?? this.flightMode,
      missionStatus: missionStatus ?? this.missionStatus,
      x: x ?? this.x,
      y: y ?? this.y,
      z: z ?? this.z,
      armErrors: armErrors ?? this.armErrors,
    );
  }
}
