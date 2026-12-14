import 'package:flutter_test/flutter_test.dart';
import 'package:nexu/features/workspace/domain/models/business_validators.dart';

void main() {
  group('BusinessValidators', () {
    test('Valid business name', () {
      expect(BusinessValidators.businessName('NEXU Enterprises'), isNull);
    });

    test('Empty business name rejected', () {
      expect(BusinessValidators.businessName(''), isNotNull);
    });

    test('Whitespace business name rejected', () {
      expect(BusinessValidators.businessName('   '), isNotNull);
    });

    test('Short business name rejected', () {
      expect(BusinessValidators.businessName('A'), isNotNull);
    });

    test('Long business name rejected', () {
      expect(BusinessValidators.businessName('A' * 101), isNotNull);
    });

    test('Legal name is optional', () {
      expect(BusinessValidators.legalName(''), isNull);
    });

    test('Long legal name rejected', () {
      expect(BusinessValidators.legalName('A' * 201), isNotNull);
    });

    test('Valid email accepted', () {
      expect(BusinessValidators.email('business@example.com'), isNull);
    });

    test('Invalid email rejected', () {
      expect(BusinessValidators.email('business@'), isNotNull);
    });

    test('Email is optional', () {
      expect(BusinessValidators.email(''), isNull);
    });

    test('Valid phone number accepted', () {
      expect(BusinessValidators.phone('+91 9876543210'), isNull);
    });

    test('Invalid phone number rejected', () {
      expect(BusinessValidators.phone('abcdef'), isNotNull);
    });

    test('Phone number is optional', () {
      expect(BusinessValidators.phone(''), isNull);
    });

    test('Address is optional', () {
      expect(BusinessValidators.address(''), isNull);
    });

    test('Long address rejected', () {
      expect(BusinessValidators.address('A' * 1001), isNotNull);
    });

    test('GSTIN format accepted', () {
      expect(BusinessValidators.gstin('07ABCDE1234F1Z5'), isNull);
    });

    test('Lowercase GSTIN format accepted', () {
      expect(BusinessValidators.gstin('07abcde1234f1z5'), isNull);
    });

    test('Invalid GSTIN rejected', () {
      expect(BusinessValidators.gstin('123456'), isNotNull);
    });

    test('GSTIN is optional', () {
      expect(BusinessValidators.gstin(''), isNull);
    });
  });
}
