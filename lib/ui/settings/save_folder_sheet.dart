import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../core/save_folders.dart';
import '../../core/theme/tokens.dart';
import '../../data/settings.dart';
import '../../l10n/app_localizations.dart';

/// One line for the settings row: where video and audio go now.
String saveSummary(Settings st, {required bool desktop}) {
  final p = st.perPlatform ? (desktop ? r'\YouTube' : '/YouTube') : '';
  final root = st.saveRoot;
  if (root == null) {
    return desktop
        ? 'Videos\\Shelf$p · Music\\Shelf$p'
        : 'Movies/Shelf$p · Music/Shelf$p';
  }
  return desktop
      ? '$root\\Videos$p · $root\\Audio$p'
      : 'Download/$root/Videos$p · Download/$root/Audio$p';
}

/// Choose where finished files go (George, 0.4.0): the default places, or a
/// folder of his own that is made if it is missing.
Future<void> showSaveFolderSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => const _SaveFolderSheet(),
    );

class _SaveFolderSheet extends StatefulWidget {
  const _SaveFolderSheet();

  @override
  State<_SaveFolderSheet> createState() => _SaveFolderSheetState();
}

class _SaveFolderSheetState extends State<_SaveFolderSheet> {
  late final TextEditingController _name;
  String? _error;

  @override
  void initState() {
    super.initState();
    final st = context.services.settings;
    _name = TextEditingController(
      text: !context.services.bridge.isDesktop ? (st.saveRoot ?? '') : '',
    );
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _pickDesktop() async {
    final st = context.services.settings;
    final l = S.of(context);
    final path = await getDirectoryPath(
      confirmButtonText: l.saveFolderChoose,
      initialDirectory: st.saveRoot,
    );
    if (path == null) return;
    try {
      await Directory(path).create(recursive: true);
      st.saveRoot = path;
      setState(() => _error = null);
    } catch (_) {
      setState(() => _error = l.saveFolderCantWrite);
    }
  }

  void _applyAndroid() {
    final raw = _name.text.trim();
    final parts = raw
        .split('/')
        .where((p) => p.trim().isNotEmpty)
        .map(safeFolderName)
        .toList();
    context.services.settings.saveRoot = parts.isEmpty ? null : parts.join('/');
    _name.text = parts.join('/');
    FocusScope.of(context).unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.services;
    final st = s.settings;
    final l = S.of(context);
    final c = context.colors;
    final desktop = s.bridge.isDesktop;
    return ListenableBuilder(
      listenable: st,
      builder: (context, _) {
        final custom = st.saveRoot != null;
        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            0,
            20,
            20 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l.saveLocation,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                RadioGroup<bool>(
                  groupValue: custom,
                  onChanged: (v) {
                    if (v == false) {
                      st.saveRoot = null;
                    } else if (desktop) {
                      _pickDesktop();
                    } else {
                      _name.text = _name.text.trim().isEmpty
                          ? 'Shelf'
                          : _name.text;
                      _applyAndroid();
                    }
                  },
                  child: Column(
                    children: [
                      RadioListTile<bool>(
                        value: false,
                        title: Text(l.saveFolderDefault),
                        subtitle: Text(l.saveFolderDefaultBody),
                      ),
                      RadioListTile<bool>(
                        value: true,
                        title: Text(l.saveFolderCustom),
                        subtitle: Text(
                          desktop
                              ? l.saveFolderCustomDesktop
                              : l.saveFolderCustomAndroid,
                        ),
                      ),
                    ],
                  ),
                ),
                if (custom && desktop)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(
                              st.saveRoot!,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          onPressed: _pickDesktop,
                          child: Text(l.saveFolderChange),
                        ),
                      ],
                    ),
                  ),
                if (custom && !desktop)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: TextField(
                      controller: _name,
                      textDirection: TextDirection.ltr,
                      decoration: InputDecoration(
                        prefixText: 'Download/',
                        labelText: l.saveFolderName,
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.check_rounded),
                          onPressed: _applyAndroid,
                        ),
                      ),
                      onSubmitted: (_) => _applyAndroid(),
                    ),
                  ),
                if (_error != null)
                  Text(_error!, style: TextStyle(color: c.error)),
                SwitchListTile(
                  value: st.perPlatform,
                  onChanged: (v) => st.perPlatform = v,
                  title: Text(l.saveFolderPerPlatform),
                  subtitle: Text(l.saveFolderPerPlatformBody),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: c.field,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      saveSummary(st, desktop: desktop).replaceAll(' · ', '\n'),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  l.saveFolderNote,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: c.textSoft),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
