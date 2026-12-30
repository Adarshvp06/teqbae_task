import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:teqbae_task/core/api/api_service.dart';
import 'package:teqbae_task/core/config/app_config.dart';
import 'package:teqbae_task/core/constants/constants.dart';
import 'package:teqbae_task/core/exception/custom_exception.dart';
import 'package:teqbae_task/core/extension/theme_extension.dart';
import 'package:teqbae_task/core/widgets/app_card.dart';
import 'package:teqbae_task/core/widgets/page_body.dart';
import 'package:teqbae_task/features/attendance/presentation/sync_controller.dart';

import '../data/dev_settings_controller.dart';
import '../data/mock_server_api.dart';
import '../domain/dev_settings.dart';

/// For reviewers. Not part of release builds.
class DevToolsScreen extends ConsumerWidget {
  const DevToolsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Reviewer tools')),
    body: PageBody(
      onRefresh: () async => ref.invalidate(mockServerStateProvider),
      children: const [_ServerCard(), _LocationCard(), _ScenarioCard()],
    ),
  );
}

class _ServerCard extends ConsumerStatefulWidget {
  const _ServerCard();

  @override
  ConsumerState<_ServerCard> createState() => _ServerCardState();
}

class _ServerCardState extends ConsumerState<_ServerCard> {
  late final _url = TextEditingController(text: ref.read(apiBaseUrlProvider));
  String? _error;

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final server = ref.watch(mockServerStateProvider);
    final status = switch (server) {
      AsyncValue(isLoading: true) => 'Connecting…',
      AsyncValue(:final error?) =>
        'Not connected. ${CustomException.fromError(error).message}',
      AsyncValue(:final value?) =>
        'Connected. Attendance events stored: ${value.attendanceEvents}.',
      _ => '',
    };

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionTitle('Server address'),
          gap,
          TextField(
            controller: _url,
            keyboardType: TextInputType.url,
            autocorrect: false,
            decoration: InputDecoration(
              hintText: 'https://example.ngrok-free.app',
              errorText: _error,
              errorMaxLines: 3,
            ),
          ),
          gap,
          Text(status, style: context.textTheme.bodySmall),
          gap,
          Wrap(
            spacing: padding,
            children: [
              FilledButton(onPressed: _save, child: const Text('Save address')),
              TextButton(
                onPressed: () {
                  _url.text = AppConfig.apiBaseUrl;
                  _apply(null);
                },
                child: const Text('Use default'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _save() {
    final url = parseBaseUrl(_url.text);
    if (url == null) {
      setState(
        () => _error = 'Enter an address that starts with http:// or https://.',
      );
      return;
    }
    _url.text = url;
    _apply(url == AppConfig.apiBaseUrl ? null : url);
  }

  Future<void> _apply(String? url) async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    await ref.read(devSettingsProvider.notifier).setApiBaseUrl(url);
    if (!mounted) return;
    ref.invalidate(mockServerStateProvider);
    // Sends pending events and reloads the screens from the new server.
    await ref.read(syncControllerProvider.notifier).sync();
  }
}

class _LocationCard extends ConsumerStatefulWidget {
  const _LocationCard();

  @override
  ConsumerState<_LocationCard> createState() => _LocationCardState();
}

class _LocationCardState extends ConsumerState<_LocationCard> {
  late final TextEditingController _latitude;
  late final TextEditingController _longitude;
  String? _latitudeError;
  String? _longitudeError;

  @override
  void initState() {
    super.initState();
    final settings = ref.read(devSettingsProvider);
    _latitude = TextEditingController(text: '${settings.customLatitude}');
    _longitude = TextEditingController(text: '${settings.customLongitude}');
  }

  @override
  void dispose() {
    _latitude.dispose();
    _longitude.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mode = ref.watch(devSettingsProvider.select((s) => s.locationMode));

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionTitle('Location'),
          gap,
          Wrap(
            spacing: padding,
            runSpacing: padding,
            children: [
              for (final (value, label) in const [
                (LocationMode.realGps, 'Real GPS'),
                (LocationMode.atOffice, 'At the office'),
                (LocationMode.outsideOffice, '500 m away'),
                (LocationMode.custom, 'Custom'),
              ])
                ChoiceChip(
                  label: Text(label),
                  selected: mode == value,
                  onSelected: (_) => ref
                      .read(devSettingsProvider.notifier)
                      .setLocationMode(value),
                ),
            ],
          ),
          if (mode == LocationMode.custom) ...[
            gapLarge,
            _coordinate('Latitude', _latitude, _latitudeError),
            gap,
            _coordinate('Longitude', _longitude, _longitudeError),
            gap,
            FilledButton(
              onPressed: _saveCustom,
              child: const Text('Save location'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _coordinate(
    String label,
    TextEditingController controller,
    String? error,
  ) => TextField(
    controller: controller,
    keyboardType: const TextInputType.numberWithOptions(
      signed: true,
      decimal: true,
    ),
    decoration: InputDecoration(
      labelText: label,
      errorText: error,
      errorMaxLines: 2,
    ),
  );

  Future<void> _saveCustom() async {
    final latitude = parseCoordinate(_latitude.text, limit: 90);
    final longitude = parseCoordinate(_longitude.text, limit: 180);
    setState(() {
      _latitudeError = latitude == null ? 'Enter -90 to 90.' : null;
      _longitudeError = longitude == null ? 'Enter -180 to 180.' : null;
    });
    if (latitude == null || longitude == null) return;

    FocusScope.of(context).unfocus();
    final messenger = ScaffoldMessenger.of(context);
    await ref
        .read(devSettingsProvider.notifier)
        .setCustomLocation(latitude, longitude);
    messenger.showSnackBar(const SnackBar(content: Text('Location saved.')));
  }
}

class _ScenarioCard extends ConsumerStatefulWidget {
  const _ScenarioCard();

  @override
  ConsumerState<_ScenarioCard> createState() => _ScenarioCardState();
}

class _ScenarioCardState extends ConsumerState<_ScenarioCard> {
  bool _onlyNext = true;

  @override
  Widget build(BuildContext context) {
    final server = ref.watch(mockServerStateProvider);
    final isConnected = server.hasValue && !server.hasError;
    final current = isConnected ? server.value!.scenario : null;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionTitle('Server behaviour'),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Only the next submission'),
            subtitle: const Text(
              'One check-in, check-out or leave request. Turn off to affect '
              'every matching request, including downloads.',
            ),
            value: _onlyNext,
            onChanged: (value) => setState(() => _onlyNext = value),
          ),
          gap,
          Wrap(
            spacing: padding,
            runSpacing: padding,
            children: [
              for (final scenario in MockScenario.values)
                ChoiceChip(
                  label: Text(scenario.label),
                  selected: scenario == current,
                  onSelected: isConnected
                      ? (_) => _run(
                          (api) => api.setScenario(
                            scenario,
                            onlyNextSubmission: _onlyNext,
                          ),
                          done: 'Server behaviour: ${scenario.label}.',
                        )
                      : null,
                ),
            ],
          ),
          gapLarge,
          OutlinedButton(
            onPressed: isConnected ? _reset : null,
            child: const Text('Reset server data'),
          ),
        ],
      ),
    );
  }

  Future<void> _reset() async {
    await _run((api) => api.reset(), done: 'Server data was reset.');
    // Reloads the screens from the fresh data.
    if (mounted) await ref.read(syncControllerProvider.notifier).sync();
  }

  Future<void> _run(
    Future<void> Function(MockServerApi api) action, {
    required String done,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    String message;
    try {
      await action(ref.read(mockServerApiProvider));
      message = done;
    } catch (e) {
      message = CustomException.fromError(e).message;
    }
    if (mounted) ref.invalidate(mockServerStateProvider);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}
