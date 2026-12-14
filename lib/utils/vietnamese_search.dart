const String _vietnameseChars =
    'aAeEoOuUiIdDyY'
    'áàạảãâấầậẩẫăắằặẳẵ'
    'ÁÀẠẢÃÂẤẦẬẨẪĂẮẰẶẲẴ'
    'éèẹẻẽêếềệểễ'
    'ÉÈẸẺẼÊẾỀỆỂỄ'
    'óòọỏõôốồộổỗơớờợởỡ'
    'ÓÒỌỎÕÔỐỒỘỔỖƠỚỜỢỞỠ'
    'úùụủũưứừựửữ'
    'ÚÙỤỦŨƯỨỪỰỬỮ'
    'íìịỉĩ'
    'ÍÌỊỈĨ'
    'đ'
    'Đ'
    'ýỳỵỷỹ'
    'ÝỲỴỶỸ';

const String _plainChars =
    'aAeEoOuUiIdDyY'
    'aaaaaaaaaaaaaaaaa'
    'AAAAAAAAAAAAAAAAA'
    'eeeeeeeeeee'
    'EEEEEEEEEEE'
    'ooooooooooooooooo'
    'OOOOOOOOOOOOOOOOO'
    'uuuuuuuuuuu'
    'UUUUUUUUUUU'
    'iiiii'
    'IIIII'
    'd'
    'D'
    'yyyyy'
    'YYYYY';

final Map<int, String> _diacriticMap = <int, String>{
  for (int i = 0; i < _vietnameseChars.length; i++)
    _vietnameseChars.codeUnitAt(i): _plainChars[i],
};

/// Removes Vietnamese diacritics (including `đ`/`Đ` -> `d`) and lowercases.
/// Also strips Unicode combining diacritical marks (U+0300..U+036F).
String removeVietnameseDiacritics(String input) {
  if (input.isEmpty) return '';
  final StringBuffer buffer = StringBuffer();
  for (final int rune in input.runes) {
    if (rune >= 0x0300 && rune <= 0x036F) {
      continue;
    }
    final String? mapped = _diacriticMap[rune];
    if (mapped != null) {
      buffer.write(mapped);
    } else {
      buffer.writeCharCode(rune);
    }
  }
  return buffer.toString().toLowerCase().trim();
}

bool matchesVietnameseQuery(String haystack, String query) {
  final String normalizedQuery = removeVietnameseDiacritics(query);
  if (normalizedQuery.isEmpty) return true;
  final String normalizedHaystack = removeVietnameseDiacritics(haystack);
  return normalizedHaystack.contains(normalizedQuery);
}
