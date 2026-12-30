import 'api_exception.dart';
import 'attendance_service.dart';
import 'company_time.dart';
import 'config.dart';
import 'leave_service.dart';

/// Where everyone checks in. HR can change it while the server runs.
class Office {
  Office({required this.name, required this.latitude, required this.longitude});

  String name;
  double latitude;
  double longitude;

  /// Throws [ApiException] and changes nothing if any value is invalid.
  void updateFromJson(Map<String, Object?> json) {
    final name = json['name'];
    final latitude = json['latitude'];
    final longitude = json['longitude'];
    _throwIfInvalid('The office details are invalid.', {
      if (!_isText(name)) 'name': _textRule,
      if (latitude is! num || latitude.abs() > 90)
        'latitude': 'Must be between -90 and 90.',
      if (longitude is! num || longitude.abs() > 180)
        'longitude': 'Must be between -180 and 180.',
    });
    this.name = (name as String).trim();
    this.latitude = (latitude as num).toDouble();
    this.longitude = (longitude as num).toDouble();
  }

  Map<String, Object> toJson() => {
    'name': name,
    'latitude': latitude,
    'longitude': longitude,
  };
}

/// One employee, with their own attendance and leave.
class Employee {
  Employee({
    required this.id,
    required this.name,
    required this.department,
    required this.radiusMetres,
    required Office office,
    required CompanyTime time,
    bool withSampleData = false,
  }) : leave = LeaveService(time, withSampleData: withSampleData) {
    attendance = AttendanceService(
      office,
      time,
      // Read each time, because HR can change it.
      radiusMetres: () => radiusMetres,
      withSampleData: withSampleData,
    );
  }

  final String id;
  String name;
  String department;

  /// How far from the office this employee may check in or out.
  double radiusMetres;

  final LeaveService leave;
  late final AttendanceService attendance;

  Map<String, Object> toJson() => {
    'id': id,
    'name': name,
    'department': department,
    'radiusMetres': radiusMetres,
  };
}

class EmployeeDirectory {
  EmployeeDirectory(MockServerConfig config, this._time)
    : _defaultRadius = config.radiusMetres,
      office = Office(
        name: 'REBS Head Office',
        latitude: config.officeLatitude,
        longitude: config.officeLongitude,
      ) {
    _employees[defaultId] = Employee(
      id: defaultId,
      name: 'Asha Menon',
      department: 'Product Engineering',
      radiusMetres: _defaultRadius,
      office: office,
      time: _time,
      withSampleData: true,
    );
  }

  /// Used when a request does not say which employee it is for.
  static const defaultId = 'EMP-1042';

  static const _maxRadius = 50000;
  static final _idPattern = RegExp(r'^[A-Z0-9-]{1,20}$');

  final CompanyTime _time;
  final double _defaultRadius;
  final Office office;
  final _employees = <String, Employee>{};

  Iterable<Employee> get all => _employees.values;

  Employee find(String id) =>
      _employees[id.trim().toUpperCase()] ??
      (throw ApiException(
        404,
        'EMPLOYEE_NOT_FOUND',
        'There is no employee with ID $id.',
      ));

  Employee add(Map<String, Object?> json) {
    final rawId = json['id'];
    final id = rawId is String ? rawId.trim().toUpperCase() : '';
    _validate(json, {
      if (!_idPattern.hasMatch(id))
        'id': 'Use 1 to 20 letters, digits or hyphens.',
    });
    if (_employees.containsKey(id)) {
      const message = 'This ID is already in use.';
      throw const ApiException(
        409,
        'EMPLOYEE_ALREADY_EXISTS',
        message,
        fields: {'id': message},
      );
    }
    return _employees[id] = Employee(
      id: id,
      name: (json['name'] as String).trim(),
      department: (json['department'] as String).trim(),
      radiusMetres: _radiusFrom(json) ?? _defaultRadius,
      office: office,
      time: _time,
    );
  }

  Employee update(String id, Map<String, Object?> json) {
    final employee = find(id);
    _validate(json, const {});
    return employee
      ..name = (json['name'] as String).trim()
      ..department = (json['department'] as String).trim()
      ..radiusMetres = _radiusFrom(json) ?? employee.radiusMetres;
  }

  static void _validate(
    Map<String, Object?> json,
    Map<String, String> otherErrors,
  ) {
    final radius = json['radiusMetres'];
    _throwIfInvalid('The employee details are invalid.', {
      ...otherErrors,
      if (!_isText(json['name'])) 'name': _textRule,
      if (!_isText(json['department'])) 'department': _textRule,
      if (radius != null &&
          (radius is! num || radius <= 0 || radius > _maxRadius))
        'radiusMetres': 'Must be more than 0 and at most $_maxRadius.',
    });
  }

  static double? _radiusFrom(Map<String, Object?> json) =>
      (json['radiusMetres'] as num?)?.toDouble();
}

const _textRule = 'Enter 1 to 80 characters.';

bool _isText(Object? value) =>
    value is String && value.trim().isNotEmpty && value.trim().length <= 80;

void _throwIfInvalid(String message, Map<String, String> fields) {
  if (fields.isEmpty) return;
  throw ApiException(422, 'VALIDATION_FAILED', message, fields: fields);
}
