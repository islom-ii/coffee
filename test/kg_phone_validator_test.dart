import 'package:flutter_test/flutter_test.dart';
import 'package:foodpoint/features/auth/domain/kg_phone_validator.dart';
import 'package:flutter/services.dart';

void main() {
  test('accepts Kyrgyz mobile numbers with country code or local prefix', () {
    expect(KgPhoneValidator.isValid('+996555123456'), isTrue);
    expect(KgPhoneValidator.isValid('+996 555 123 456'), isTrue);
    expect(KgPhoneValidator.normalize('0555123456'), '+996555123456');
  });

  test('registration accepts any first digit after +996', () {
    for (var digit = 0; digit <= 9; digit++) {
      final formatted = const KgPhoneInputFormatter().formatEditUpdate(
        const TextEditingValue(text: '+996'),
        TextEditingValue(text: '+996${digit}55123456'),
      );
      expect(formatted.text, '+996 ${digit}55 123 456');
      expect(KgPhoneValidator.validate(formatted.text), isNull);
    }
  });

  test('rejects incomplete numbers, wrong country and overlong numbers', () {
    expect(KgPhoneValidator.isValid('+99615512345'), isFalse);
    expect(KgPhoneValidator.isValid('+995255123456'), isFalse);
    expect(KgPhoneValidator.isValid('+996555123456789'), isFalse);
    expect(KgPhoneValidator.validate('+996555123456'), isNull);
  });

  test(
    'formats pasted and typed phone numbers without losing cursor position',
    () {
      const formatter = KgPhoneInputFormatter();
      final pasted = formatter.formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(
          text: '0555123456',
          selection: TextSelection.collapsed(offset: 10),
        ),
      );

      expect(pasted.text, '+996 555 123 456');
      expect(pasted.selection.extentOffset, pasted.text.length);

      final typed = formatter.formatEditUpdate(
        const TextEditingValue(
          text: '+996 555',
          selection: TextSelection.collapsed(offset: 8),
        ),
        const TextEditingValue(
          text: '+996 5551',
          selection: TextSelection.collapsed(offset: 9),
        ),
      );
      expect(typed.text, '+996 555 1');
      expect(typed.selection.extentOffset, typed.text.length);
    },
  );
}
