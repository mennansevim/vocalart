import 'dart:async';

import 'package:flutter/material.dart';

import '../../trainer/home/shell_nav_bar.dart';
import '../../trainer/ui/kit.dart';
import '../data/choir_bundle.dart';
import 'choir_mode.dart';
import 'choir_scope.dart';
import 'choir_text.dart';
import 'identity_text.dart';
import 'sample_choir.dart';

/// "Örnek koro yükle": opens the sample choir. Not shown inside it.
class SampleChoirButton extends StatelessWidget {
  const SampleChoirButton({super.key, this.onOpen});

  /// Runs before it opens: a sheet closes itself here.
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    if (_InSample.of(context)) return const SizedBox.shrink();
    final text = CT.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OutlinedButton.icon(
            key: const Key('sample_choir_load'),
            onPressed: () {
              final nav = Navigator.of(context);
              onOpen?.call();
              nav.push(
                MaterialPageRoute<void>(
                  builder: (_) => const SampleChoirScreen(),
                ),
              );
            },
            icon: const Icon(Ic.users, size: 18),
            label: Text(text.sampleLoad),
          ),
          const SizedBox(height: 8),
          Text(
            text.sampleLoadSub,
            textAlign: TextAlign.center,
            style: TT.small,
          ),
        ],
      ),
    );
  }
}

/// Marks everything under the sample choir.
class _InSample extends InheritedWidget {
  const _InSample({required super.child});

  static bool of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_InSample>() != null;

  @override
  bool updateShouldNotify(_InSample oldWidget) => false;
}

/// The conductor's choir mode over the sample choir (KORO-ORNEK-01). The
/// choir has its own store and its own pages: a page opened in here reads
/// the sample, and the line on top says so on every one of them. Changes
/// last until it is closed.
class SampleChoirScreen extends StatefulWidget {
  const SampleChoirScreen({super.key});
  @override
  State<SampleChoirScreen> createState() => _SampleChoirScreenState();
}

class _SampleChoirScreenState extends State<SampleChoirScreen> {
  final _pages = GlobalKey<NavigatorState>();
  SampleChoir? _sample;
  var _failed = false, _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    unawaited(_load());
  }

  Future<void> _load() async {
    final scope = ChoirScope.read(context);
    final english = CT.of(context).en;
    try {
      final sample = await SampleChoir.create(
        root: await scope.workDirectory(),
        english: english,
        clock: () => scope.store.now,
      );
      if (!mounted) return unawaited(sample.close());
      sample.store.addListener(_changed);
      setState(() => _sample = sample);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  /// Deleting the choir inside closes the sample.
  void _changed() {
    final sample = _sample;
    if (sample == null || sample.store.choir(sample.choirId) != null) return;
    sample.store.removeListener(_changed);
    WidgetsBinding.instance.addPostFrameCallback((_) => _close());
  }

  void _close() {
    if (!mounted) return;
    final route = ModalRoute.of(context);
    if (route != null && route.isActive) {
      Navigator.of(context).removeRoute(route);
    }
  }

  @override
  void dispose() {
    final sample = _sample;
    if (sample != null) {
      sample.store.removeListener(_changed);
      // After the pages under this one have let go of the store.
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => unawaited(sample.close()),
      );
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = CT.of(context);
    final sample = _sample;
    return Scaffold(
      backgroundColor: TC.canvas,
      resizeToAvoidBottomInset: false,
      body: Column(
        children: [
          Material(
            color: TC.primarySoft,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 12, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          text.sampleTag,
                          key: const Key('sample_choir_tag'),
                          style: TT.small.copyWith(color: TC.ink),
                        ),
                      ),
                    ),
                    TextButton(
                      key: const Key('sample_choir_close'),
                      onPressed: _close,
                      child: Text(text.sampleClose),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: sample == null
                ? _waiting(text)
                // A page hides everything painted before it from a screen
                // reader; its own container keeps the line above readable.
                : Semantics(
                    container: true,
                    explicitChildNodes: true,
                    child: MediaQuery.removePadding(
                      context: context,
                      removeTop: true,
                      child: _pagesOf(context, sample),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _waiting(CT text) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!_failed) ...[
            const CircularProgressIndicator(),
            const SizedBox(height: 20),
          ],
          Semantics(
            liveRegion: true,
            child: Text(
              _failed ? text.sampleFailed : text.sampleLoading,
              textAlign: TextAlign.center,
              style: TT.body,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _pagesOf(BuildContext context, SampleChoir sample) {
    final outer = ChoirScope.read(context);
    return _InSample(
      child: ChoirScope(
        store: sample.store,
        bundles: ChoirBundles(sample.store, outer.workDirectory),
        files: _SampleFiles(outer.files, () {
          if (mounted) toast(this.context, CT.of(this.context).sampleNotShared);
        }),
        newPlayer: outer.newPlayer,
        newCapture: outer.newCapture,
        workDirectory: outer.workDirectory,
        child: NavigatorPopHandler<Object?>(
          onPopWithResult: (_) => _pages.currentState?.maybePop(),
          child: Navigator(
            key: _pages,
            onGenerateRoute: (_) => MaterialPageRoute<void>(
              builder: (_) => _SampleTabs(choirId: sample.choirId),
            ),
          ),
        ),
      ),
    );
  }
}

/// The sample is for looking: nothing of it is handed to another person or
/// app.
class _SampleFiles implements ChoirFiles {
  const _SampleFiles(this._phone, this._refuse);
  final ChoirFiles _phone;
  final VoidCallback _refuse;

  @override
  Future<PickedFile?> pick() => _phone.pick();
  @override
  Future<bool> open(String path) => _phone.open(path);
  @override
  Future<bool> share(String path, {Rect? origin}) async {
    _refuse();
    return false;
  }
}

/// The conductor's tabs, opening on the board.
class _SampleTabs extends StatefulWidget {
  const _SampleTabs({required this.choirId});
  final String choirId;
  @override
  State<_SampleTabs> createState() => _SampleTabsState();
}

class _SampleTabsState extends State<_SampleTabs> {
  var _tab = 'choir_tab_members';
  final _opened = <String>{};

  @override
  Widget build(BuildContext context) {
    final choir = ChoirScope.of(context).store.choir(widget.choirId);
    if (choir == null) return ColoredBox(color: TC.canvas);
    final tabs = choirTabs(context, choir);
    final found = tabs.indexWhere((t) => t.key == _tab);
    final at = found < 0 ? 0 : found;
    _opened.add(tabs[at].key);
    return Scaffold(
      backgroundColor: TC.canvas,
      body: IndexedStack(
        index: at,
        children: [
          for (final t in tabs)
            KeyedSubtree(
              key: ValueKey('sample_${t.key}'),
              child: _opened.contains(t.key) ? t.body : const SizedBox.shrink(),
            ),
        ],
      ),
      bottomNavigationBar: ShellNavBar(
        items: tabs,
        index: at,
        onTap: (i) => setState(() => _tab = tabs[i].key),
      ),
    );
  }
}
