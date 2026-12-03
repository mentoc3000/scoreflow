import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:scoreflow/features/pdf_viewer/bloc/annotation_bloc.dart';
import 'package:scoreflow/features/pdf_viewer/bloc/annotation_ui_cubit.dart';
import 'package:scoreflow/features/pdf_viewer/bloc/pdf_viewer_bloc.dart';
import 'package:scoreflow/features/pdf_viewer/bloc/pdf_viewer_state.dart';
import 'package:scoreflow/features/pdf_viewer/repositories/annotation_repository.dart';
import 'package:scoreflow/features/pdf_viewer/repositories/recent_files_repository.dart';
import 'package:scoreflow/features/pdf_viewer/ui/pdf_viewer_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Document extends Mock implements PdfDocument {}

class _AnnotationRepository extends Mock implements AnnotationRepository {}

class _ViewerBloc extends PdfViewerBloc {
  _ViewerBloc(RecentFilesRepository repository, PdfViewerLoaded initialState)
    : super(recentFilesRepository: repository) {
    emit(initialState);
  }
}

Future<PdfViewerBloc> _pumpViewer(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final document = _Document();
  when(() => document.pages).thenReturn([]);
  final annotations = _AnnotationRepository();
  when(
    () => annotations.loadAnnotations('score.pdf'),
  ).thenAnswer((_) async => []);

  final viewer = _ViewerBloc(
    RecentFilesRepository(prefs),
    PdfViewerLoaded(
      document: document,
      filePath: 'score.pdf',
      fileName: 'score.pdf',
      currentPage: 2,
      totalPages: 0,
      isBookmarkSidebarOpen: true,
    ),
  );
  addTearDown(viewer.close);

  await tester.pumpWidget(
    MultiBlocProvider(
      providers: [
        BlocProvider<PdfViewerBloc>.value(value: viewer),
        BlocProvider(create: (_) => AnnotationBloc(repository: annotations)),
        BlocProvider(create: (_) => AnnotationUiCubit()),
      ],
      child: const MaterialApp(home: PdfViewerScreen()),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  return viewer;
}

void main() {
  testWidgets(
    'the viewer shows platform shortcuts and toggles focus mode once',
    (tester) async {
      final viewer = await _pumpViewer(tester);
      final isWindows = defaultTargetPlatform == TargetPlatform.windows;
      final bookmarks = isWindows ? 'Ctrl+B' : '⌘B';
      final undo = isWindows ? 'Ctrl+Z' : '⌘Z';
      final redo = isWindows ? 'Ctrl+Shift+Z' : '⌘⇧Z';
      final focus = isWindows ? 'Ctrl+Shift+F' : '⌘⇧F';
      final modifier = isWindows
          ? LogicalKeyboardKey.controlLeft
          : LogicalKeyboardKey.metaLeft;

      expect(find.byTooltip('Hide bookmarks ($bookmarks)'), findsOneWidget);
      expect(find.byTooltip('Close bookmarks ($bookmarks)'), findsOneWidget);
      await tester.tap(find.byTooltip('Annotations'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Undo ($undo)'), findsOneWidget);
      expect(find.byTooltip('Redo ($redo)'), findsOneWidget);

      await tester.sendKeyDownEvent(modifier);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyUpEvent(modifier);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 500));

      expect((viewer.state as PdfViewerLoaded).isDistractionFreeMode, isTrue);
      expect(
        find.text('Focus Mode • Press $focus or Esc to exit'),
        findsOneWidget,
      );
    },
    variant: TargetPlatformVariant({
      TargetPlatform.windows,
      TargetPlatform.macOS,
    }),
  );

  testWidgets(
    'arrow keys in Windows search move the caret without turning a page',
    (tester) async {
      final viewer = await _pumpViewer(tester);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();

      final search = find.byWidgetPredicate(
        (widget) =>
            widget is TextField &&
            widget.decoration?.hintText == 'Search in document...',
      );
      await tester.enterText(search, 'key');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();

      final searchField = tester.widget<TextField>(search);
      expect(searchField.controller!.selection.baseOffset, 2);
      expect((viewer.state as PdfViewerLoaded).currentPage, 2);
    },
    variant: TargetPlatformVariant({TargetPlatform.windows}),
  );
}
