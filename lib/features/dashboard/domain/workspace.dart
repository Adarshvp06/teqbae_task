import 'package:teqbae_task/core/location/distance.dart';

/// Everything returned by `GET /employee/me`.
class Workspace {
  const Workspace({
    required this.employee,
    required this.office,
    required this.companyTimezone,
  });

  factory Workspace.fromJson(Map<String, dynamic> json) => Workspace(
    employee: Employee.fromJson(json['employee'] as Map<String, dynamic>),
    office: Office.fromJson(json['office'] as Map<String, dynamic>),
    companyTimezone: json['companyTimezone'] as String,
  );

  final Employee employee;
  final Office office;
  final String companyTimezone;

  Map<String, dynamic> toJson() => {
    'employee': employee.toJson(),
    'office': office.toJson(),
    'companyTimezone': companyTimezone,
  };
}

class Employee {
  const Employee({
    required this.id,
    required this.name,
    required this.department,
  });

  factory Employee.fromJson(Map<String, dynamic> json) => Employee(
    id: json['id'] as String,
    name: json['name'] as String,
    department: json['department'] as String,
  );

  final String id;
  final String name;
  final String department;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'department': department,
  };
}

class Office {
  const Office({
    required this.name,
    required this.latitude,
    required this.longitude,
    required this.radiusMetres,
  });

  factory Office.fromJson(Map<String, dynamic> json) => Office(
    name: json['name'] as String,
    latitude: (json['latitude'] as num).toDouble(),
    longitude: (json['longitude'] as num).toDouble(),
    radiusMetres: (json['radiusMetres'] as num).toDouble(),
  );

  final String name;
  final double latitude;
  final double longitude;
  final double radiusMetres;

  double distanceTo(double latitude, double longitude) => distanceInMetres(
    fromLatitude: this.latitude,
    fromLongitude: this.longitude,
    toLatitude: latitude,
    toLongitude: longitude,
  );

  /// Exactly on the limit is allowed.
  bool permits(double latitude, double longitude) =>
      distanceTo(latitude, longitude) <= radiusMetres;

  Map<String, dynamic> toJson() => {
    'name': name,
    'latitude': latitude,
    'longitude': longitude,
    'radiusMetres': radiusMetres,
  };
}
