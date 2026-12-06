/// Curated official BibleProject videos. Videos remain hosted by YouTube.
class BibleVideo {
  final String id, title, language, passage;
  const BibleVideo(this.id, this.title, this.language, this.passage);
  String get url => 'https://www.youtube.com/watch?v=$id';
  String get saveKey => 'savedVideo:$id';
}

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
