import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scoreflow/features/pdf_viewer/bloc/annotation_ui_cubit.dart';

void main() {
  group('AnnotationUiCubit', () {
    test('initial state has no selection and is not in add mode', () {
      final cubit = AnnotationUiCubit();
      expect(cubit.state, const AnnotationUiState());
      cubit.close();
    });

    blocTest<AnnotationUiCubit, AnnotationUiState>(
      'select emits the selected id (the bug that dedup used to swallow)',
      build: () => AnnotationUiCubit(),
      act: (cubit) => cubit.select('a1'),
      expect: () => const [AnnotationUiState(selectedAnnotationId: 'a1')],
    );

    blocTest<AnnotationUiCubit, AnnotationUiState>(
      'selecting a different annotation emits the new id',
      build: () => AnnotationUiCubit(),
      seed: () => const AnnotationUiState(selectedAnnotationId: 'a1'),
      act: (cubit) => cubit.select('a2'),
      expect: () => const [AnnotationUiState(selectedAnnotationId: 'a2')],
    );

    blocTest<AnnotationUiCubit, AnnotationUiState>(
      'clearSelection removes the selection',
      build: () => AnnotationUiCubit(),
      seed: () => const AnnotationUiState(selectedAnnotationId: 'a1'),
      act: (cubit) => cubit.clearSelection(),
      expect: () => const [AnnotationUiState()],
    );

    blocTest<AnnotationUiCubit, AnnotationUiState>(
      'toggleAddMode enables add mode and clears selection',
      build: () => AnnotationUiCubit(),
      seed: () => const AnnotationUiState(selectedAnnotationId: 'a1'),
      act: (cubit) => cubit.toggleAddMode(),
      expect: () => const [AnnotationUiState(isAddMode: true)],
    );

    blocTest<AnnotationUiCubit, AnnotationUiState>(
      'selectNewlyAdded selects the annotation and leaves add mode',
      build: () => AnnotationUiCubit(),
      seed: () => const AnnotationUiState(isAddMode: true),
      act: (cubit) => cubit.selectNewlyAdded('new'),
      expect: () => const [AnnotationUiState(selectedAnnotationId: 'new')],
    );

    blocTest<AnnotationUiCubit, AnnotationUiState>(
      'clearSelectionIfSelected only clears the matching id',
      build: () => AnnotationUiCubit(),
      seed: () => const AnnotationUiState(selectedAnnotationId: 'a1'),
      act: (cubit) {
        cubit.clearSelectionIfSelected('other'); // no-op
        cubit.clearSelectionIfSelected('a1'); // clears
      },
      expect: () => const [AnnotationUiState()],
    );

    blocTest<AnnotationUiCubit, AnnotationUiState>(
      'setDefaultFontSize updates the default',
      build: () => AnnotationUiCubit(),
      act: (cubit) => cubit.setDefaultFontSize(20),
      expect: () => const [AnnotationUiState(defaultFontSize: 20)],
    );

    blocTest<AnnotationUiCubit, AnnotationUiState>(
      'reset returns to the initial state',
      build: () => AnnotationUiCubit(),
      seed: () => const AnnotationUiState(selectedAnnotationId: 'a1', isAddMode: true, defaultFontSize: 30),
      act: (cubit) => cubit.reset(),
      expect: () => const [AnnotationUiState()],
    );
  });
}
