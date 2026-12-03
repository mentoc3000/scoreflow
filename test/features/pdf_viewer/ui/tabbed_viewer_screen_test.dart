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

void main() {
  testWidgets('switching from a missing PDF restores the selected tab', (
    tester,
  ) async {
    final missing = DocumentTab.fromPath(
      path.join('scores', 'missing.pdf'),
    ).copyWith(id: 'missing');
    final available = DocumentTab.fromPath(
      path.join('scores', 'available.pdf'),
    );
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
    whenListen(viewer, states.stream, initialState: const PdfViewerInitial());
    addTearDown(states.close);
    final annotationRepository = _AnnotationRepository();
    when(
      () => annotationRepository.loadAnnotations(available.filePath),
    ).thenAnswer((_) async => []);
    final document = _PdfDocument();
    when(() => document.pages).thenReturn([]);

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<PdfViewerBloc>.value(value: viewer),
          BlocProvider(
            create: (_) =>
                TabManagerBloc(persistenceRepository: repository)
                  ..add(const TabsRestoreRequested()),
          ),
          BlocProvider(
            create: (_) => AnnotationBloc(repository: annotationRepository),
          ),
          BlocProvider(create: (_) => AnnotationUiCubit()),
        ],
        child: const MaterialApp(home: TabbedViewerScreen()),
      ),
    );
    await tester.pumpAndSettle();
    verify(() => viewer.add(RecentFileOpened(missing.filePath))).called(1);

    states.add(const PdfViewerError(message: 'File not found'));
    await tester.pumpAndSettle();
    expect(find.text('File not found'), findsOneWidget);

    await tester.tap(find.text('available.pdf'));
    await tester.pumpAndSettle();
    verify(() => viewer.add(RecentFileOpened(available.filePath))).called(1);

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
  });
}
