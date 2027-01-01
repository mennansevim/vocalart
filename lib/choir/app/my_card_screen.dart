import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../trainer/ui/kit.dart';
import '../domain/singer_profile.dart';
import '../online/online_section.dart' show runOnline;
import 'birthdays_screen.dart';
import 'choir_scope.dart';
import 'choir_text.dart';
import 'face_photo.dart';
import 'identity_text.dart';
import 'singer_face.dart';

/// A singer's own birthday and picture for one choir (KORO-KIMLIK-01). Who
/// sees them stands above the button; nothing is sent until it is tapped.
class MyCardScreen extends StatefulWidget {
  const MyCardScreen({super.key, required this.choirId});
  final String choirId;
  @override
  State<MyCardScreen> createState() => _MyCardScreenState();
}

class _MyCardScreenState extends State<MyCardScreen> {
  final _birthday = TextEditingController();

  /// Chosen here and not saved yet.
  Uint8List? _photo;
  var _dropPhoto = false;
  var _checked = false;
  var _busy = false;
  var _filled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_filled) return;
    _filled = true;
    final card = ChoirScope.read(context).store.cards.mine(widget.choirId);
    _birthday.text = card?.birthday?.text ?? '';
  }

  @override
  void dispose() {
    _birthday.dispose();
    super.dispose();
  }

  bool _wrong(DateTime today) =>
      _birthday.text.isNotEmpty &&
      Birthday.parse(_birthday.text, today: today) == null;

  Future<void> _choose() async {
    if (_busy) return;
    final png = await pickFace(context, crumb: CT.of(context).myCard);
    if (png == null || !mounted) return;
    setState(() {
      _photo = png;
      _dropPhoto = false;
    });
  }

  Future<void> _save() async {
    final store = ChoirScope.read(context).store;
    final text = CT.of(context);
    final nav = Navigator.of(context);
    final say = ScaffoldMessenger.of(context);
    setState(() => _checked = true);
    if (_wrong(store.now)) return;
    setState(() => _busy = true);
    final ok = await runOnline(
      context,
      () => store.cards.save(
        widget.choirId,
        birthday: Birthday.parse(_birthday.text, today: store.now),
        photo: _photo,
        keepPhoto: !_dropPhoto,
      ),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) return;
    nav.pop();
    say
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text.myCardSaved)));
  }

  Future<void> _remove() async {
    if (_busy) return;
    final store = ChoirScope.read(context).store;
    final text = CT.of(context);
    final nav = Navigator.of(context);
    if (!await confirmDialog(
          context,
          title: text.myCardRemove,
          message: text.myCardRemoveBody,
          cancel: text.cancel,
          confirm: text.delete,
        ) ||
        !mounted) {
      return;
    }
    setState(() => _busy = true);
    final ok = await runOnline(
      context,
      () => store.cards.remove(widget.choirId),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final scope = ChoirScope.of(context);
    final store = scope.store;
    final text = CT.of(context);
    final me = store.meIn(widget.choirId);
    final choir = store.choir(widget.choirId);
    if (me == null || choir == null) {
      return ChoirPage(title: text.myCard, children: const []);
    }
    final card = store.cards.mine(widget.choirId);
    final kept = _dropPhoto ? null : store.cards.photoPath(card);
    final hasPhoto = _photo != null || (!_dropPhoto && card?.photoId != null);
    final changed =
        _photo != null ||
        (_dropPhoto && card?.photoId != null) ||
        _birthday.text != (card?.birthday?.text ?? '');
    final ImageProvider? image = switch ((_photo, kept)) {
      (final png?, _) => MemoryImage(png),
      (_, final path?) => FileImage(File(path)),
      _ => null,
    };
    return ChoirPage(
      title: text.myCard,
      crumb: choir.name,
      bottom: BigButton(
        key: const Key('my_card_save'),
        label: text.myCardSave,
        icon: Ic.check,
        busy: _busy,
        onPressed: changed && !_busy ? _save : null,
      ),
      children: [
        const SizedBox(height: 14),
        Row(
          children: [
            FaceCircle(
              image: image,
              name: me.displayName,
              part: me.part,
              size: 96,
            ),
            const SizedBox(width: 8),
            if (scope.files is PhotoFiles)
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextLink(
                      hasPhoto ? text.changePhoto : text.addPhoto,
                      key: const Key('my_photo_choose'),
                      onTap: _choose,
                    ),
                    if (hasPhoto)
                      TextLink(
                        text.removePhoto,
                        key: const Key('my_photo_remove'),
                        onTap: () => setState(() {
                          _photo = null;
                          _dropPhoto = true;
                        }),
                      ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 22),
        BirthdayField(
          key: const Key('my_birthday'),
          controller: _birthday,
          label: text.birthday,
          last: true,
          error: _checked && _wrong(store.now) ? text.birthdayWrong : null,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 8),
        Text(text.myBirthdayHelp, style: TT.small),
        const SizedBox(height: 22),
        AppCard(
          key: const Key('my_card_notice'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(text.myCardUseTitle, style: TT.h3),
              const SizedBox(height: 6),
              Text(text.myCardUse(choir.name), style: TT.body),
              const SizedBox(height: 10),
              Text(text.myCardKept, style: TT.body),
            ],
          ),
        ),
        if (card != null) ...[
          const SizedBox(height: 10),
          TextLink(
            text.myCardRemove,
            key: const Key('my_card_remove'),
            onTap: _remove,
          ),
        ],
      ],
    );
  }
}
