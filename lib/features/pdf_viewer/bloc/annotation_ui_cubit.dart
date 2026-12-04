import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Ephemeral, user-driven annotation UI state.
///
/// Kept separate from [AnnotationBloc] (a ReplayBloc) so that selecting an
/// annotation, toggling add mode, or changing the default font size triggers
/// UI rebuilds without polluting the annotation undo/redo history.
class AnnotationUiState extends Equatable {
  final String? selectedAnnotationId;
  final bool isAddMode;
  final double defaultFontSize;

  const AnnotationUiState({
    this.selectedAnnotationId,
    this.isAddMode = false,
    this.defaultFontSize = 14.0,
  });

  AnnotationUiState copyWith({
    String? selectedAnnotationId,
    bool? isAddMode,
    double? defaultFontSize,
    bool clearSelection = false,
  }) {
    return AnnotationUiState(
      selectedAnnotationId: clearSelection ? null : (selectedAnnotationId ?? this.selectedAnnotationId),
      isAddMode: isAddMode ?? this.isAddMode,
      defaultFontSize: defaultFontSize ?? this.defaultFontSize,
    );
  }

  @override
  List<Object?> get props => [selectedAnnotationId, isAddMode, defaultFontSize];
}

/// Cubit managing transient annotation UI state (selection, add mode, default
/// font size). Selection-driven UI changes belong here, not in the undoable
/// [AnnotationBloc].
class AnnotationUiCubit extends Cubit<AnnotationUiState> {
  AnnotationUiCubit() : super(const AnnotationUiState());

  /// Selects an annotation (e.g. on tap).
  void select(String annotationId) => emit(state.copyWith(selectedAnnotationId: annotationId));

  /// Clears the current selection.
  void clearSelection() => emit(state.copyWith(clearSelection: true));

  /// Toggles add mode and clears any current selection.
  void toggleAddMode() => emit(state.copyWith(isAddMode: !state.isAddMode, clearSelection: true));

  /// Selects a newly added annotation and leaves add mode.
  void selectNewlyAdded(String annotationId) =>
      emit(state.copyWith(selectedAnnotationId: annotationId, isAddMode: false));

  /// Clears the selection only if [annotationId] is currently selected.
  void clearSelectionIfSelected(String annotationId) {
    if (state.selectedAnnotationId == annotationId) {
      emit(state.copyWith(clearSelection: true));
    }
  }

  /// Sets the default font size used for new annotations.
  void setDefaultFontSize(double fontSize) => emit(state.copyWith(defaultFontSize: fontSize));

  /// Resets all UI state (e.g. when the document is closed).
  void reset() => emit(const AnnotationUiState());
}
