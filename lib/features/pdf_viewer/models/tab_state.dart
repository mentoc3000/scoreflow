import 'package:equatable/equatable.dart';

/// Represents the state of a single tab (per-document state)
class TabState extends Equatable {
  final String tabId;
  final int currentPage;
  final bool isBookmarkSidebarOpen;
  final String? searchQuery;
  final bool isDistractionFreeMode;

  const TabState({
    required this.tabId,
    this.currentPage = 1,
    this.isBookmarkSidebarOpen = false,
    this.searchQuery,
    this.isDistractionFreeMode = false,
  });

  /// Creates a TabState from JSON
  factory TabState.fromJson(Map<String, dynamic> json) {
    return TabState(
      tabId: json['tabId'] as String,
      currentPage: json['currentPage'] as int? ?? 1,
      isBookmarkSidebarOpen: json['isBookmarkSidebarOpen'] as bool? ?? false,
      searchQuery: json['searchQuery'] as String?,
      isDistractionFreeMode: json['isDistractionFreeMode'] as bool? ?? false,
    );
  }

  /// Converts the TabState to JSON
  Map<String, dynamic> toJson() {
    return {
      'tabId': tabId,
      'currentPage': currentPage,
      'isBookmarkSidebarOpen': isBookmarkSidebarOpen,
      'searchQuery': searchQuery,
      'isDistractionFreeMode': isDistractionFreeMode,
    };
  }

  /// Creates a copy with updated values
  TabState copyWith({
    String? tabId,
    int? currentPage,
    bool? isBookmarkSidebarOpen,
    String? searchQuery,
    bool? isDistractionFreeMode,
  }) {
    return TabState(
      tabId: tabId ?? this.tabId,
      currentPage: currentPage ?? this.currentPage,
      isBookmarkSidebarOpen: isBookmarkSidebarOpen ?? this.isBookmarkSidebarOpen,
      searchQuery: searchQuery ?? this.searchQuery,
      isDistractionFreeMode: isDistractionFreeMode ?? this.isDistractionFreeMode,
    );
  }

  @override
  List<Object?> get props => [tabId, currentPage, isBookmarkSidebarOpen, searchQuery, isDistractionFreeMode];
}
