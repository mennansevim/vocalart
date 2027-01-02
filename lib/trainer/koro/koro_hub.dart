import 'dart:async';

import 'package:flutter/material.dart';

import '../../domain/lang.dart';
import '../app/scope.dart';
import '../domain/curriculum.dart';
import '../domain/exam_plan.dart';
import '../domain/pro_plan.dart';
import '../domain/trainers.dart';
import '../exam/exam_plan_view.dart' show showExamPlanSheet;
import '../exam/mock_exam_screen.dart' show PieceStationScreen;
import '../learn/skill_screen.dart' show openNextLesson;
import '../ranking/daily_challenge_view.dart' show openDailyChallenge;
import '../sing/sing_note_station_screen.dart';
import '../state/trainer_store.dart';
import '../ui/answer_tiles.dart' show wordWidth;
import '../ui/kit.dart';
import '../ui/mascot_catalog.dart';
import '../ui/opening_rows.dart';
import '../ui/soft_page.dart';
import '../ui/study_page_header.dart' show HeaderButton;
import 'exercise_catalog.dart';
import 'exercise_tab_parts.dart';

/// "Serbest": everything outside the programme, a tab of its own since
/// SEKME-DORT-01 (the programme is the Seviyeler tab).
///
/// SERBEST-02 (2027-01-01, the drawing "Açılan satırlar" the user approved):
/// the lesson to go on with, then four sections that open in place, one at a
/// time. A row starts its exercise; a topic's row opens its lessons. Status
/// tags stay honest about what is experimental, draft or still waiting for
/// recordings.
class KoroHub extends StatefulWidget {
  const KoroHub({super.key, this.asTab = false});

  /// Shown as a home tab: no back button, a profile button.
  final bool asTab;

  @override
  State<KoroHub> createState() => _KoroHubState();
}

class _KoroHubState extends State<KoroHub> {
  /// The open section; null = the learner closed them all.
  ExerciseArea? _open = ExerciseArea.ear;

  @override
  Widget build(BuildContext context) {
    final rows = _rows(context);
    final resume = _Resume.of(TrainerScope.of(context).store);
    return SoftPage(
      title: tr('Serbest', 'Free practice'),
      asTab: widget.asTab,
      action: HeaderButton(
        key: const Key('lib_all'),
        icon: Ic.search,
        label: tr('Çalışma ara', 'Search exercises'),
        onTap: () => Navigator.of(
          context,
        ).push<void>(MaterialPageRoute(builder: (_) => const _AllPage())),
      ),
      children: [
        if (resume != null) ...[
          _ResumeCard(resume),
          const SizedBox(height: 14),
        ],
        Column(
          key: const Key('lib_categories'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final a in _areas) ...[
              if (a != _areas.first) const SizedBox(height: 10),
              OpeningSection(
                headerKey: Key('cat_${a.name}'),
                leading: FamilyIcon(
                  icon: a == ExerciseArea.rhythm
                      ? Ic.hand
                      : CategorySquare.iconOf(a),
                  colors: areaTone(a),
                  size: 42,
                ),
                title: a.action,
                line: a.detail,
                open: _open == a,
                onToggle: () => setState(() => _open = _open == a ? null : a),
                body: Column(
                  key: Key('area_${a.name}'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final r in rows.where((r) => r.area == a))
                      _FreeRow(
                        r,
                        key: Key(r.id),
                        divided: r != rows.firstWhere((r) => r.area == a),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
        const _DraftNote(),
      ],
    );
  }
}

/// Its name on a button that leads here.
String get freePracticeTitle => tr('Serbest çalışma', 'Free practice');

/// The areas in the order they are offered, each as something to do.
const _areas = [
  ExerciseArea.ear,
  ExerciseArea.rhythm,
  ExerciseArea.voice,
  ExerciseArea.exam,
];

extension _AreaAction on ExerciseArea {
  String get action => switch (this) {
    ExerciseArea.ear => tr('Dinle', 'Listen'),
    _ => label,
  };

  String get detail => switch (this) {
    ExerciseArea.rhythm => tr('Dokun, alkışla, yaz', 'Tap, clap, write'),
    ExerciseArea.voice => tr(
      'Nefes, ısınma ve ezgi söyleme',
      'Breath, warm-up and melodies',
    ),
    ExerciseArea.exam => tr(
      'Deneme, kısa cümle, eser',
      'Mock exam, short phrases, piece',
    ),
    _ => tr(
      'Nota, aralık, akor, dizi ve oyunlar',
      'Notes, intervals, chords, scales and games',
    ),
  };
}

/// The lesson free practice offers first. "Kaldığın yer" is only said of a
/// path the learner has really begun; the topic picked at the start alone
/// does not count.
class _Resume {
  const _Resume(this.kind, this.next, this.line, {required this.begun});
  final TrainerKind kind;
  final LessonNode next;

  /// Null on the very first lesson: the button under it says "start".
  final String? line;
  final bool begun;

  /// Null once every path is finished.
  static _Resume? of(TrainerStore store) {
    bool begun(TrainerKind k) => store.completedCount(k) > 0;
    final last = TrainerKind.values.where((k) => k.id == store.lastTrainer);
    for (final k in [
      ...last.where(begun),
      ...TrainerKind.values.where(begun),
      ...last,
      ...TrainerKind.values,
    ]) {
      final next = store.nextNode(k);
      if (next == null) continue;
      final line = begun(k)
          ? tr('Kaldığın yer', 'Where you left off')
          : TrainerKind.values.any(begun)
          ? tr('Yeni konu', 'A new topic')
          : null;
      return _Resume(
        k,
        next,
        store.isProLocked(next) ? [?line, 'Premium'].join(', ') : line,
        begun: begun(k),
      );
    }
    return null;
  }
}

class _ResumeCard extends StatelessWidget {
  const _ResumeCard(this.resume);
  final _Resume resume;

  @override
  Widget build(BuildContext context) {
    final colors = StageTone.distance.of(dark: TC.isDark);
    final title = '${resume.kind.shortTitle}: ${resume.next.name}';
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: Container(
        key: const Key('free_resume'),
        padding: const EdgeInsets.fromLTRB(18, 14, 16, 16),
        decoration: BoxDecoration(
          color: colors.soft,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 4, bottom: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            title,
                            key: const Key('free_resume_title'),
                            style: TT.display.copyWith(
                              fontSize: 21,
                              height: 1.25,
                            ),
                          ),
                        ),
                        if (resume.line case final line?) ...[
                          const SizedBox(height: 3),
                          Text(line, style: TT.body.copyWith(color: TC.body)),
                        ],
                      ],
                    ),
                  ),
                ),
                if (!bigText(context) && mascotEnabled(context)) ...[
                  const SizedBox(width: 8),
                  const MascotView(MascotState.listening, size: 88),
                ],
              ],
            ),
            CardButton(
              key: const Key('free_resume_start'),
              label: resume.begun
                  ? tr('Devam et', 'Continue')
                  : tr('Başla', 'Start'),
              hint: title,
              icon: Ic.circlePlay,
              fill: colors.field,
              ink: TC.contrastOn(colors.field),
              onTap: () => unawaited(openNextLesson(context, resume.kind)),
            ),
          ],
        ),
      ),
    );
  }
}

/// One exercise of an open section. A play mark starts it, an arrow opens a
/// topic or a page; work that waits for recordings has neither.
class _FreeRow extends StatelessWidget {
  const _FreeRow(this.row, {super.key, required this.divided});
  final _Row row;
  final bool divided;

  @override
  Widget build(BuildContext context) {
    final open = row.open;
    final ink = open == null ? TC.muted : TC.ink;
    final colors = open == null ? (TC.primarySoft, TC.muted) : row.colors;
    final big = bigText(context);
    final title = TT.title.copyWith(fontSize: 16, height: 1.3, color: ink);
    final name = Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (big)
          // A long word ("Konservatuvar") gets smaller rather than broken.
          LayoutBuilder(
            builder: (context, box) {
              final style = DefaultTextStyle.of(context).style.merge(title);
              final fit =
                  box.maxWidth / (wordWidth(context, [row.title], style) + 1);
              return Text(
                row.title,
                style: fit < 1 ? title.copyWith(fontSize: 16 * fit) : title,
              );
            },
          )
        else
          Text(row.title, style: title),
        if (row.tag case final tag?)
          Tag(tag, color: open == null ? TC.muted : TC.koro),
      ],
    );
    final state = row.state == null
        ? null
        : Text(row.state!, key: row.stateKey, style: rowLine);
    return Semantics(
      container: true,
      button: open != null,
      label: [row.title, row.spokenState ?? row.subtitle, ?row.tag].join('. '),
      excludeSemantics: true,
      onTap: open,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: open == null
              ? null
              : () {
                  tapHaptic(context);
                  open();
                },
          child: Container(
            constraints: const BoxConstraints(minHeight: 54),
            padding: const EdgeInsets.fromLTRB(16, 9, 16, 9),
            decoration: divided
                ? BoxDecoration(
                    border: Border(top: BorderSide(color: TC.line)),
                  )
                : null,
            child: Row(
              children: [
                // Large text needs the whole width, or a long word breaks.
                if (!big) ...[
                  FamilyIcon(icon: row.icon, colors: colors),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: big && state != null
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [name, state],
                        )
                      : name,
                ),
                if (!big && state != null) ...[const SizedBox(width: 8), state],
                if (open != null) ...[
                  const SizedBox(width: 8),
                  Icon(
                    row.page ? Ic.chevronRight : Ic.circlePlay,
                    size: 18,
                    color: colors.$2,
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

/// Everything in one list with a line on each, and a search by name.
class _AllPage extends StatefulWidget {
  const _AllPage();
  @override
  State<_AllPage> createState() => _AllPageState();
}

class _AllPageState extends State<_AllPage> {
  final _search = TextEditingController();
  var _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// Turkish-aware lower case for the search ("İ" → "i", "I" → "ı").
  static String _fold(String s) =>
      s.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();

  @override
  Widget build(BuildContext context) {
    final rows = _rows(context);
    final query = _fold(_query.trim());
    final found = [
      for (final r in rows)
        if (_fold(r.title).contains(query) ||
            _fold(r.area.label).contains(query) ||
            _fold(r.area.action).contains(query))
          r,
    ];
    return SoftPage(
      title: tr('Tüm çalışmalar', 'All exercises'),
      subtitle: tr('Adını yaz ya da listeden seç', 'Type a name or pick one'),
      children: [
        _SearchField(
          controller: _search,
          onChanged: (v) => setState(() => _query = v),
        ),
        if (query.isEmpty)
          for (final a in _areas) ...[
            _Section(a.action, ''),
            for (final r in rows)
              if (r.area == a) _searchRow(r),
          ]
        else ...[
          _Section(
            tr('Arama', 'Search'),
            tr('${found.length} sonuç', '${found.length} results'),
            key: const Key('lib_search_results'),
          ),
          if (found.isEmpty) const _Empty(),
          for (final r in found) _searchRow(r),
        ],
        if (found.any((r) => r.unfinished)) const _DraftNote(),
      ],
    );
  }

  Widget _searchRow(_Row r) => r.open == null
      ? const _SoonRow()
      : ExerciseRow(
          key: Key(r.id),
          icon: r.icon,
          fill: r.colors.$1,
          ink: r.colors.$2,
          title: r.title,
          subtitle: r.subtitle,
          tag: r.tag,
          onTap: r.open,
        );
}

class _DraftNote extends StatelessWidget {
  const _DraftNote();
  @override
  Widget build(BuildContext context) => Padding(
    key: const Key('lib_draft_note'),
    padding: const EdgeInsets.fromLTRB(4, 18, 4, 0),
    // Its own node, or a screen reader reads it as the whole page's name.
    child: Semantics(
      container: true,
      child: Text(draftNoteText, style: TT.small),
    ),
  );
}

/// One exercise of free practice, for its section and for the search.
class _Row {
  const _Row(
    this.id,
    this.area, {
    required this.icon,
    required this.colors,
    required this.title,
    required this.subtitle,
    this.tag,
    this.state,
    this.stateKey,
    this.spokenState,
    this.page = false,
    this.unfinished = false,
    required this.open,
  });

  /// The row's key as text.
  final String id;
  final ExerciseArea area;
  final IconData icon;
  final (Color, Color) colors;
  final String title, subtitle;
  final String? tag;

  /// What is already there, at the end of the row: "3/28", "12 kart".
  final String? state;
  final Key? stateKey;

  /// [state] in words, in place of the subtitle.
  final String? spokenState;

  /// Opens a page to choose on, instead of starting something.
  final bool page;
  final bool unfinished;

  /// Null for work that is not open yet.
  final VoidCallback? open;
}

/// The rows of each section in the approved order; an exercise that is not
/// named here comes after them.
const _order = [
  'skill_pitch',
  'skill_interval',
  'skill_chord',
  'skill_scale',
  'skill_progression',
  'koro_wrong_note',
  'koro_voices',
  'free_challenge',
  'koro_melodic_dictation',
  'lib_review',
  'koro_rhythm_echo',
  'koro_clap',
  'koro_rhythm_dictation',
  'lib_breath',
  'lib_warmup',
  'koro_melody_echo',
  'koro_range',
  'lib_soon_chords',
  'lib_mock_exam',
  'exam_plan_edit',
  'lib_phrase_lessons',
  'lib_exam_single',
  'lib_exam_piece',
];

/// Every row: the catalog plus the ones that are no plain catalog entries
/// (today's challenge, review, range test, mock exam and its date, and the
/// closed 2/3/4-part echo).
List<_Row> _rows(BuildContext context) {
  final store = TrainerScope.of(context).store;
  final experimental = tr('Deneysel', 'Experimental');
  final rangeText = rangeLabel(store);
  final due = store.dueReview.length;
  final days = daysToExam(examDateFrom(store.answers), store.now);
  final ear = familyTint(StageTone.distance);
  final voice = familyTint(StageTone.voice);
  final exam = familyTint(StageTone.exam);
  final rows = [
    for (final e in exerciseEntries(context))
      _Row(
        (e.key! as ValueKey<String>).value,
        e.category,
        icon: e.icon,
        colors: e.tone != null ? familyTint(e.tone!) : areaTone(e.category),
        title: e.title,
        subtitle: e.subtitle,
        // Only what says how finished the work is.
        tag: e.lab ? e.tag : null,
        state: switch (e.skill) {
          final kind? =>
            '${store.completedCount(kind)}/${trainerPaths[kind]!.lessonCount}',
          null => null,
        },
        spokenState: switch (e.skill) {
          final kind? => tr(
            '${trainerPaths[kind]!.lessonCount} dersten '
                '${store.completedCount(kind)} tanesi bitti',
            '${store.completedCount(kind)} of '
                '${trainerPaths[kind]!.lessonCount} lessons done',
          ),
          null => null,
        },
        page: e.skill != null,
        unfinished: e.lab,
        open: e.onTap,
      ),
    _Row(
      'free_challenge',
      ExerciseArea.ear,
      icon: Ic.zap,
      colors: ear,
      title: tr('Günün meydan okuması', "Today's challenge"),
      subtitle: tr(
        'Her gün yeni sorular, herkese aynı',
        'New questions every day, the same for everyone',
      ),
      open: () => openDailyChallenge(context),
    ),
    if (due > 0)
      _Row(
        'lib_review',
        ExerciseArea.ear,
        icon: Ic.repeat,
        colors: ear,
        title: tr('Tekrar kartları', 'Review cards'),
        subtitle: tr('$due kart hazır', '$due cards ready'),
        state: tr('$due kart', '$due cards'),
        open: () => openReview(context),
      ),
    _Row(
      'koro_range',
      ExerciseArea.voice,
      icon: Ic.ruler,
      colors: voice,
      title: tr('Ses aralığını ölç', 'Measure your range'),
      subtitle: rangeText == null
          ? tr(
              'Piyanoyu dinle, tekrar et, mikrofon gerekli',
              'Hear the piano, repeat it, microphone needed',
            )
          : tr(
              'Son ölçüm: $rangeText, taslak',
              'Last measured: $rangeText, draft',
            ),
      tag: experimental,
      unfinished: true,
      open: () => openRangeTest(context),
    ),
    _Row(
      'lib_mock_exam',
      ExerciseArea.exam,
      icon: Ic.graduationCap,
      colors: exam,
      title: tr('Konservatuvar denemesi', 'Conservatory mock exam'),
      subtitle: tr(
        'Jüri önünde, yaklaşık 5 dakika; sınav notu değildir',
        'In front of a jury, about 5 minutes; no exam mark',
      ),
      tag: store.isFeatureLocked(ProFeature.mockExam) ? 'Premium' : null,
      open: () => openMockExam(context),
    ),
    _Row(
      'exam_plan_edit',
      ExerciseArea.exam,
      icon: Ic.calendar,
      colors: exam,
      title: tr('Sınav tarihin', 'Your exam date'),
      subtitle: days == null
          ? tr('Tarihi seç', 'Pick the date')
          : tr('$days gün kaldı', '$days days left'),
      state: days == null
          ? null
          : days == 0
          ? tr('bugün', 'today')
          : tr('$days gün kaldı', '$days days left'),
      stateKey: const Key('exam_days_left'),
      page: true,
      open: () => unawaited(showExamPlanSheet(context)),
    ),
    _Row(
      'lib_exam_single',
      ExerciseArea.exam,
      icon: Ic.mic,
      colors: exam,
      title: tr('Tek ses', 'Single note'),
      subtitle: tr(
        'Piyanodan duyduğun sesi söyle',
        'Sing the note you hear on the piano',
      ),
      tag: experimental,
      unfinished: true,
      open: () => pushExercise(
        context,
        SingNoteStationScreen(category: tr('Çalışma', 'Practice')),
        deviceOnly: true,
      ),
    ),
    _Row(
      'lib_exam_piece',
      ExerciseArea.exam,
      icon: Ic.music2,
      colors: exam,
      title: tr('Eser seslendirme', 'Prepared piece'),
      subtitle: tr(
        'Baştan sona söyle, kendin değerlendir, mikrofonsuz',
        'Sing it through, judge it yourself, no microphone',
      ),
      open: () => pushExercise(context, const PieceStationScreen()),
    ),
    // Waits for the recorded piano chords (AGENTS.md): named, never opened.
    _Row(
      'lib_soon_chords',
      ExerciseArea.voice,
      icon: Ic.piano,
      colors: voice,
      title: _soonTitle,
      subtitle: tr('Kayıtlar hazırlanıyor', 'Recordings on the way'),
      tag: _soonTag,
      open: null,
    ),
  ];
  int place(_Row r) {
    final i = _order.indexOf(r.id);
    return i < 0 ? _order.length : i;
  }

  // A stable sort, so unnamed exercises keep the catalog's order.
  final placed = rows.indexed.toList()
    ..sort((a, b) {
      final by = place(a.$2).compareTo(place(b.$2));
      return by != 0 ? by : a.$1.compareTo(b.$1);
    });
  return [for (final (_, r) in placed) r];
}

String get _soonTitle => tr('2, 3 ve 4 sesli tekrar', '2, 3 and 4-part echo');
String get _soonTag => tr('Yakında', 'Coming soon');

class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.onChanged});
  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: TextField(
      key: const Key('lib_search'),
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      style: TT.body,
      decoration: InputDecoration(
        hintText: tr(
          'Çalışma ara: akor, ritim, nefes…',
          'Search: chords, rhythm, breath…',
        ),
        hintStyle: TT.body.copyWith(color: TC.muted),
        prefixIcon: Icon(Ic.search, color: TC.muted, size: 20),
        suffixIcon: controller.text.isEmpty
            ? null
            : IconButton(
                tooltip: tr('Aramayı temizle', 'Clear search'),
                icon: Icon(Ic.x, color: TC.muted, size: 18),
                onPressed: () {
                  controller.clear();
                  onChanged('');
                },
              ),
        filled: true,
        fillColor: TC.card,
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: TC.primary, width: 1.5),
        ),
      ),
    ),
  );
}

class _Empty extends StatelessWidget {
  const _Empty();
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 48),
    child: Column(
      children: [
        if (mascotEnabled(context)) ...[
          const MascotView(MascotState.quiet, size: 72, still: true),
          const SizedBox(height: 12),
        ],
        Text(
          tr('Çalışma bulunamadı', 'No exercise found'),
          style: TT.title.copyWith(color: TC.body),
        ),
        const SizedBox(height: 4),
        Text(
          tr('Başka bir kelime dene.', 'Try another word.'),
          style: TT.small,
        ),
      ],
    ),
  );
}

class _Section extends StatelessWidget {
  const _Section(this.text, this.count, {super.key});
  final String text;
  final String count;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 12),
    child: Row(
      children: [
        Expanded(
          child: Semantics(header: true, child: Text(text, style: TT.section)),
        ),
        Text(count, style: TT.small),
      ],
    ),
  );
}

/// "Coming soon" line for work that waits on recordings: muted, not a
/// button, so the placeholder stays closed.
class _SoonRow extends StatelessWidget {
  const _SoonRow();
  @override
  Widget build(BuildContext context) => Opacity(
    key: const Key('lib_soon_chords'),
    opacity: 0.7,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: Row(
        children: [
          Icon(Ic.piano, size: 18, color: TC.muted),
          const SizedBox(width: 8),
          Expanded(
            child: Text(_soonTitle, style: TT.small.copyWith(color: TC.body)),
          ),
          const SizedBox(width: 8),
          Tag(_soonTag, color: TC.muted),
        ],
      ),
    ),
  );
}
