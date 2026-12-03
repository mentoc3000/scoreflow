import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:path/path.dart' as path;
import 'package:pdfrx/pdfrx.dart';
import 'package:scoreflow/features/pdf_viewer/bloc/annotation_bloc.dart';
import 'package:scoreflow/features/pdf_viewer/bloc/annotation_ui_cubit.dart';
import 'package:scoreflow/features/pdf_viewer/bloc/pdf_viewer_bloc.dart';
import 'package:scoreflow/features/pdf_viewer/bloc/pdf_viewer_event.dart';
import 'package:scoreflow/features/pdf_viewer/bloc/pdf_viewer_state.dart';
import 'package:scoreflow/features/pdf_viewer/bloc/tab_manager_bloc.dart';
import 'package:scoreflow/features/pdf_viewer/bloc/tab_manager_event.dart';
import 'package:scoreflow/features/pdf_viewer/models/base_tab.dart';
import 'package:scoreflow/features/pdf_viewer/models/tab_state.dart';
import 'package:scoreflow/features/pdf_viewer/repositories/annotation_repository.dart';
import 'package:scoreflow/features/pdf_viewer/repositories/tab_persistence_repository.dart';
import 'package:scoreflow/features/pdf_viewer/ui/tabbed_viewer_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _PdfViewer extends MockBloc<PdfViewerEvent, PdfViewerState>
    implements PdfViewerBloc {}

class _PdfDocument extends Mock implements PdfDocument {}

class _AnnotationRepository extends Mock implements AnnotationRepository {}

Future<void> _pumpTabs(
  WidgetTester tester,
  PdfViewerBloc viewer,
  TabPersistenceRepository tabs,
  AnnotationRepository annotations,
) async {
  await tester.pumpWidget(
    MultiBlocProvider(
      providers: [
        BlocProvider<PdfViewerBloc>.value(value: viewer),
        BlocProvider(
          create: (_) =>
              TabManagerBloc(persistenceRepository: tabs)
                ..add(const TabsRestoreRequested()),
        ),
        BlocProvider(create: (_) => AnnotationBloc(repository: annotations)),
        BlocProvider(create: (_) => AnnotationUiCubit()),
      ],
      child: const MaterialApp(home: TabbedViewerScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('opening from Home loads annotations before any viewer action', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final tabs = TabPersistenceRepository(
      await SharedPreferences.getInstance(),
    );
    final viewer = _PdfViewer();
    final states = StreamController<PdfViewerState>();
    whenListen(viewer, states.stream, initialState: const PdfViewerInitial());
    addTearDown(states.close);

    final annotations = _AnnotationRepository();
    when(
      () => annotations.loadAnnotations('first.pdf'),
    ).thenAnswer((_) async => []);
    final document = _PdfDocument();
    when(() => document.pages).thenReturn([]);
    final loaded = PdfViewerLoaded(
      document: document,
      filePath: 'first.pdf',
      fileName: 'first.pdf',
      currentPage: 1,
      totalPages: 0,
    );
    await _pumpTabs(tester, viewer, tabs, annotations);
    expect(find.text('Open PDF'), findsOneWidget);

    states.add(loaded);
    await tester.pumpAndSettle();
    verify(() => annotations.loadAnnotations('first.pdf')).called(1);

    states.add(loaded.copyWith(searchQuery: 'allegro'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 500));
    verifyNever(() => annotations.loadAnnotations('first.pdf'));
  });

  for (final (switchWhileLoading, fails) in [
    (false, true),
    (true, true),
    (true, false),
  ]) {
    testWidgets(
      'switching ${switchWhileLoading ? 'during' : 'after'} a ${fails ? 'failed' : 'successful'} load restores the selected tab',
      (tester) async {
        final missing = DocumentTab.fromPath(
          path.join('scores', 'missing.pdf'),
        ).copyWith(id: 'missing');
        final available = DocumentTab.fromPath(
          path.join('scores', 'available.pdf'),
        ).copyWith(id: 'available');
        SharedPreferences.setMockInitialValues({});
        final repository = TabPersistenceRepository(
          await SharedPreferences.getInstance(),
        );
        await repository.saveTabs([missing, available]);
        await repository.saveActiveTabId(missing.id);
        await repository.saveTabStates({
          missing.id: TabState(tabId: missing.id, currentPage: 7),
          available.id: TabState(tabId: available.id, currentPage: 3),
        });

        final viewer = _PdfViewer();
        final states = StreamController<PdfViewerState>();
        whenListen(
          viewer,
          states.stream,
          initialState: const PdfViewerInitial(),
        );
        addTearDown(states.close);
        final annotationRepository = _AnnotationRepository();
        when(
          () => annotationRepository.loadAnnotations(available.filePath),
        ).thenAnswer((_) async => []);
        when(
          () => annotationRepository.loadAnnotations(missing.filePath),
        ).thenAnswer((_) async => []);
        final document = _PdfDocument();
        when(() => document.pages).thenReturn([]);

        await _pumpTabs(tester, viewer, repository, annotationRepository);
        await tester.pumpAndSettle();
        verify(() => viewer.add(RecentFileOpened(missing.filePath))).called(1);

        states.add(PdfViewerLoading(missing.filePath));
        await tester.pump();
        if (switchWhileLoading) {
          await tester.tap(find.text('available.pdf'));
          await tester.pump();
        }

        states.add(
          fails
              ? const PdfViewerError(message: 'File not found')
              : PdfViewerLoaded(
                  document: document,
                  filePath: missing.filePath,
                  fileName: 'missing.pdf',
                  currentPage: 1,
                  totalPages: 0,
                ),
        );
        await tester.pumpAndSettle();
        if (!switchWhileLoading) {
          expect(find.text('File not found'), findsOneWidget);
          await tester.tap(find.text('available.pdf'));
          await tester.pumpAndSettle();
        }
        verify(
          () => viewer.add(RecentFileOpened(available.filePath)),
        ).called(1);

        states.add(
          PdfViewerLoaded(
            document: document,
            filePath: available.filePath,
            fileName: 'available.pdf',
            currentPage: 1,
            totalPages: 0,
          ),
        );
        await tester.pumpAndSettle();
        verify(() => viewer.add(const PageNumberChanged(3))).called(1);
        verifyNever(() => viewer.add(const PageNumberChanged(7)));
        await tester.pump(const Duration(milliseconds: 500));
      },
    );
  }
}
