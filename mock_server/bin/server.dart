import 'dart:io';

import 'package:args/args.dart';
import 'package:mock_server/mock_server.dart';

Future<void> main(List<String> arguments) async {
  const defaults = MockServerConfig();
  final parser = ArgParser()
    ..addOption(
      'host',
      defaultsTo: '127.0.0.1',
      help: 'Use 0.0.0.0 to allow a phone on the same Wi-Fi.',
    )
    ..addOption('port', defaultsTo: '8080')
    ..addOption('office-lat', defaultsTo: '${defaults.officeLatitude}')
    ..addOption('office-lng', defaultsTo: '${defaults.officeLongitude}')
    ..addOption(
      'radius',
      defaultsTo: '${defaults.radiusMetres}',
      help: 'Metres.',
    )
    ..addOption('timezone', defaultsTo: defaults.timezone, help: 'IANA name.')
    ..addOption('admin-key', help: 'HR access key. Random by default.')
    ..addFlag('help', abbr: 'h', negatable: false);

  final ArgResults options;
  final MockServer mock;
  final int port;
  try {
    options = parser.parse(arguments);
    if (options.flag('help')) {
      stdout.writeln(parser.usage);
      return;
    }
    port = int.parse(options.option('port')!);
    mock = MockServer(
      config: MockServerConfig(
        officeLatitude: double.parse(options.option('office-lat')!),
        officeLongitude: double.parse(options.option('office-lng')!),
        radiusMetres: double.parse(options.option('radius')!),
        timezone: options.option('timezone')!,
        adminKey: options.option('admin-key'),
      ),
    );
  } on Exception catch (e) {
    stderr
      ..writeln('Invalid options: $e')
      ..writeln(parser.usage);
    exitCode = 64;
    return;
  }

  final server = await mock.start(
    host: options.option('host')!,
    port: port,
    log: true,
  );
  stdout.writeln(
    'Mock API on http://${server.address.host}:${server.port} '
    '(office ${mock.config.officeLatitude}, ${mock.config.officeLongitude}, '
    '${mock.config.radiusMetres.round()} m, ${mock.config.timezone})',
  );
  // The part after # stays in the browser and is never sent in a request, so
  // the key does not end up in server logs.
  stdout.writeln(
    'HR admin: http://${server.address.host}:${server.port}/admin'
    '#key=${mock.adminKey}',
  );
}
