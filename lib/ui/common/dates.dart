// Polskie nazwy dni i miesięcy (bez zależności od intl).
const dayNames = ['Poniedziałek', 'Wtorek', 'Środa', 'Czwartek', 'Piątek', 'Sobota', 'Niedziela'];
const dayShort = ['Pn', 'Wt', 'Śr', 'Cz', 'Pt', 'So', 'Nd'];
const monthsGen = ['stycznia', 'lutego', 'marca', 'kwietnia', 'maja', 'czerwca', 'lipca', 'sierpnia', 'września', 'października', 'listopada', 'grudnia'];

String dm(DateTime d) => '${d.day}.${d.month.toString().padLeft(2, '0')}';
String dmy(DateTime d) => '${d.day}.${d.month.toString().padLeft(2, '0')}.${d.year}';
String longDate(DateTime d) => '${d.day} ${monthsGen[d.month - 1]}';

/// „za 25 min”, „za 1 h 10 min”
String inLabel(Duration d) {
  final m = d.inMinutes;
  if (m < 1) return 'za chwilę';
  if (m < 60) return 'za $m min';
  final h = m ~/ 60, r = m % 60;
  if (h >= 24) {
    final days = (h / 24).round();
    return days == 1 ? 'jutro' : 'za $days dni';
  }
  return r == 0 ? 'za $h h' : 'za $h h $r min';
}
