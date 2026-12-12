import 'package:flutter/material.dart';
import '../services/app_log.dart';

import '../services/app_theme.dart';
import '../services/ha_probe.dart';
import '../services/settings_store.dart';

/// First-run setup: the Home Assistant address. The address is probed
/// before anything is saved — an unreachable address, a non-HA address,
/// or a declined certificate never saves.
///
/// Sign-in itself happens later, on Home Assistant's own page inside
/// the HA face WebView. This screen never asks for credentials.
class SetupScreen extends StatefulWidget {
  const SetupScreen({
    super.key,
    required this.settings,
    required this.onSaved,
    this.initialUrl,
    this.onSettings,
  });

  final SettingsStore settings;
  final void Function(String url) onSaved;

  /// Prefilled when returning from the HA face's "Change address" path.
  final String? initialUrl;

  /// Opens Settings. Null only when the caller has no settings route.
  final void Function()? onSettings;

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  late final TextEditingController _urlController;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController(text: widget.initialUrl ?? '');
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final base = normalizeHaBase(validateHaUrl(_urlController.text));
      var allowedHosts = await widget.settings.getAllowedHosts();
      var result =
          await HaProbe().probe(base, allowedHosts: allowedHosts);
      if (result.status == ProbeStatus.certificateUntrusted &&
          result.host != null) {
        final host = result.host!;
        final allow = await _askAllowHost(host);
        if (allow == true) {
          await widget.settings.addAllowedHost(host);
          allowedHosts = await widget.settings.getAllowedHosts();
          result = await HaProbe().probe(base, allowedHosts: allowedHosts);
        }
      }
      if (!mounted) return;
      switch (result.status) {
        case ProbeStatus.ok:
          await widget.settings.setHaUrl(base);
          widget.onSaved(base);
        case ProbeStatus.unreachable:
          setState(() {
            _error = "Couldn't reach that address. Check the address "
                'and your connection, then try again.';
          });
        case ProbeStatus.notHomeAssistant:
          setState(() {
            _error = "That address isn't a Home Assistant instance.";
          });
        case ProbeStatus.certificateUntrusted:
          setState(() {
            _error = 'The certificate for ${result.host} isn\'t trusted. '
                'Allow the host to continue.';
          });
      }
    } on UrlValidationError catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (e) {
      AppLog.error('setup', 'address check failed unexpectedly', e);
      // Any unexpected probe failure is an unreachable address to the
      // user, never a crash and never a save.
      if (mounted) {
        setState(() {
          _error = "Couldn't reach that address. Check the address "
              'and your connection, then try again.';
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Mirrors the old Android per-host cert dialog wording.
  Future<bool?> _askAllowHost(String host) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Certificate not trusted'),
        content: Text(
          'The certificate for $host is not trusted. Allow this host?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Allow'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Roadmap 6: the setup screen follows the palette — header
    // in palette text, body copy in palette secondary, Scaffold
    // ground from the palette. The error line keeps the theme
    // error colour (readable red in both modes) and the
    // certificate dialog carries no hardcoded colours: its
    // AlertDialog inherits the palette surface/text from the
    // theme, so it is fully light or fully dark with the rest.
    final palette = AppPalette.ofContext(context);
    return Scaffold(
      backgroundColor: palette.ground,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Connect to Home Assistant',
                  style: TextStyle(
                    color: palette.text,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'Enter your Home Assistant address. You\'ll sign in '
                  'on Home Assistant\'s page next.',
                  style: TextStyle(color: palette.secondary),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: _urlController,
                  keyboardType: TextInputType.url,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _save(),
                  decoration: const InputDecoration(
                    labelText: 'Home Assistant URL',
                    hintText: 'http://homeassistant.local:8123',
                    border: OutlineInputBorder(),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Save and continue'),
                ),
                if (widget.onSettings != null) ...[
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: widget.onSettings,
                    child: const Text('Settings'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
