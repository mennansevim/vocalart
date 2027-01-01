import 'choir.dart';
import 'choir_json.dart';
import 'singer_profile.dart';

/// Whether the server keeps singers' own cards
/// (supabase/migrations/20270101130000_member_cards.sql). Off until that
/// migration is applied to the remote project and the privacy text names
/// them: with it off no build asks for a card or offers to fill one in.
const memberCardServerEnabled = bool.fromEnvironment('MEMBER_CARD_SERVER');

/// What a singer told one choir about themselves (KORO-KIMLIK-01): a
/// birthday, a picture, or both. Their own choice, read by them and by the
/// choir's conductor only, and gone when they take it back or leave.
class MemberCard {
  MemberCard({
    required this.choirId,
    required this.memberId,
    this.birthday,
    this.photoId,
  }) {
    if (choirId.trim().isEmpty || memberId.trim().isEmpty) {
      throw ArgumentError('A card needs ids');
    }
    if (photoId != null && !_id.hasMatch(photoId!)) {
      throw ArgumentError('Picture id');
    }
    if (birthday == null && photoId == null) {
      throw ArgumentError('An empty card is no card');
    }
  }

  /// It becomes part of a file name.
  static final _id = RegExp(r'^[a-f0-9-]{32,36}$');

  final String choirId;
  final String memberId;
  final Birthday? birthday;

  /// The server's id of the picture; a new picture has a new one.
  final String? photoId;

  Map<String, Object?> toJson() => {
    'choirId': choirId,
    'memberId': memberId,
    'birthday': ?birthday?.toJson(),
    'photoId': ?photoId,
  };

  factory MemberCard.fromJson(Map<String, Object?> json) {
    final born = opt<Map<String, Object?>>(json, 'birthday');
    try {
      return MemberCard(
        choirId: reqId(json, 'choirId'),
        memberId: reqId(json, 'memberId'),
        birthday: born == null ? null : Birthday.fromJson(born),
        photoId: opt<String>(json, 'photoId'),
      );
    } on ArgumentError catch (e) {
      throw FormatException('choir: card ${e.message}');
    }
  }
}

/// Only singers stand on the conductor's board, so only they have a card.
bool canHaveCard(ChoirMember? me) => me != null && me.isSinger;

/// A card is read by its singer and by the conductor.
bool canSeeCard(ChoirMember? viewer, MemberCard card) =>
    viewer != null &&
    viewer.choirId == card.choirId &&
    (viewer.isConductor || viewer.userId == card.memberId);
