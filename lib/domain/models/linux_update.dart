/// Strict public Linux release metadata. No server-provided URL is executable.
class LinuxBuild {
  const LinuxBuild(
    this.version,
    this.number, {
    this.hasExplicitBuildNumber = true,
  });
  final String version;
  final int number;
  final bool hasExplicitBuildNumber;
  factory LinuxBuild.fromJson(Map<String, dynamic> value) {
    final version = value['version'];
    if (version is! String ||
        !RegExp(r'^\d{1,9}\.\d{1,9}\.\d{1,9}$').hasMatch(version)) {
      throw const LinuxUpdateFailure('version');
    }
    final raw = value['build_number'];
    if (raw == null) {
      return LinuxBuild(version, 1, hasExplicitBuildNumber: false);
    }
    final number = raw is int ? raw : int.tryParse('$raw');
    if (number == null || number < 1 || number > 2147483647) {
      throw const LinuxUpdateFailure('version');
    }
    return LinuxBuild(version, number);
  }
  int compareVersion(LinuxBuild other) {
    final a = version.split('.').map(int.parse).toList();
    final b = other.version.split('.').map(int.parse).toList();
    for (var i = 0; i < 3; i++) {
      if (a[i] != b[i]) return a[i].compareTo(b[i]);
    }
    return 0;
  }

  bool same(LinuxBuild other) =>
      version == other.version &&
      (!hasExplicitBuildNumber || number == other.number);
  bool newerThan(LinuxBuild other) {
    if (!hasExplicitBuildNumber) {
      return compareVersion(other) > 0;
    }
    return compareVersion(other) >= 0 && number >= other.number && !same(other);
  }
  Map<String, dynamic> toJson() => {'version': version, 'build_number': number};
  String get label => '$version+$number';
}

class LinuxRelease {
  LinuxRelease(this.build, this.bytes, this.sha256);
  static const path = '/apps/certifications/v1/downloads/linux-x64';
  static final metadataUri = Uri.https('api.asodya.com', path);
  static final bytesUri = Uri.https('api.asodya.com', '$path/tar.gz');
  final LinuxBuild build;
  final int bytes;
  final String sha256;
  factory LinuxRelease.fromJson(Map<String, dynamic> value) {
    if (value['data'] is Map<String, dynamic>) value = value['data'];
    final build = LinuxBuild.fromJson(value);
    final bytes = value['size_bytes'];
    final hash = value['sha256'];
    if (bytes is! int ||
        bytes < 1 ||
        bytes > 512 * 1024 * 1024 ||
        hash is! String ||
        !RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(hash) ||
        value['filename'] != 'certifications-linux-x64.tar.gz' ||
        value['download_url'] != '$path/tar.gz') {
      throw const LinuxUpdateFailure('metadata');
    }
    return LinuxRelease(build, bytes, hash.toLowerCase());
  }
  Map<String, dynamic> toJson() => {
    ...build.toJson(),
    'size_bytes': bytes,
    'sha256': sha256,
    'filename': 'certifications-linux-x64.tar.gz',
    'download_url': '$path/tar.gz',
  };
}

class LinuxUpdateFailure implements Exception {
  const LinuxUpdateFailure(this.code, [this.detail]);
  final String code;
  final String? detail;
}

class LinuxUpdateProgress {
  const LinuxUpdateProgress(this.phase, {this.received = 0, this.total = 0});
  final String phase;
  final int received;
  final int total;
  double? get fraction => phase == 'downloading' && total > 0
      ? (received / total).clamp(0, 1)
      : null;
}
