import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../trainer/ui/kit.dart';
import '../domain/singer_profile.dart';
import '../online/online_section.dart' show runOnline;
import 'choir_scope.dart';
import 'choir_text.dart';
import 'identity_text.dart';

/// Writes the dots of a date: 14031998 becomes 14.03.1998.
class BirthdayFormatter extends TextInputFormatter {
  const BirthdayFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final all = newValue.text.replaceAll(RegExp('[^0-9]'), '');
    final digits = all.length > 8 ? all.substring(0, 8) : all;
    final text = [
      for (var i = 0; i < digits.length; i++) ...[
        if (i == 2 || i == 4) '.',
        digits[i],
      ],
    ].join();
    // The caret stays after the same number of digits.
    final caret = newValue.selection.baseOffset.clamp(0, newValue.text.length);
    var before = newValue.text
        .substring(0, caret)
        .replaceAll(RegExp('[^0-9]'), '')
        .length;
    if (before > digits.length) before = digits.length;
    final offset = before + (before > 4 ? 2 : (before > 2 ? 1 : 0));
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: offset),
    );
  }
}

class BirthdayField extends StatelessWidget {
  const BirthdayField({
    super.key,
    required this.controller,
    required this.label,
    this.error,
    this.onChanged,
    this.last = false,
  });
  final TextEditingController controller;
  final String label;
  final String? error;
  final ValueChanged<String>? onChanged;
  final bool last;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    keyboardType: TextInputType.number,
    textInputAction: last ? TextInputAction.done : TextInputAction.next,
    inputFormatters: const [BirthdayFormatter()],
    onChanged: onChanged,
    decoration: choirField(
      label,
    ).copyWith(hintText: CT.of(context).birthdayHint, errorText: error),
  );
}

/// Everyone's birthday on one page: entering thirty one by one on thirty
/// cards would never be done.
class BirthdaysScreen extends StatefulWidget {
  const BirthdaysScreen({super.key, required this.choirId});
  final String choirId;
  @override
  State<BirthdaysScreen> createState() => _BirthdaysScreenState();
}

class _BirthdaysScreenState extends State<BirthdaysScreen> {
  final _fields = <String, TextEditingController>{};
  var _checked = false;
  var _busy = false;

  TextEditingController _field(String id, Birthday? now) =>
      _fields[id] ??= TextEditingController(text: now?.text ?? '');

  @override
  void dispose() {
    for (final f in _fields.values) {
      f.dispose();
    }
    super.dispose();
  }

  bool _wrong(String id, DateTime today) {
    final raw = _fields[id]?.text ?? '';
    return raw.isNotEmpty && Birthday.parse(raw, today: today) == null;
  }

  Future<void> _save() async {
    final store = ChoirScope.read(context).store;
    final nav = Navigator.of(context);
    final now = store.now;
    setState(() => _checked = true);
    if (_fields.keys.any((id) => _wrong(id, now))) return;
    final changed = [
      for (final s in store.roster.singers(widget.choirId))
        // An emptied field takes the birthday back.
        if (_fields[s.id] case final f?)
          if (Birthday.parse(f.text, today: now) case final b
              when b != s.profile?.birthday)
            (s.profile ?? SingerProfile(id: s.id)).withBirthday(b),
    ];
    setState(() => _busy = true);
    final ok = await runOnline(
      context,
      () => store.roster.putAll(widget.choirId, changed),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final store = ChoirScope.of(context).store;
    final text = CT.of(context);
    final all = store.roster.singers(widget.choirId);
    final singers = [
      for (final s in all)
        if (s.card?.birthday == null) s,
    ];
    final own = all.length - singers.length;
    return ChoirPage(
      title: text.birthdays,
      crumb: text.boardTab,
      bottom: BigButton(
        key: const Key('birthdays_save'),
        label: text.save,
        icon: Ic.check,
        busy: _busy,
        onPressed: _save,
      ),
      children: [
        Text(text.birthdayHelp, style: TT.body),
        if (store.cards.on && store.isOnline(widget.choirId)) ...[
          const SizedBox(height: 8),
          Text(text.singersCanEnter, style: TT.body),
        ],
        if (own > 0) ...[
          const SizedBox(height: 8),
          Text(
            text.birthdaysBySingers(own),
            key: const Key('birthdays_own'),
            style: TT.small,
          ),
        ],
        const SizedBox(height: 16),
        for (final (i, s) in singers.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: BirthdayField(
              key: Key('birthday_field_${s.id}'),
              controller: _field(s.id, s.profile?.birthday),
              label: s.name,
              last: i == singers.length - 1,
              error: _checked && _wrong(s.id, store.now)
                  ? text.birthdayWrong
                  : null,
              onChanged: (_) {
                if (_checked) setState(() {});
              },
            ),
          ),
      ],
    );
  }
}
