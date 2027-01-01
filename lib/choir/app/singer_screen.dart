import 'package:flutter/material.dart';

import '../../app/ui/part_tone.dart';
import '../../trainer/ui/kit.dart';
import '../data/choir_store.dart';
import '../domain/choir.dart';
import '../domain/choir_identity.dart';
import '../domain/singer_profile.dart';
import '../domain/submission.dart';
import '../online/online_section.dart' show runOnline;
import 'birthdays_screen.dart';
import 'choir_home_cards.dart';
import 'choir_scope.dart';
import 'choir_text.dart';
import 'face_photo.dart';
import 'identity_text.dart';
import 'range_lines.dart';
import 'singer_face.dart';

RosterSinger? _find(ChoirStore store, String choirId, String id) {
  for (final s in store.roster.singers(choirId)) {
    if (s.id == id) return s;
  }
  return null;
}

/// One singer as the conductor knows them: age, range, observations and
/// what the app itself has seen. Nobody else can open it.
class SingerScreen extends StatelessWidget {
  const SingerScreen({
    super.key,
    required this.choirId,
    required this.singerId,
  });
  final String choirId;
  final String singerId;

  @override
  Widget build(BuildContext context) {
    final store = ChoirScope.of(context).store;
    final text = CT.of(context);
    final dates = MaterialLocalizations.of(context);
    final s = _find(store, choirId, singerId);
    if (s == null) return ChoirPage(title: text.boardTab, children: const []);
    final p = s.profile;
    final born = s.birthday;
    final day = born?.next(store.now);
    String date(DateTime d) => dates.formatShortDate(d.toLocal());
    void push(Widget screen) => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => screen));

    final ids = {for (final a in store.assignmentsOf(choirId)) a.id};
    final sent = store.submissions
        .where(
          (t) =>
              t.choirId == choirId &&
              t.memberId == s.id &&
              t.status != SubmissionStatus.draft,
        )
        .length;
    final given = s.part == null
        ? 0
        : store.assignmentsOf(choirId).where((a) => a.includes(s.part!)).length;
    final readyFor = {
      for (final m in store.readyMarks)
        if (m.memberId == s.id && ids.contains(m.assignmentId)) m.assignmentId,
    }.length;

    final others = [
      if (p?.solo ?? false) text.solo,
      if (p?.instrument.trim() case final i? when i.isNotEmpty)
        '${text.instrument}: $i',
    ];
    final note = p?.note.trim() ?? '';

    Widget section(String title) => Padding(
      padding: const EdgeInsets.only(top: 26),
      child: HomeSection(title),
    );

    return ChoirPage(
      title: s.name,
      crumb: text.boardTab,
      bottom: store.roster.ready(choirId)
          ? BigButton(
              key: const Key('singer_edit'),
              label: text.edit,
              icon: Ic.notebookPen,
              onPressed: () =>
                  push(SingerEditor(choirId: choirId, singerId: singerId)),
            )
          : null,
      children: [
        _Portrait(choirId: choirId, singer: s),
        const SizedBox(height: 16),
        Text(
          [
            s.part == null ? text.noPart : text.partName(s.part!),
            if (p?.desk case final d?) text.desk(d),
            if (s.ageOn(store.now) case final a?) text.age(a),
            if (s.offApp) text.offAppTag,
          ].join(' · '),
          key: const Key('singer_line'),
          style: TT.body,
        ),
        const SizedBox(height: 4),
        Text(text.onlyYouSee, style: TT.small),

        section(text.vocalRange),
        if (s.range case final r?) ...[
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  text.span(r.low, r.high),
                  key: const Key('singer_range'),
                  style: TT.h2,
                ),
                const SizedBox(height: 4),
                Text(
                  '${text.semitones(r.semitones)} · '
                  '${text.rangeFrom(s.rangeSource!, date(s.rangeOn!))}',
                  style: TT.small,
                ),
                if (s.rangeSource == RangeSource.heard && s.test != null)
                  Text(
                    text.otherTest(
                      text.span(s.test!.lowMidi, s.test!.highMidi),
                      date(s.test!.measuredAt),
                    ),
                    style: TT.small,
                  ),
                const SizedBox(height: 16),
                Text(text.coverTitle, style: TT.label),
                const SizedBox(height: 8),
                // Without a part nothing says which voices to compare with.
                for (final part in ChoirPart.values.where(
                  (p) =>
                      s.part == null || p == s.part || p == s.part!.neighbour,
                ))
                  MergeSemantics(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 72,
                            child: Text(
                              text.partName(part),
                              style: part == s.part
                                  ? TT.title.copyWith(
                                      fontWeight: FontWeight.w800,
                                    )
                                  : TT.small,
                            ),
                          ),
                          Expanded(
                            child: RangeLine(
                              // The band is the row's part, the line is the
                              // singer, in the colour of the part they sing.
                              colors: PartColors(
                                fill: s.part == null
                                    ? TC.primary
                                    : partColors(s.part).fill,
                                soft: partColors(part).soft,
                                ink: partColors(part).ink,
                              ),
                              band: (part.voice.low, part.voice.high),
                              solid: (r.low, r.high),
                            ),
                          ),
                          SizedBox(
                            width: 50,
                            child: Text(
                              text.share(coverOf(r, part)),
                              textAlign: TextAlign.end,
                              style: part == s.part ? TT.title : TT.small,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                const Padding(
                  padding: EdgeInsetsDirectional.only(start: 72, end: 50),
                  child: RangeAxis(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(text.rangeLimits, style: TT.small),
        ] else
          Text(text.rangeUnknown, style: TT.body),

        if (born != null && day != null) ...[
          section(text.birthday),
          Text(
            [
              born.year == null ? dates.formatShortMonthDay(day) : born.text,
              text.inDays(born.daysUntil(store.now)),
              if (s.ageOn(day) case final a?) text.turning(a),
            ].join(' · '),
            key: const Key('singer_birthday'),
            style: TT.body,
          ),
          if (s.card?.birthday != null) Text(text.bySinger, style: TT.small),
        ],

        section(text.observations),
        if (p?.skills.isEmpty ?? true)
          Text(text.observationsEmpty, style: TT.body)
        else
          RowGroup(
            children: [
              for (final k in SingerSkill.values)
                if (s.skill(k) case final l?)
                  MergeSemantics(
                    child: GroupRow(
                      title: text.skill(k),
                      trailing: Text(text.level(l), style: TT.label),
                    ),
                  ),
            ],
          ),

        if (others.isNotEmpty || note.isNotEmpty) ...[
          section(text.other),
          if (others.isNotEmpty) Text(others.join('\n'), style: TT.body),
          if (others.isNotEmpty && note.isNotEmpty) const SizedBox(height: 8),
          if (note.isNotEmpty)
            Text(note, key: const Key('singer_note'), style: TT.body),
        ],

        if (!s.offApp && (sent > 0 || given > 0)) ...[
          section(text.fromApp),
          Text(
            [
              text.takesSent(sent),
              if (given > 0) text.readyFor(readyFor, given),
            ].join('\n'),
            style: TT.body,
          ),
        ],

        if (s.offApp) ...[
          const SizedBox(height: 26),
          RowGroup(
            children: [
              GroupRow(
                key: const Key('singer_match'),
                leading: const HomeIcon(Ic.userRoundCheck),
                title: text.match,
                subtitle: text.matchSub,
                onTap: () => _match(context, s),
              ),
            ],
          ),
          TextLink(
            text.removeSinger,
            key: const Key('singer_remove'),
            onTap: () => _remove(context),
          ),
        ],
      ],
    );
  }

  Future<void> _match(BuildContext context, RosterSinger off) async {
    final store = ChoirScope.read(context).store;
    final text = CT.of(context);
    final nav = Navigator.of(context);
    // Only members without notes: nothing written down is lost. A picture
    // alone is kept when the notes move over.
    final free = [
      for (final m in store.roster.singers(choirId))
        if (!m.offApp && (m.profile?.withPhoto(null).isEmpty ?? true)) m,
    ];
    final picked = await showTrainerSheet<String>(
      context,
      (sheet) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(text.match, style: TT.h3),
          const SizedBox(height: 12),
          if (free.isEmpty) Text(text.matchEmpty, style: TT.body),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheet).height * 0.5,
            ),
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final m in free)
                  ChoirRow(
                    key: Key('match_${m.id}'),
                    icon: Ic.user,
                    title: m.name,
                    subtitle: m.part == null ? null : text.partName(m.part!),
                    onTap: () => Navigator.of(sheet).pop(m.id),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    if (picked == null || !context.mounted) return;
    if (await runOnline(
      context,
      () => store.roster.join(choirId, off.id, picked),
    )) {
      nav.pop();
    }
  }

  Future<void> _remove(BuildContext context) async {
    final store = ChoirScope.read(context).store;
    final text = CT.of(context);
    final nav = Navigator.of(context);
    if (!await confirmDialog(
          context,
          title: text.removeSinger,
          message: text.removeSingerBody,
          cancel: text.cancel,
          confirm: text.delete,
        ) ||
        !context.mounted) {
      return;
    }
    if (await runOnline(
      context,
      () => store.roster.remove(choirId, [singerId]),
    )) {
      nav.pop();
    }
  }
}

/// Writes down what the conductor knows; with no [singerId] it adds a singer
/// who is not in the app.
class SingerEditor extends StatefulWidget {
  const SingerEditor({super.key, required this.choirId, this.singerId});
  final String choirId;
  final String? singerId;
  @override
  State<SingerEditor> createState() => _SingerEditorState();
}

/// The singer's picture, large, with the ways to change it.
class _Portrait extends StatelessWidget {
  const _Portrait({required this.choirId, required this.singer});
  final String choirId;
  final RosterSinger singer;

  @override
  Widget build(BuildContext context) {
    final scope = ChoirScope.of(context);
    final text = CT.of(context);
    final roster = scope.store.roster;
    final has = singer.profile?.photo != null;
    final own = singer.card?.photoId != null;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Row(
        children: [
          SingerFace(singer, choirId: choirId, size: 96),
          const SizedBox(width: 8),
          if (own)
            Expanded(child: Text(text.photoBySinger, style: TT.small))
          else if (scope.files is PhotoFiles && roster.ready(choirId))
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextLink(
                    has ? text.changePhoto : text.addPhoto,
                    key: const Key('photo_choose'),
                    onTap: () => choosePhoto(
                      context,
                      choirId: choirId,
                      singerId: singer.id,
                    ),
                  ),
                  if (has)
                    TextLink(
                      text.removePhoto,
                      key: const Key('photo_remove'),
                      onTap: () async {
                        if (!await confirmDialog(
                              context,
                              title: text.removePhoto,
                              message: text.removePhotoBody,
                              cancel: text.cancel,
                              confirm: text.delete,
                            ) ||
                            !context.mounted) {
                          return;
                        }
                        await runOnline(
                          context,
                          () => roster.setPhoto(choirId, singer.id, null),
                        );
                      },
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _SingerEditorState extends State<SingerEditor> {
  final _name = TextEditingController();
  final _birthday = TextEditingController();
  final _instrument = TextEditingController();
  final _note = TextEditingController();
  final _skills = <SingerSkill, SkillLevel>{};
  ChoirPart? _part;
  PartDesk? _desk;
  HeardRange? _heardBefore;
  int? _low, _high;
  String? _photo;
  var _solo = false;
  var _checked = false;
  var _busy = false;
  var _filled = false;

  bool get _offApp =>
      widget.singerId == null ||
      (ChoirScope.read(
            context,
          ).store.roster.profile(widget.choirId, widget.singerId!)?.offApp ??
          false);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_filled) return;
    _filled = true;
    final id = widget.singerId;
    final p = id == null
        ? null
        : ChoirScope.read(context).store.roster.profile(widget.choirId, id);
    if (p == null) return;
    _name.text = p.name ?? '';
    _part = p.part;
    _desk = p.desk;
    _birthday.text = p.birthday?.text ?? '';
    _heardBefore = p.heard;
    _low = p.heard?.span.low;
    _high = p.heard?.span.high;
    _skills.addAll(p.skills);
    _solo = p.solo;
    _instrument.text = p.instrument;
    _note.text = p.note;
    _photo = p.photo;
  }

  @override
  void dispose() {
    _name.dispose();
    _birthday.dispose();
    _instrument.dispose();
    _note.dispose();
    super.dispose();
  }

  bool _wrongDay(DateTime today) =>
      _birthday.text.isNotEmpty &&
      Birthday.parse(_birthday.text, today: today) == null;

  Future<void> _save() async {
    final store = ChoirScope.read(context).store;
    final nav = Navigator.of(context);
    setState(() => _checked = true);
    if (_wrongDay(store.now)) return;
    final low = _low, high = _high;
    final span = low == null || high == null ? null : NoteSpan(low, high);
    final profile = SingerProfile(
      id: widget.singerId ?? store.newHex(),
      name: _offApp ? _name.text.trim() : null,
      part: _offApp ? _part : null,
      desk: _desk,
      birthday: Birthday.parse(_birthday.text, today: store.now),
      // The same notes keep the day they were heard.
      heard: span == null
          ? null
          : span == _heardBefore?.span
          ? _heardBefore
          : HeardRange(span, store.now.toUtc()),
      skills: _skills,
      solo: _solo,
      instrument: _instrument.text.trim(),
      note: _note.text.trim(),
      // Chosen on the card, only carried along here.
      photo: _photo,
    );
    setState(() => _busy = true);
    final ok = await runOnline(
      context,
      () => store.roster.put(widget.choirId, profile),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) nav.pop();
  }

  void _startRange() {
    final store = ChoirScope.read(context).store;
    final s = widget.singerId == null
        ? null
        : _find(store, widget.choirId, widget.singerId!);
    final part = _offApp ? _part : s?.part;
    setState(() {
      _low = s?.range?.low ?? part?.voice.low ?? 55;
      _high = s?.range?.high ?? part?.voice.high ?? 72;
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = ChoirScope.of(context).store;
    final text = CT.of(context);
    final offApp = _offApp;
    final singer = widget.singerId == null
        ? null
        : _find(store, widget.choirId, widget.singerId!);
    final low = _low, high = _high;
    return ChoirPage(
      title: offApp ? (singer?.name ?? text.addOffApp) : singer?.name ?? '',
      crumb: text.boardTab,
      bottom: BigButton(
        key: const Key('singer_save'),
        label: text.save,
        icon: Ic.check,
        busy: _busy,
        onPressed: offApp && _name.text.trim().isEmpty ? null : _save,
      ),
      children: [
        if (offApp) ...[
          TextField(
            key: const Key('singer_name'),
            controller: _name,
            maxLength: SingerProfile.maxName,
            textCapitalization: TextCapitalization.words,
            onChanged: (_) => setState(() {}),
            decoration: choirField(text.singerName).copyWith(counterText: ''),
          ),
          Caption(text.part),
          PartChips(
            selected: {?_part},
            onTap: (p) => setState(() => _part = _part == p ? null : p),
          ),
          const SizedBox(height: 16),
        ],
        if (singer?.card?.birthday case final own?)
          RowGroup(
            children: [
              GroupRow(
                key: const Key('singer_birthday_own'),
                title: '${text.birthday}: ${own.text}',
                subtitle: text.bySinger,
              ),
            ],
          )
        else
          BirthdayField(
            key: const Key('singer_birthday_field'),
            controller: _birthday,
            label: text.birthday,
            error: _checked && _wrongDay(store.now) ? text.birthdayWrong : null,
            onChanged: (_) {
              if (_checked) setState(() {});
            },
          ),
        Caption(text.deskTitle),
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: [
            for (final d in PartDesk.values)
              OptionChip(
                key: Key('singer_desk_${d.name}'),
                label: text.desk(d),
                selected: _desk == d,
                onTap: () => setState(() => _desk = _desk == d ? null : d),
              ),
          ],
        ),
        Caption(text.heardRange),
        if (low == null || high == null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: SoftButton(
              key: const Key('singer_heard_add'),
              label: text.heardAdd,
              onPressed: _startRange,
            ),
          )
        else ...[
          RowGroup(
            children: [
              _NoteStep(
                key: const Key('singer_low'),
                label: text.lowest,
                midi: low,
                min: NoteSpan.minMidi,
                max: high - 1,
                onChanged: (v) => setState(() => _low = v),
              ),
              _NoteStep(
                key: const Key('singer_high'),
                label: text.highest,
                midi: high,
                min: low + 1,
                max: NoteSpan.maxMidi,
                onChanged: (v) => setState(() => _high = v),
              ),
            ],
          ),
          TextLink(
            text.heardRemove,
            onTap: () => setState(() => _low = _high = null),
          ),
        ],
        Caption(text.observations),
        Text(text.observationsHelp, style: TT.small),
        for (final k in SingerSkill.values) ...[
          const SizedBox(height: 14),
          Text(text.skill(k), style: TT.title),
          const SizedBox(height: 6),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              for (final l in SkillLevel.values)
                OptionChip(
                  key: Key('skill_${k.name}_${l.name}'),
                  label: text.level(l),
                  selected: _skills[k] == l,
                  onTap: () => setState(() {
                    if (_skills[k] == l) {
                      _skills.remove(k);
                    } else {
                      _skills[k] = l;
                    }
                  }),
                ),
            ],
          ),
        ],
        Caption(text.other),
        Row(
          children: [
            Expanded(child: Text(text.solo, style: TT.title)),
            Switch(
              key: const Key('singer_solo'),
              value: _solo,
              onChanged: (v) => setState(() => _solo = v),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          key: const Key('singer_instrument'),
          controller: _instrument,
          maxLength: SingerProfile.maxInstrument,
          decoration: choirField(text.instrument).copyWith(counterText: ''),
        ),
        const SizedBox(height: 10),
        TextField(
          key: const Key('singer_note_field'),
          controller: _note,
          maxLength: SingerProfile.maxNote,
          minLines: 3,
          maxLines: 8,
          decoration: choirField(text.noteTitle).copyWith(counterText: ''),
        ),
        const SizedBox(height: 10),
        Text(text.onlyYouSee, style: TT.small),
      ],
    );
  }
}

/// A note moved by semitones; holding is not needed, the start is close.
class _NoteStep extends StatelessWidget {
  const _NoteStep({
    super.key,
    required this.label,
    required this.midi,
    required this.min,
    required this.max,
    required this.onChanged,
  });
  final String label;
  final int midi, min, max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final text = CT.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
      child: Row(
        children: [
          Expanded(child: Text(label, style: TT.title)),
          IconButton(
            tooltip: '$label: ${text.lower}',
            onPressed: midi > min ? () => onChanged(midi - 1) : null,
            icon: const Icon(Ic.minus),
          ),
          SizedBox(
            width: 62,
            child: Semantics(
              liveRegion: true,
              child: Text(
                text.note(midi),
                textAlign: TextAlign.center,
                style: TT.title,
              ),
            ),
          ),
          IconButton(
            tooltip: '$label: ${text.higher}',
            onPressed: midi < max ? () => onChanged(midi + 1) : null,
            icon: const Icon(Ic.plus),
          ),
        ],
      ),
    );
  }
}
