import 'package:crowdin_sdk/src/crowdin.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('canUseCachedDistribution', () {
    test(
        'returns true when distributionTimeToUpdate is null and translationTimestamp and cachedTranslationTimestamp match',
        () {
      const translationTimestamp = 123;
      const cachedTranslationTimestamp = 123;

      final result = canUseCachedTranslation(
        distributionTimeToUpdate: null,
        translationTimestamp: translationTimestamp,
        cachedTranslationTimestamp: cachedTranslationTimestamp,
      );

      expect(result, isTrue);
    });

    test('returns false when the manifest is newer than the cached translation',
        () {
      final result = canUseCachedTranslation(
        distributionTimeToUpdate: null,
        translationTimestamp: 456,
        cachedTranslationTimestamp: 123,
      );

      expect(result, isFalse);
    });

    test('returns true when the manifest is older than the cached translation',
        () {
      final result = canUseCachedTranslation(
        distributionTimeToUpdate: null,
        translationTimestamp: 123,
        cachedTranslationTimestamp: 456,
      );

      expect(result, isTrue);
    });

    test('returns true when there is no manifest but a cached translation', () {
      final result = canUseCachedTranslation(
        distributionTimeToUpdate: null,
        translationTimestamp: null,
        cachedTranslationTimestamp: 123,
      );

      expect(result, isTrue);
    });

    test('returns false when nothing is cached', () {
      final result = canUseCachedTranslation(
        distributionTimeToUpdate: null,
        translationTimestamp: 123,
        cachedTranslationTimestamp: null,
      );

      expect(result, isFalse);
    });

    test('returns true when distributionTimeToUpdate is after the current time',
        () {
      final distributionTimeToUpdate =
          DateTime.now().add(const Duration(minutes: 1));

      final result = canUseCachedTranslation(
        distributionTimeToUpdate: distributionTimeToUpdate,
        translationTimestamp: null,
        cachedTranslationTimestamp: null,
      );

      expect(result, isTrue);
    });

    test(
        'returns false when distributionTimeToUpdate is before the current time',
        () {
      final distributionTimeToUpdate =
          DateTime.now().subtract(const Duration(minutes: 1));

      final result = canUseCachedTranslation(
        distributionTimeToUpdate: distributionTimeToUpdate,
        translationTimestamp: null,
        cachedTranslationTimestamp: null,
      );

      expect(result, isFalse);
    });
  });
}
