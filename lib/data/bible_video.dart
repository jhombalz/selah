/// Curated official BibleProject videos. Videos remain hosted by YouTube.
class BibleVideo {
  final String id, title, language, passage;
  final List<VideoCoverage>? coverageRanges;
  final bool isSearchResult;
  final String? channelId, channelTitle, searchReference, searchScope;
  const BibleVideo(this.id, this.title, this.language, this.passage,
      {this.coverageRanges,
      this.isSearchResult = false,
      this.channelId,
      this.channelTitle,
      this.searchReference,
      this.searchScope});
  String get url => 'https://www.youtube.com/watch?v=$id';
  String get saveKey => 'savedVideo:$id';
  String get sourceName =>
      channelTitle ?? (isSearchResult ? 'YouTube' : 'BibleProject');
  String get sourceUrl => channelId == null
      ? (isSearchResult ? url : 'https://bibleproject.com/')
      : 'https://www.youtube.com/channel/$channelId';

  factory BibleVideo.fromSearchJson(Map<String, dynamic> json) {
    final id = json['id'],
        title = json['title'],
        channelId = json['channelId'],
        channelTitle = json['channelTitle'],
        language = json['language'],
        reference = json['reference'],
        scope = json['matchType'];
    if (id is! String ||
        !RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(id) ||
        title is! String ||
        title.isEmpty ||
        title.length > 500 ||
        channelId is! String ||
        !RegExp(r'^UC[A-Za-z0-9_-]{22}$').hasMatch(channelId) ||
        channelTitle is! String ||
        channelTitle.isEmpty ||
        channelTitle.length > 150 ||
        !['English', 'Tagalog'].contains(language) ||
        !['verse', 'chapter', 'book', 'general'].contains(scope) ||
        (reference != null &&
            (reference is! String ||
                VideoSelection.tryParse(reference) == null))) {
      throw const FormatException('Invalid video search result.');
    }
    return BibleVideo(id, title, language as String, '',
        isSearchResult: true,
        channelId: channelId,
        channelTitle: channelTitle,
        searchReference: reference as String?,
        searchScope: scope as String);
  }
  List<VideoCoverage> get coverage {
    if (coverageRanges != null) return coverageRanges!;
    final last = _lastChapter[id];
    if (last == null) return const [];
    final parts = passage.split('.');
    return [
      VideoCoverage(parts[0], int.parse(parts[1]), last),
      if (id == '7RNlfaRVrbI') const VideoCoverage('2KI', 1, 25),
      if (id == 'M8nLHKhl0h0') const VideoCoverage('NEH', 1, 13),
    ];
  }

  VideoMatch match(String? reference) {
    if (isSearchResult) {
      if (reference == null || reference != searchReference) {
        return VideoMatch.general;
      }
      return switch (searchScope) {
        'verse' => VideoMatch.passage,
        'chapter' => VideoMatch.chapter,
        'book' => VideoMatch.book,
        _ => VideoMatch.general,
      };
    }
    final selected = VideoSelection.tryParse(reference);
    if (selected == null) return VideoMatch.general;
    var best = VideoMatch.general;
    for (final range in coverage) {
      final result = range.match(selected);
      if (result.index < best.index) best = result;
    }
    return best;
  }

  /// Keep the reader's selection when the video covers its chapter.
  String referenceFor(String? reference) => isSearchResult
      ? searchReference == null
          ? ''
          : searchReference!.contains('.')
              ? searchReference!
              : '$searchReference.1'
      : match(reference).index <= VideoMatch.chapter.index
          ? reference!
          : passage;
}

enum VideoMatch { passage, chapter, book, general }

class VideoSelection {
  final String book;
  final int? chapter, firstVerse, lastVerse;
  const VideoSelection(
      this.book, this.chapter, this.firstVerse, this.lastVerse);
  static VideoSelection? tryParse(String? reference) {
    if (reference == null) return null;
    final match = RegExp(
            r'^([1-3]?[A-Z]{2,3})(?:\.([1-9]\d*)(?:\.([1-9]\d*)(?:-([1-9]\d*))?)?)?$')
        .firstMatch(reference);
    if (match == null) return null;
    final first = int.tryParse(match[3] ?? '');
    final last = int.tryParse(match[4] ?? match[3] ?? '');
    if (first != null && last! < first) return null;
    return VideoSelection(match[1]!, int.tryParse(match[2] ?? ''), first, last);
  }
}

class VideoCoverage {
  final String book;
  final int firstChapter, lastChapter;
  final int? firstVerse, lastVerse;
  const VideoCoverage(this.book, this.firstChapter, this.lastChapter,
      {this.firstVerse, this.lastVerse});
  VideoMatch match(VideoSelection selected) {
    if (book != selected.book) return VideoMatch.general;
    final chapter = selected.chapter;
    if (chapter == null || chapter < firstChapter || chapter > lastChapter) {
      return VideoMatch.book;
    }
    // Only claim passage-specific coverage when explicit verse metadata exists
    // and covers the whole selection. The current catalog is chapter-based.
    if (firstVerse != null && lastVerse != null) {
      if (firstChapter != lastChapter) return VideoMatch.book;
      if (selected.firstVerse != null &&
          selected.firstVerse! >= firstVerse! &&
          selected.lastVerse! <= lastVerse!) {
        return VideoMatch.passage;
      }
      return selected.firstVerse == null ? VideoMatch.chapter : VideoMatch.book;
    }
    return VideoMatch.chapter;
  }
}

/// Stable relevance ordering: preserve editorial order within each match group.
List<BibleVideo> rankBibleVideos(
        Iterable<BibleVideo> videos, String? reference) =>
    [
      for (final match in VideoMatch.values)
        ...videos.where((video) => video.match(reference) == match),
    ];

// Chapter coverage of the official overviews/narrative videos, not verse-level
// timestamps or claims that a video explains every individual verse.
const _lastChapter = <String, int>{
  'GQI72THyO5I': 11,
  'F4isSyennFo': 50,
  'jH_aojNJM3E': 18,
  'oNpTha80yyE': 40,
  '3Dv4-n6OYGI': 13,
  'HGHqu9-DtXk': 16,
  'XIb_dCIxzr0': 9,
  'G-2e9mMf7E8': 12,
  'CGbNw855ksw': 12,
  'Z-17KxpjL0Q': 28,
  'IJ-FekWUZzE': 27,
  'q5QEH9bH8AU': 34,
  'JqOqJlFF_eU': 24,
  'kOYy8iCfIJ4': 21,
  '0h1eoBeR4Jk': 4,
  'QJOju5Dw0V0': 31,
  'YvoWDXNDJgs': 24,
  'j9phNEaPrv8': 150,
  'AzmYV8GNAIM': 31,
  'lrsQ1tc-2wk': 12,
  '_VSQGDCjT-c': 11,
  'kXECjNcyaf0': 50,
  '2JFsmOzkxU0': 18,
  'YlblwKYQ2kA': 40,
  'YU5vPxcWhhw': 2,
  'OI4qXKCSiWk': 9,
  '0krrutkHz5I': 19,
  'QYWiL7LUNLA': 23,
  'uWIb6-_mec0': 24,
  'daSKx5N8cgE': 7,
  '5icr95b96Hc': 27,
  'CMQl7s_lngU': 36,
  'V0n1QC4tAlo': 34,
  'QRLZaUdyH8M': 24,
  's12w420uz_M': 21,
  'aIEj_0ZFwjg': 4,
  'FJxCsaer1L4': 31,
  'KYPF_b8yRn4': 24,
  '7RNlfaRVrbI': 22,
  'M8nLHKhl0h0': 10,
};

const bibleVideos = <BibleVideo>[
  BibleVideo('GQI72THyO5I', 'Genesis 1–11', 'English', 'GEN.1'),
  BibleVideo('F4isSyennFo', 'Genesis 12–50', 'English', 'GEN.12'),
  BibleVideo('jH_aojNJM3E', 'Exodus 1–18', 'English', 'EXO.1'),
  BibleVideo('oNpTha80yyE', 'Exodus 19–40', 'English', 'EXO.19'),
  BibleVideo('3Dv4-n6OYGI', 'Matthew 1–13', 'English', 'MAT.1'),
  BibleVideo('HGHqu9-DtXk', 'Mark', 'English', 'MRK.1'),
  BibleVideo('XIb_dCIxzr0', 'Luke 1–9', 'English', 'LUK.1'),
  BibleVideo('G-2e9mMf7E8', 'John 1–12', 'English', 'JHN.1'),
  BibleVideo('CGbNw855ksw', 'Acts 1–12', 'English', 'ACT.1'),
  BibleVideo('Z-17KxpjL0Q', 'Acts 13–28', 'English', 'ACT.13'),
  BibleVideo('IJ-FekWUZzE', 'Leviticus', 'English', 'LEV.1'),
  BibleVideo('q5QEH9bH8AU', 'Deuteronomy', 'English', 'DEU.1'),
  BibleVideo('JqOqJlFF_eU', 'Joshua', 'English', 'JOS.1'),
  BibleVideo('kOYy8iCfIJ4', 'Judges', 'English', 'JDG.1'),
  BibleVideo('0h1eoBeR4Jk', 'Ruth', 'English', 'RUT.1'),
  BibleVideo('QJOju5Dw0V0', '1 Samuel', 'English', '1SA.1'),
  BibleVideo('YvoWDXNDJgs', '2 Samuel', 'English', '2SA.1'),
  BibleVideo('j9phNEaPrv8', 'Psalms', 'English', 'PSA.1'),
  BibleVideo('AzmYV8GNAIM', 'Proverbs', 'English', 'PRO.1'),
  BibleVideo('lrsQ1tc-2wk', 'Ecclesiastes', 'English', 'ECC.1'),
  BibleVideo('_VSQGDCjT-c', 'Genesis 1–11', 'Tagalog', 'GEN.1'),
  BibleVideo('kXECjNcyaf0', 'Genesis 12–50', 'Tagalog', 'GEN.12'),
  BibleVideo('2JFsmOzkxU0', 'Exodo 1–18', 'Tagalog', 'EXO.1'),
  BibleVideo('YlblwKYQ2kA', 'Exodo 19–40', 'Tagalog', 'EXO.19'),
  BibleVideo(
      'YU5vPxcWhhw', 'Pinanganak si Jesus: Lucas 1–2', 'Tagalog', 'LUK.1'),
  BibleVideo(
      'OI4qXKCSiWk', 'Pagbautismo kay Jesus: Lucas 3–9', 'Tagalog', 'LUK.3'),
  BibleVideo(
      '0krrutkHz5I', 'Ang Nawawalang Anak: Lucas 9–19', 'Tagalog', 'LUK.9'),
  BibleVideo('QYWiL7LUNLA', 'Pinako sa krus si Jesus: Lucas 19–23', 'Tagalog',
      'LUK.19'),
  BibleVideo('uWIb6-_mec0', 'Ang muling pagkabuhay ni Jesus: Lucas 24',
      'Tagalog', 'LUK.24'),
  BibleVideo('daSKx5N8cgE', 'Pentecostes: Mga Gawa 1–7', 'Tagalog', 'ACT.1'),
  BibleVideo('5icr95b96Hc', 'Levitico', 'Tagalog', 'LEV.1'),
  BibleVideo('CMQl7s_lngU', 'Mga Bilang', 'Tagalog', 'NUM.1'),
  BibleVideo('V0n1QC4tAlo', 'Deuteronomio', 'Tagalog', 'DEU.1'),
  BibleVideo('QRLZaUdyH8M', 'Josue', 'Tagalog', 'JOS.1'),
  BibleVideo('s12w420uz_M', 'Mga Hukom', 'Tagalog', 'JDG.1'),
  BibleVideo('aIEj_0ZFwjg', 'Ruth', 'Tagalog', 'RUT.1'),
  BibleVideo('FJxCsaer1L4', '1 Samuel', 'Tagalog', '1SA.1'),
  BibleVideo('KYPF_b8yRn4', '2 Samuel', 'Tagalog', '2SA.1'),
  BibleVideo('7RNlfaRVrbI', '1–2 Mga Hari', 'Tagalog', '1KI.1'),
  BibleVideo('M8nLHKhl0h0', 'Ezra–Nehemias', 'Tagalog', 'EZR.1'),
];
