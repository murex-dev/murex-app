/// Runs of Latin letters and digits inside an Arabic sentence.
///
/// A phone number, a handle, a link or a version is written left to right even
/// when the sentence around it is right to left. Without an isolate the bidi
/// algorithm reorders the run against its neighbours and "+201060291032" comes
/// out as "201060291032+", which reads as a different number. Every place a
/// Latin or numeric run sits inside Arabic text wraps it in [ltr].
library;

/// U+2066 LEFT-TO-RIGHT ISOLATE, U+2069 POP DIRECTIONAL ISOLATE.
const String _lri = '\u2066';
const String _pdi = '\u2069';

/// The text, isolated so it keeps its own direction inside RTL text.
String ltr(String text) => text.isEmpty ? text : '$_lri$text$_pdi';

/// Arabic-Indic digits to Latin ones. The app has one numeral style; text
/// arriving from a keyboard, a paste or a database can be either.
String latinDigits(String text) => text.replaceAllMapped(
      RegExp('[\u0660-\u0669]'),
      (m) => '${m.group(0)!.codeUnitAt(0) - 0x0660}',
    );
