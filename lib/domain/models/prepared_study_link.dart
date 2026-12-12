/// An external locator, never proof of ownership or permission.
class PreparedStudyLink {
  const PreparedStudyLink._(this.studyId);
  final String studyId;
  String get path => '/v1/studies/$studyId';

  static PreparedStudyLink? parse(String value) {
    if (value.length > 256) return null;
    // Match the wire representation. Uri normalizes explicit default ports and
    // encoded paths, which would broaden this deliberately exact contract.
    final match = RegExp(
      r'^(?:https://certifications\.asodya\.com|asodya-certifications://open)'
      r'/v1/studies/([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-'
      r'[0-9a-fA-F]{4}-[0-9a-fA-F]{12})$',
    ).firstMatch(value);
    if (match == null || match.end != value.length) return null;
    return PreparedStudyLink._(match.group(1)!.toLowerCase());
  }
}
