class Waypoint {
   double lat;
   double lon;
   double alt;
   double speed;

  Waypoint({
    required this.lat,
    required this.lon,
    required this.alt,
    required this.speed,
  });

  Map<String, dynamic> toJson() => {
    'lat': lat,
    'lon': lon,
    'alt': alt,
    'speed': speed,
  };

  factory Waypoint.fromJson(Map<String, dynamic> json) => Waypoint(
    lat: json['lat'],
    lon: json['lon'],
    alt: json['alt'],
    speed: json['speed'],
  );
}
