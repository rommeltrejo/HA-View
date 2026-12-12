part of 'settings_screen.dart';

/// The Settings sections, split out of the screen file so
/// each section reads on its own. Same library: the methods
/// use the screen's state directly.
extension _SettingsSections on _SettingsScreenState {
  /// Home: address and change-address.
  List<Widget> _homeSection(BuildContext context) => [
    // ---- Simple: Home ----
    const _SectionTitle('Home'),
    const ListTile(
      subtitle: Text(
        'Faces, theme, and Home Assistant live here.',
      ),
    ),
    ListTile(
      title: const Text('Address'),
      subtitle: Text(widget.haUrl ?? 'Not set yet'),
    ),
    ListTile(
      title: const Text('Change address'),
      subtitle: const Text('Change the Home Assistant address.'),
      trailing: const Icon(Icons.chevron_right),
      onTap: widget.onEditAddress,
    ),
      ];

  /// Web apps: Hermes and OpenClaw switches and addresses.
  List<Widget> _webAppsSection(BuildContext context) => [
    // ---- Simple: Web apps ----
    const _SectionTitle('Web apps'),
    const ListTile(
      subtitle: Text(
        'Other web UIs beside Home Assistant. Turn one '
        'on and give it an address; it appears in the '
        'Apps Drawer. Double-tap an empty area in the '
        'app to go back.',
      ),
    ),
    for (final spec in webAppSpecs) ...[
      SwitchListTile(
        title: Text(spec.title),
        subtitle: Text(
          'Show ${spec.title} in the Apps Drawer.',
        ),
        value: _webApps[spec.id]?.enabled ?? false,
        onChanged: (enabled) async {
          await widget.settings.setWebAppEnabled(spec, enabled);
          if (mounted) {
            _setState(() {
              _webApps[spec.id] = WebAppConfig(
                enabled: enabled,
                url: _webApps[spec.id]?.url,
              );
            });
          }
        },
      ),
      if (_webApps[spec.id]?.enabled ?? false) ...[
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            controller: _webAppUrls[spec.id],
            keyboardType: TextInputType.url,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _saveWebAppUrl(spec),
            decoration: InputDecoration(
              border: const OutlineInputBorder(),
              labelText: '${spec.title} URL',
              hintText: spec.hintUrl,
            ),
          ),
        ),
        ListTile(
          subtitle: Text(spec.addressHelp),
        ),
        if (_webAppErrors[spec.id] != null)
          ListTile(
            subtitle: Text(
              _webAppErrors[spec.id]!,
              style: TextStyle(
                color: Theme.of(context).colorScheme.error,
              ),
            ),
          ),
        Row(
          children: [
            TextButton(
              onPressed: () => _saveWebAppUrl(spec),
              child: const Text('Save address'),
            ),
            TextButton(
              onPressed: () async {
                await widget.settings.clearWebAppUrl(spec);
                if (mounted) {
                  _setState(() {
                    _webApps[spec.id] = WebAppConfig(
                      enabled:
                          _webApps[spec.id]?.enabled ?? false,
                      url: null,
                    );
                    _webAppUrls[spec.id]!.text =
                        spec.defaultUrl;
                    _webAppErrors[spec.id] = null;
                  });
                }
              },
              child: const Text('Clear'),
            ),
          ],
        ),
      ],
    ],
      ];

  /// Theme, faces in Home, and Home favourites.
  List<Widget> _themeFacesSection(BuildContext context) {
    final theme = widget.themeController;
    final faces = widget.faceController;
    return [
    const _SectionTitle('Theme'),
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: SegmentedButton<AppThemeMode>(
        segments: const [
          ButtonSegment(
            value: AppThemeMode.automatic,
            label: Text('Automatic'),
          ),
          ButtonSegment(
            value: AppThemeMode.dark,
            label: Text('Dark'),
          ),
          ButtonSegment(
            value: AppThemeMode.light,
            label: Text('Light'),
          ),
        ],
        selected: {theme.mode},
        onSelectionChanged: (selected) {
          theme.setMode(selected.first);
        },
      ),
    ),
    const ListTile(subtitle: Text('Automatic follows the device.')),
    SwitchListTile(
      title: const Text('Sync with Home Assistant'),
      subtitle: const Text(
        'Your Dark or Light choice is sent to Home Assistant.',
      ),
      value: theme.syncWithHa,
      onChanged: theme.setSync,
    ),
    if (theme.syncWithHa && theme.haDarkMode != null)
      ListTile(
        title: const Text('Home Assistant theme'),
        subtitle: Text(theme.haDarkMode! ? 'Dark' : 'Light'),
      ),
    if (faces != null) ...[
      const _SectionTitle('Faces in Home'),
      const ListTile(
        subtitle: Text(
          'Hidden faces stay here to turn back on. '
          'Faces with no matching devices are also '
          'hidden until devices appear — that is '
          'automatic, not a hide, and nothing in Home '
          'Assistant is changed.',
        ),
      ),
      for (final face in faces.orderedIdleFaces) ...[
        ListTile(
          title: Text(face.title),
          subtitle: Text(
            faces.hidden.contains(face.id)
                ? 'Hidden from Home'
                : !faces.isAvailable(face.id)
                    ? 'No matching devices yet'
                    : 'Shown in Home',
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Switch(
                key: ValueKey('face-show-${face.id}'),
                value: !faces.hidden.contains(face.id),
                onChanged: (shown) async {
                  await faces.toggleHidden(face.id);
                },
              ),
              TextButton(
                key: ValueKey('face-up-${face.id}'),
                onPressed: () async {
                  final order = faces.homeOrder;
                  final index = order.indexOf(face.id);
                  if (index > 0) {
                    final next = List<String>.of(order);
                    final id = next.removeAt(index);
                    next.insert(index - 1, id);
                    await faces.setHomeOrder(next);
                  }
                },
                child: const Text('Up'),
              ),
              TextButton(
                key: ValueKey('face-down-${face.id}'),
                onPressed: () async {
                  final order = faces.homeOrder;
                  final index = order.indexOf(face.id);
                  if (index >= 0 && index < order.length - 1) {
                    final next = List<String>.of(order);
                    final id = next.removeAt(index);
                    next.insert(index + 1, id);
                    await faces.setHomeOrder(next);
                  }
                },
                child: const Text('Down'),
              ),
            ],
          ),
        ),
      ],
      ListTile(
        title: const Text('Start on face'),
        subtitle: const Text(
          'A pinned face shows at start and stays until '
          'unpinned. None starts on the first face.',
        ),
        trailing: DropdownButton<String?>(
          key: const ValueKey('pinned-face'),
          underline: const SizedBox.shrink(),
          value: faces.pinnedId,
          items: [
            const DropdownMenuItem<String?>(
              value: null,
              child: Text('None'),
            ),
            for (final face in faces.orderedIdleFaces)
              DropdownMenuItem<String?>(
                value: face.id,
                child: Text(face.title),
              ),
          ],
          onChanged: (value) async {
            await faces.setPinned(value);
          },
        ),
      ),
    ],
    if (widget.homeModularController != null) ...[
      const _SectionTitle('Home favourites'),
      const ListTile(
        subtitle: Text(
          'Pick up to 4 favourites for the Home face. '
          'Nothing picked means the default: the '
          'thermostat, then the first accessories.',
        ),
      ),
      if (!widget.homeModularController!.everLoaded ||
          (widget.homeModularController!.climate == null &&
              widget
                .homeModularController!.accessories.isEmpty))
        const ListTile(
          title: Text('No Home devices yet'),
          subtitle: Text(
            'Favourites use the default until devices appear.',
          ),
        )
      else ...[
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            key: const ValueKey('favourites-search'),
            controller: _favouritesSearch,
            onChanged: (_) => _setState(() {}),
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              hintText: 'Search favourites',
              prefixIcon: Icon(Icons.search),
            ),
          ),
        ),
      ..._favouriteCandidates().map((candidate) {
          final picked = widget.homeModularController!
            .favouriteIds
            .contains(candidate.$1);
          final atCap =
              widget.homeModularController!.favouriteIds.length >=
                  4 &&
              !picked;
          return CheckboxListTile(
            title: Text(candidate.$2),
            subtitle: Text(candidate.$1),
            value: picked,
            onChanged: atCap
                ? null
                : (checked) =>
                    _toggleFavourite(candidate.$1, checked == true),
          );
        }),
      ],
    ],
    // ---- Simple: Apps ----
    ];
  }

  /// Apps: drawer contents and per-app settings.
  List<Widget> _appsSection(BuildContext context) {
    final faces = widget.faceController;
    return [
    const _SectionTitle('Apps'),
    const ListTile(
      subtitle: Text(
        'Apps in the drawer are listed when their data '
        'exists — there is no switch to add a dead app.',
      ),
    ),
  ..._drawerApps(faces).map(
      (app) => ListTile(
        title: Text(app.$1),
        subtitle: Text(app.$2),
      ),
    ),
    // Roadmap 2: Drawer background colour. A simple
    // picker (not a colour wheel): soft pastels only,
    // interim until Photos support replaces them with
    // a photo background.
    ListTile(
      title: const Text('Drawer grid'),
      subtitle: const Text(
        '5 columns is the wider default; 4 columns '
        'is the Apple-like layout.',
      ),
      trailing: DropdownButton<int>(
        key: const ValueKey('drawer-grid'),
        underline: const SizedBox.shrink(),
        value: _drawerGridColumns,
        items: const [
          DropdownMenuItem<int>(
            value: 5,
            child: Text('5 columns'),
          ),
          DropdownMenuItem<int>(
            value: 4,
            child: Text('4 columns'),
          ),
        ],
        onChanged: (value) async {
          if (value == null) return;
          await _saveDrawerGridColumns(value);
        },
      ),
    ),
    // Reminders: the list the Reminders app
    // opens in every time (stored default, else
    // first list). Omitted when no todo list
    // exists yet, or the caller has no HA data.
    if (widget.todoController != null &&
        widget.todoController!.lists.isNotEmpty)
      ListTile(
        title: const Text('Default reminder list'),
        subtitle: const Text(
          'The list Reminders opens in every time. '
          'Back arrow returns to all lists.',
        ),
        trailing: DropdownButton<String?>(
          key: const ValueKey('default-reminder-list'),
          underline: const SizedBox.shrink(),
          value: _defaultReminderListId != null &&
                  widget.todoController!.lists.any(
                    (list) =>
                        list.entityId ==
                        _defaultReminderListId,
                  )
              ? _defaultReminderListId
              : null,
          items: [
            const DropdownMenuItem<String?>(
              value: null,
              child: Text('First list'),
            ),
            for (final list
                in widget.todoController!.lists)
              DropdownMenuItem<String?>(
                value: list.entityId,
                child: Text(list.name),
              ),
          ],
          onChanged: (value) async {
            await _saveDefaultReminderList(value);
          },
        ),
      ),
    ListTile(
      title: const Text('Drawer background'),
      subtitle: const Text(
        'What sits behind the app grid: a pastel '
        'colour, a built-in image, or photos from '
        'Home Assistant.',
      ),
      trailing: DropdownButton<String>(
        key: const ValueKey('drawer-background-mode'),
        underline: const SizedBox.shrink(),
        value: _drawerBackgroundModeId,
        items: [
          for (final option in DrawerBackgroundMode.options)
            DropdownMenuItem<String>(
              value: option.id,
              child: Text(option.label),
            ),
        ],
        onChanged: (value) async {
          if (value == null) return;
          await _saveDrawerBackgroundMode(value);
        },
      ),
    ),
    if (_drawerBackgroundModeId ==
        DrawerBackgroundMode.color.id)
      ListTile(
        title: const Text('Pastel colour'),
        trailing: DropdownButton<String>(
          key: const ValueKey('drawer-background'),
          underline: const SizedBox.shrink(),
          value: _drawerBackgroundId,
          items: [
            for (final option in AppsDrawerBackground.options)
              DropdownMenuItem<String>(
                value: option.id,
                child: Text(option.label),
              ),
          ],
          onChanged: (value) async {
            if (value == null) return;
            await _saveDrawerBackground(value);
          },
        ),
      ),
    if (_drawerBackgroundModeId ==
        DrawerBackgroundMode.builtin.id)
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final image in DrawerBuiltInImage.options)
              GestureDetector(
                key: ValueKey(
                  'drawer-builtin-${image.id}',
                ),
                onTap: () async =>
                    _saveDrawerBuiltInImage(image.id),
                child: Container(
                  width: 72,
                  height: 48,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: image.id ==
                              _drawerBuiltInImageId
                          ? Theme.of(context)
                            .colorScheme
                            .primary
                          : Theme.of(context).dividerColor,
                      width: image.id ==
                              _drawerBuiltInImageId
                          ? 3
                          : 1,
                    ),
                    image: DecorationImage(
                      image: AssetImage(
                        image.assetFor(
                          Theme.of(context).brightness,
                        ),
                      ),
                      fit: BoxFit.cover,
                      onError: (_, _) {},
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    if (_drawerBackgroundModeId ==
            DrawerBackgroundMode.album.id &&
        widget.cameraController != null)
      Builder(
        builder: (context) {
          final feed = photoCamera(
            widget.cameraController!.cameras,
          );
          return ListTile(
            subtitle: Text(
              feed == null
                  ? 'No photo feed found in Home Assistant '
                      '— the pastel shows instead.'
                  : 'First photo feed: ${feed.name}.',
            ),
          );
        },
      ),
    const ListTile(
      title: Text('Camera dashboard path'),
      subtitle: Text(
        'Camera dashboard to open from an enlarged camera view.',
      ),
    ),
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: TextField(
        controller: _cameraPath,
        decoration: const InputDecoration(
          border: OutlineInputBorder(),
          hintText: '/dashboard-cameras/overview',
        ),
      ),
    ),
    if (_cameraConfig.isConfigured &&
        widget.haUrl != null &&
        !_cameraConfig.matchesOrigin(widget.haUrl!))
      const ListTile(
        subtitle: Text(
          'Saved for a different address. Save it again.',
        ),
      ),
    if (_cameraError != null)
      ListTile(
        subtitle: Text(
          _cameraError!,
          style: TextStyle(
            color: Theme.of(context).colorScheme.error,
          ),
        ),
      ),
    Row(
      children: [
        TextButton(
          onPressed: _saveCameraDashboard,
          child: const Text('Save path'),
        ),
        TextButton(
          onPressed: () async {
            await widget.settings.setCameraDashboard(
              CameraDashboardConfig.empty,
            );
            _setState(() {
              _cameraConfig = CameraDashboardConfig.empty;
              _cameraPath.text = '';
              _cameraError = null;
            });
          },
          child: const Text('Clear'),
        ),
      ],
    ),
    ];
  }

  /// Always-on display: dimmed Clock, night hours, kiosk toggles.
  List<Widget> _aodSection(BuildContext context) => [
    // ---- Simple: Always-on display ----
    // The dimmed Clock AOD is live. After
    // a short idle Home shows the far view (big clock
    // + essentials); after longer idle it shows the
    // dimmed Clock, which stays visible — it never
    // turns the screen off. Night hours below choose
    // when that clock is at its warmest, dimmest
    // light. The screen itself dims too where the
    // hardware allows (toggle below); the clock's
    // own low light is the fallback.
    const _SectionTitle('Always-on display'),
    const ListTile(
      title: Text('Dimmed Clock'),
      subtitle: Text(
        'After longer idle, Home shows a dimmed Clock '
        'that stays visible — the screen never goes '
        'dark. Touch wakes it to the last face.',
      ),
    ),
    ListTile(
      title: const Text('Night hours start'),
      trailing: DropdownButton<int>(
        key: const ValueKey('aod-night-start'),
        underline: const SizedBox.shrink(),
        value: _aodNightHours.startHour,
        items: [
          for (var hour = 0; hour < 24; hour++)
            DropdownMenuItem<int>(
              value: hour,
              child: Text(_hourLabel(hour)),
            ),
        ],
        onChanged: (value) async {
          if (value == null) return;
          await _saveAodNightHours(
            AodNightHours(
              startHour: value,
              endHour: _aodNightHours.endHour,
            ),
          );
        },
      ),
    ),
    ListTile(
      title: const Text('Night hours end'),
      trailing: DropdownButton<int>(
        key: const ValueKey('aod-night-end'),
        underline: const SizedBox.shrink(),
        value: _aodNightHours.endHour,
        items: [
          for (var hour = 0; hour < 24; hour++)
            DropdownMenuItem<int>(
              value: hour,
              child: Text(_hourLabel(hour)),
            ),
        ],
        onChanged: (value) async {
          if (value == null) return;
          await _saveAodNightHours(
            AodNightHours(
              startHour: _aodNightHours.startHour,
              endHour: value,
            ),
          );
        },
      ),
    ),
    ListTile(
      subtitle: Text(
        'During night hours (${_hourLabel(_aodNightHours.startHour)}–'
        '${_hourLabel(_aodNightHours.endHour)}) the dimmed '
        'Clock is at its warmest, lowest light. It stays '
        'visible through the night.',
      ),
    ),
    SwitchListTile(
      key: const ValueKey('hardware-dimming'),
      title: const Text('Dim the screen itself'),
      subtitle: const Text(
        'In the dimmed Clock, lower the screen '
        'brightness too, and restore it on wake. '
        'Screens that cannot dim keep the dimmed '
        'Clock\'s own low light.',
      ),
      value: _hardwareDimming,
      onChanged: (value) => _saveHardwareDimming(value),
    ),
    if (platform_info.isAndroid && !_batteryExempt)
      ListTile(
        key: const ValueKey('battery-exemption'),
        title: const Text('Let HA View keep running'),
        subtitle: const Text(
          'Android can stop HA View in the background, which '
          'would stop it restarting itself after a reboot or '
          'a crash. Tap to allow it to run without battery '
          'limits.',
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () async {
          await _kiosk.requestBatteryExemption();
          await _loadBatteryExempt();
        },
      ),
    SwitchListTile(
      key: const ValueKey('proximity-wake'),
      title: const Text('Wake when you approach'),
      subtitle: const Text(
        'Use the device proximity sensor, when it '
        'has one, to wake Home as you come near. '
        'Touch always wakes.',
      ),
      value: _proximityWake,
      onChanged: (value) => _saveProximityWake(value),
    ),
      ];

  /// Advanced (collapsed): calendars, timers, World Clock
  /// zones, certificates, backup.
  List<Widget> _advancedSection(BuildContext context) => [
// ---- Advanced (collapsed) ----
    ExpansionTile(
      key: const ValueKey('advanced-settings'),
      title: const Text('Advanced'),
      subtitle: const Text(
        'Calendars, timers, World Clock zones, certificates.',
      ),
      children: [
        if (widget.calendarController != null) ...[
          const _SectionTitle('Calendars'),
          const ListTile(
            subtitle: Text(
              'No calendars selected means all calendars.',
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              key: const ValueKey('calendar-search'),
              controller: _calendarSearch,
              onChanged: (_) => _setState(() {}),
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: 'Search calendars',
                prefixIcon: Icon(Icons.search),
              ),
            ),
          ),
          if (!widget.calendarController!.entitiesLoaded)
            const ListTile(
              title: Text('Calendar'),
              subtitle: Text('Loading calendars…'),
            )
          else if (widget.calendarController!.entities.isEmpty)
            const ListTile(
              title: Text('Calendar'),
              subtitle: Text('No calendars found.'),
            )
          else
            for (final calendar in widget.calendarController!
              .entities
              .where(
                  (c) => _matches(
                    _calendarSearch.text.trim(),
                    c.name,
                    c.entityId,
                  ),
                ))
              CheckboxListTile(
                title: Text(calendar.name),
                subtitle: Text(calendar.entityId),
                value: _selectedCalendars.contains(
                  calendar.entityId,
                ),
                onChanged:
                    _selectedCalendars.length >= 8 &&
                        !_selectedCalendars.contains(
                          calendar.entityId,
                        )
                    ? null
                    : (checked) => _toggleCalendar(
                          calendar.entityId,
                          checked == true,
                        ),
              ),
          if (_selectedCalendars.length >= 8)
            const ListTile(
              subtitle: Text('Maximum 8 calendars.'),
            ),
          SwitchListTile(
            title: const Text('Show calendar name'),
            subtitle: const Text(
              'Calendar app events show which calendar they are from.',
            ),
            value: _showCalendarName,
            onChanged: (value) async {
              _setState(() => _showCalendarName = value);
              await widget.settings.setShowCalendarName(value);
            },
          ),
        ],
        if (widget.timerController != null &&
            widget.timerSeize != null) ...[
          const _SectionTitle('Timer'),
          SwitchListTile(
            title: const Text('Enable timer face'),
            subtitle: const Text(
              'When on, a starting timer opens the timer face '
              'after the delay below.',
            ),
            value: _timerEnabled,
            onChanged: (value) async {
              _setState(() => _timerEnabled = value);
              await _saveTimerToggles();
            },
          ),
          ListTile(
            title: const Text('Show timer face after (seconds)'),
            subtitle: const Text(
              '0–30 seconds. Saves as you type.',
            ),
            trailing: SizedBox(
              width: 96,
              child: TextField(
                controller: _timerDelay,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.end,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  hintText: '3',
                ),
                // Saves like the toggles: no Save
                // button. Bad input is rejected and
                // the stored delay is left alone.
                onChanged: (_) => _saveTimerDelay(),
              ),
            ),
          ),
          SwitchListTile(
            title: const Text('Show other timers'),
            subtitle: const Text(
              'Other timers appear at the top-right of the timer face.',
            ),
            value: _timerShowOthers,
            onChanged: (value) async {
              _setState(() => _timerShowOthers = value);
              await _saveTimerToggles();
            },
          ),
          if (_timerError != null)
            ListTile(
              title: Text(
                _timerError!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ),
        ],
        if (widget.worldClockController != null) ...[
          const _SectionTitle('World Clock zones'),
          const ListTile(
            subtitle: Text(
              'The World Clock face shows the first 3 zones.',
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              key: const ValueKey('zone-search'),
              controller: _zoneSearch,
              onChanged: (_) => _setState(() {}),
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: 'Search zones',
                prefixIcon: Icon(Icons.search),
              ),
            ),
          ),
          for (final zone in kWorldClockOffsetsMinutes.keys.where(
            (z) => _matches(
              _zoneSearch.text.trim(),
              zoneLabel(z),
              z,
            ),
          ))
            CheckboxListTile(
              title: Text(zoneLabel(zone)),
              subtitle: Text(zone),
              value: widget.worldClockController!.zones.contains(
                zone,
              ),
              onChanged: (checked) {
                if (checked == true) {
                  widget.worldClockController!.addZone(zone);
                } else {
                  widget.worldClockController!.removeZone(zone);
                }
              },
            ),
        ],
        const _SectionTitle('Certificates'),
        if (_allowedHosts.isEmpty)
          const ListTile(
            title: Text('No trusted hosts'),
            subtitle: Text(
              'Hosts trusted for self-signed certificates.',
            ),
          )
        else
          for (final host in _allowedHosts.toList()..sort())
            ListTile(
              title: Text(host),
              subtitle: const Text(
                'Trusted for a self-signed certificate',
              ),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                tooltip: 'Remove $host',
                onPressed: () => _removeHost(host),
              ),
            ),
        const _SectionTitle('About'),
        const ListTile(
          title: Text('HA View'),
          subtitle: Text('Version 0.0.1'),
        ),
        // Backup & restore. No file
        // picker: export shows all settings as
        // copyable text (save it to a file, or paste
        // it on another kiosk), import reads pasted
        // text back. Unknown keys are ignored and
        // invalid values reset to defaults — a bad
        // paste never crashes and never wipes
        // settings that were not in the backup.
        const _SectionTitle('Backup & restore'),
        const ListTile(
          subtitle: Text(
            'Copy all settings to another kiosk, or '
            'restore them after reinstalling. No '
            'passwords are stored in this app, so a '
            'backup contains none.',
          ),
        ),
        Row(
          children: [
            TextButton(
              key: const ValueKey('export-settings'),
              onPressed: () async {
                final exported =
                    await widget.settings.exportSettings();
                if (mounted) {
                  _setState(() {
                    _exportText = exported;
                    _exportController.text = exported;
                  });
                }
              },
              child: const Text('Export settings'),
            ),
            if (_exportText != null)
              TextButton(
                key: const ValueKey('copy-export'),
                onPressed: () {
                  Clipboard.setData(
                    ClipboardData(text: _exportText!),
                  );
                },
                child: const Text('Copy'),
              ),
          ],
        ),
        if (_exportText != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              key: const ValueKey('export-text'),
              readOnly: true,
              maxLines: 6,
              controller: _exportController,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: 'Exported settings',
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            key: const ValueKey('import-text'),
            controller: _importText,
            maxLines: 6,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              hintText: 'Paste exported settings here',
            ),
          ),
        ),
        Row(
          children: [
            TextButton(
              key: const ValueKey('import-settings'),
              onPressed: _importBackup,
              child: const Text('Import settings'),
            ),
          ],
        ),
        if (_importMessage != null)
          ListTile(
            key: const ValueKey('import-message'),
            subtitle: Text(_importMessage!),
          ),
      ],
    ),
    const SizedBox(height: 24),
      ];
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 4),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
          color: Theme.of(context).colorScheme.primary,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
