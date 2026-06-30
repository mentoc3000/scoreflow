import 'package:equatable/equatable.dart';

import '../models/text_annotation.dart';

/// State for the annotation system (the undoable annotation data).
///
/// Transient UI state (selection, add mode, default font size) lives in
/// [AnnotationUiCubit], not here, so it doesn't pollute undo/redo history.
class AnnotationState extends Equatable {
  final String? pdfPath;
  final List<TextAnnotation> annotations;
  final bool isSaving;
  final bool isLoading;

  const AnnotationState({
    this.pdfPath,
    this.annotations = const [],
    this.isSaving = false,
    this.isLoading = false,
  });

  /// Gets annotations for a specific page
  List<TextAnnotation> getAnnotationsForPage(int pageNumber) {
    return annotations.where((a) => a.pageNumber == pageNumber).toList();
  }

  /// Creates a copy with updated values
  AnnotationState copyWith({
    String? pdfPath,
    List<TextAnnotation>? annotations,
    bool? isSaving,
    bool? isLoading,
    bool clearPdfPath = false,
  }) {
    return AnnotationState(
      pdfPath: clearPdfPath ? null : (pdfPath ?? this.pdfPath),
      annotations: annotations ?? this.annotations,
      isSaving: isSaving ?? this.isSaving,
      isLoading: isLoading ?? this.isLoading,
    );
  }

  @override
  List<Object?> get props => [
        pdfPath,
        annotations,
        // isSaving and isLoading are transient operation status, intentionally
        // excluded from equality so they don't create undo/redo entries.
      ];
}
