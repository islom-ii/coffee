import 'package:flutter/services.dart';

class KgPhoneValidator {
  static final _pattern = RegExp(r'^\+996\d{9}$');

  static String normalize(String input) {
    final cleaned = input.replaceAll(RegExp(r'[\s()-]'), '');
    if (cleaned.startsWith('996')) return '+$cleaned';
    if (cleaned.startsWith('0') && cleaned.length == 10) {
      return '+996${cleaned.substring(1)}';
    }
    return cleaned;
  }

  static bool isValid(String input) => _pattern.hasMatch(normalize(input));

  static String? validate(String? input) => isValid(input ?? '')
      ? null
      : 'Введите 9 цифр после +996';

  static List<TextInputFormatter> get formatters => [KgPhoneInputFormatter()];
}

class KgPhoneInputFormatter extends TextInputFormatter {
  const KgPhoneInputFormatter();

  static final _nonDigit = RegExp(r'\D');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(_nonDigit, '');
    final hasCountryCode = digits.startsWith('996');
    final hasTrunkPrefix = !hasCountryCode && digits.startsWith('0');
    var local = hasCountryCode ? digits.substring(3) : digits;
    if (hasTrunkPrefix) local = local.substring(1);
    if (local.length > 9) local = local.substring(0, 9);

    int digitsBeforeCursor(int offset) {
      final safeOffset = offset.clamp(0, newValue.text.length).toInt();
      final count = newValue.text
          .substring(0, safeOffset)
          .replaceAll(_nonDigit, '')
          .length;
      return (count - (hasCountryCode ? 3 : 0) - (hasTrunkPrefix ? 1 : 0))
          .clamp(0, local.length)
          .toInt();
    }

    final text = StringBuffer('+996');
    var cursorForBase = 4;
    var cursorForExtent = 4;
    final baseDigitCount = newValue.selection.baseOffset < 0
        ? local.length
        : digitsBeforeCursor(newValue.selection.baseOffset);
    final extentDigitCount = newValue.selection.extentOffset < 0
        ? local.length
        : digitsBeforeCursor(newValue.selection.extentOffset);

    for (var index = 0; index < local.length; index++) {
      if (index == 0 || index == 3 || index == 6) text.write(' ');
      text.write(local[index]);
      final outputOffset = text.length;
      if (index + 1 == baseDigitCount) cursorForBase = outputOffset;
      if (index + 1 == extentDigitCount) cursorForExtent = outputOffset;
    }

    if (baseDigitCount == 0) cursorForBase = 4;
    if (extentDigitCount == 0) cursorForExtent = 4;
    final formatted = text.toString();
    final selection = newValue.selection.isValid
        ? TextSelection(
            baseOffset: cursorForBase,
            extentOffset: cursorForExtent,
            affinity: newValue.selection.affinity,
            isDirectional: newValue.selection.isDirectional,
          )
        : TextSelection.collapsed(offset: formatted.length);

    return TextEditingValue(
      text: formatted,
      selection: selection,
      composing: TextRange.empty,
    );
  }
}
