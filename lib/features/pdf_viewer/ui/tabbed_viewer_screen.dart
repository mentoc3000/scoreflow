import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/annotation_bloc.dart';
import '../bloc/annotation_event.dart';
import '../bloc/annotation_ui_cubit.dart';
import '../bloc/pdf_viewer_bloc.dart';
import '../bloc/pdf_viewer_event.dart';
import '../bloc/pdf_viewer_state.dart';
import '../bloc/tab_manager_bloc.dart';
import '../bloc/tab_manager_event.dart';
import '../bloc/tab_manager_state.dart';
import '../models/base_tab.dart';
import '../models/tab_state.dart';
import 'home_screen.dart';
import 'pdf_viewer_screen.dart';

/// Screen that manages multiple PDF document tabs
class TabbedViewerScreen extends StatelessWidget {
  const TabbedViewerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocListener<PdfViewerBloc, PdfViewerState>(
      listenWhen: (previous, current) =>
          current is PdfViewerInitial ||
          current is PdfViewerError ||
          (current is PdfViewerLoaded &&
              (previous is! PdfViewerLoaded || current.filePath != previous.filePath)),
      listener: (BuildContext context, PdfViewerState pdfState) {
        context.read<AnnotationUiCubit>().reset();
        final annotations = context.read<AnnotationBloc>();
        if (pdfState is! PdfViewerLoaded) {
          annotations.add(const AnnotationsCleared());
          return;
        }
        annotations.add(AnnotationsLoadRequested(pdfState.filePath));

        final tabState = context.read<TabManagerBloc>().state;
        if (tabState is! TabManagerLoaded) return;
        final activeTab = tabState.activeTab;
        if (activeTab is! HomeTab) return;

        // Resolve duplicate opens from Home without changing a selected document tab.
        final existingTab = tabState.tabs
            .whereType<DocumentTab>()
            .where((tab) => tab.filePath == pdfState.filePath)
            .firstOrNull;
        final tabManager = context.read<TabManagerBloc>();
        if (existingTab != null) {
          tabManager.add(TabSwitched(existingTab.id));
        } else {
          final documentTab = DocumentTab.fromPath(pdfState.filePath);
          tabManager.add(TabOpened(documentTab.copyWith(id: activeTab.id)));
        }
      },
      child: BlocBuilder<TabManagerBloc, TabManagerState>(
        builder: (BuildContext context, TabManagerState tabState) {
          // Show home screen when no tabs are open (shouldn't happen now)
          if (tabState is TabManagerInitial) {
            return const HomeScreen();
          }

          // Show loading while restoring tabs
          if (tabState is TabManagerLoading) {
            return const Scaffold(body: Center(child: CircularProgressIndicator()));
          }

          // Show error if tab management fails
          if (tabState is TabManagerError) {
            return Scaffold(
              body: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.error_outline, size: 48, color: Colors.red),
                    const SizedBox(height: 16),
                    Text(tabState.message),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () {
                        context.read<TabManagerBloc>().add(const AllTabsClosed());
                      },
                      child: const Text('Return to Home'),
                    ),
                  ],
                ),
              ),
            );
          }

          // Show tabs when loaded
          if (tabState is TabManagerLoaded) {
            return _TabbedViewerContent(tabState: tabState);
          }

          // Fallback
          return const HomeScreen();
        },
      ),
    );
  }
}

class _TabbedViewerContent extends StatefulWidget {
  final TabManagerLoaded tabState;

  const _TabbedViewerContent({required this.tabState});

  @override
  State<_TabbedViewerContent> createState() => _TabbedViewerContentState();
}

class _TabbedViewerContentState extends State<_TabbedViewerContent> {
  // When a document load is awaited for a tab switch, these hold a flag and the
  // saved state to apply once it finishes loading. Captured up front so the
  // continuous tab-state updater can't overwrite it. A boolean (rather than a
  // file path) is used because PdfViewerLoaded reports the resolved bookmark
  // path, which can differ from the tab's stored path.
  bool _awaitingRestore = false;
  TabState? _pendingRestoreState;
  bool _deferredDocumentLoad = false;

  @override
  void initState() {
    super.initState();
    // Load the active tab's document when this screen first appears
    _loadActiveTabDocument();
  }

  @override
  void didUpdateWidget(_TabbedViewerContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    // When the active tab changes, load the new tab's document
    if (oldWidget.tabState.activeTabId != widget.tabState.activeTabId) {
      _loadActiveTabDocument();
    }
  }

  /// Loads the active tab's document and restores its state
  void _loadActiveTabDocument() {
    _deferredDocumentLoad = false;
    // Only if it's not a home tab
    if (widget.tabState.activeTab != null && widget.tabState.activeTab is DocumentTab) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;

        final DocumentTab docTab = widget.tabState.activeTab! as DocumentTab;
        final PdfViewerState pdfState = context.read<PdfViewerBloc>().state;
        // Capture the saved state now, before any load emits a fresh
        // PdfViewerLoaded that the tab-state updater would persist over it.
        final TabState? savedState = widget.tabState.tabStates[docTab.id];

        if (pdfState is PdfViewerLoaded && pdfState.filePath == docTab.filePath) {
          // Same document is already loaded, just restore the tab's saved state
          _restoreTabState(savedState, pdfState);
        } else if (pdfState is PdfViewerInitial ||
            pdfState is PdfViewerError ||
            (pdfState is PdfViewerLoaded && pdfState.filePath != docTab.filePath)) {
          // Need to load the document. Arm a one-shot restore that fires when
          // the awaited document finishes loading (see the build() listener),
          // instead of racing a fixed delay.
          _awaitingRestore = true;
          _pendingRestoreState = savedState;
          context.read<PdfViewerBloc>().add(RecentFileOpened(docTab.filePath));
        } else if (pdfState is PdfViewerLoading) {
          _deferredDocumentLoad = true;
        }
      });
    } else if (widget.tabState.activeTab is HomeTab) {
      // Switching to home tab - close any open PDF
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final PdfViewerState pdfState = context.read<PdfViewerBloc>().state;
        if (pdfState is PdfViewerLoaded) {
          context.read<PdfViewerBloc>().add(const FileClosed());
        }
      });
    }
  }

  /// Applies a tab's saved state on top of the freshly loaded document.
  void _restoreTabState(TabState? savedState, PdfViewerLoaded currentState) {
    if (savedState == null) return;

    if (savedState.currentPage != currentState.currentPage) {
      context.read<PdfViewerBloc>().add(PageNumberChanged(savedState.currentPage));
    }
    if (savedState.isBookmarkSidebarOpen != currentState.isBookmarkSidebarOpen) {
      context.read<PdfViewerBloc>().add(const BookmarkSidebarToggled());
    }
    if (savedState.isDistractionFreeMode != currentState.isDistractionFreeMode) {
      context.read<PdfViewerBloc>().add(const DistractionFreeModeToggled());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Compact tab bar with integrated controls
        _TabBar(tabState: widget.tabState),
        // Active tab content
        Expanded(
          child: BlocListener<PdfViewerBloc, PdfViewerState>(
            listener: (BuildContext context, PdfViewerState pdfState) {
              if (_deferredDocumentLoad &&
                  (pdfState is PdfViewerLoaded || pdfState is PdfViewerError)) {
                _awaitingRestore = false;
                _pendingRestoreState = null;
                _loadActiveTabDocument();
                return;
              }

              // If an awaited load failed, abandon the pending restore so it
              // can't later be applied to a different tab's document.
              if (pdfState is PdfViewerError) {
                _awaitingRestore = false;
                _pendingRestoreState = null;
                return;
              }

              if (pdfState is! PdfViewerLoaded) return;

              // One-shot: a tab switch was waiting on a document to load.
              // Apply the saved state and skip persisting this transient state,
              // since the restore will emit the corrected state right after.
              if (_awaitingRestore) {
                final TabState? toRestore = _pendingRestoreState;
                _awaitingRestore = false;
                _pendingRestoreState = null;
                _restoreTabState(toRestore, pdfState);
                return;
              }

              // Persist the active tab's state when the PDF viewer state changes.
              if (widget.tabState.activeTabId != null) {
                final TabState currentTabState = TabState(
                  tabId: widget.tabState.activeTabId!,
                  currentPage: pdfState.currentPage,
                  isBookmarkSidebarOpen: pdfState.isBookmarkSidebarOpen,
                  searchQuery: pdfState.searchQuery,
                  isDistractionFreeMode: pdfState.isDistractionFreeMode,
                );
                context.read<TabManagerBloc>().add(TabStateUpdated(currentTabState));
              }
            },
            child: widget.tabState.activeTab is HomeTab
                ? const HomeScreen()
                : widget.tabState.activeTab is ConfigTab
                ? const Center(child: Text('Config Screen - Coming Soon!'))
                : const PdfViewerScreen(),
          ),
        ),
      ],
    );
  }
}

class _TabItem extends StatefulWidget {
  final BaseTab tab;
  final bool isActive;
  final VoidCallback onTap;
  final VoidCallback onClose;
  final int index;
  final Function(int oldIndex, int newIndex) onReorder;

  const _TabItem({
    required this.tab,
    required this.isActive,
    required this.onTap,
    required this.onClose,
    required this.index,
    required this.onReorder,
  });

  @override
  State<_TabItem> createState() => _TabItemState();
}

class _TabItemState extends State<_TabItem> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    return DragTarget<int>(
      onWillAcceptWithDetails: (DragTargetDetails<int> details) => details.data != widget.index,
      onAcceptWithDetails: (DragTargetDetails<int> details) {
        widget.onReorder(details.data, widget.index);
      },
      builder: (BuildContext context, List<int?> candidateData, List<dynamic> rejectedData) {
        final bool isDropTarget = candidateData.isNotEmpty;

        return Draggable<int>(
          data: widget.index,
          feedback: Material(
            elevation: 8,
            borderRadius: BorderRadius.circular(4),
            child: Opacity(opacity: 0.8, child: _buildTabContent(context, isDragging: true)),
          ),
          childWhenDragging: Opacity(opacity: 0.3, child: _buildTabContent(context)),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            decoration: BoxDecoration(
              border: isDropTarget ? Border.all(color: Theme.of(context).colorScheme.primary, width: 2) : null,
            ),
            child: _buildTabContent(context),
          ),
        );
      },
    );
  }

  Widget _buildTabContent(BuildContext context, {bool isDragging = false}) {
    return Listener(
      onPointerDown: (PointerDownEvent event) {
        // Middle mouse button has kMiddleMouseButton = 4
        if (event.buttons == 4) {
          widget.onClose();
        }
      },
      child: MouseRegion(
        onEnter: (_) => setState(() => _isHovered = true),
        onExit: (_) => setState(() => _isHovered = false),
        child: Container(
          height: 40,
          margin: const EdgeInsets.only(right: 1),
          decoration: BoxDecoration(
            color: widget.isActive
                ? Theme.of(context).colorScheme.surfaceContainerHighest
                : _isHovered
                ? Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5)
                : Colors.transparent,
            border: Border(
              bottom: BorderSide(
                color: widget.isActive ? Theme.of(context).colorScheme.primary : Colors.transparent,
                width: 2,
              ),
            ),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: widget.onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // File icon
                    Icon(
                      _getIconForTab(widget.tab),
                      size: 16,
                      color: widget.isActive
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    // File name (truncated if too long)
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 150),
                      child: Text(
                        widget.tab.displayName,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: widget.isActive ? FontWeight.w600 : FontWeight.normal,
                          color: widget.isActive
                              ? Theme.of(context).colorScheme.onSurface
                              : Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Close button
                    InkWell(
                      onTap: widget.onClose,
                      borderRadius: BorderRadius.circular(10),
                      child: Padding(
                        padding: const EdgeInsets.all(2),
                        child: Icon(
                          Icons.close,
                          size: 14,
                          color: _isHovered || widget.isActive
                              ? Theme.of(context).colorScheme.onSurfaceVariant
                              : Colors.transparent,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  IconData _getIconForTab(BaseTab tab) {
    if (tab is HomeTab) return Icons.home;
    if (tab is ConfigTab) return Icons.settings;
    if (tab is DocumentTab) return Icons.description;
    return Icons.tab;
  }
}

/// Extracted tab bar widget to minimize rebuilds
class _TabBar extends StatelessWidget {
  final TabManagerLoaded tabState;

  const _TabBar({required this.tabState});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(bottom: BorderSide(color: Theme.of(context).colorScheme.outlineVariant, width: 1)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 2, offset: const Offset(0, 1))],
      ),
      child: Row(
        children: [
          // Tabs
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (int index = 0; index < tabState.tabs.length; index++)
                    _TabItem(
                      tab: tabState.tabs[index],
                      isActive: tabState.tabs[index].id == tabState.activeTabId,
                      index: index,
                      onReorder: (int oldIndex, int newIndex) {
                        context.read<TabManagerBloc>().add(TabsReordered(oldIndex: oldIndex, newIndex: newIndex));
                      },
                      onTap: () {
                        final BaseTab tab = tabState.tabs[index];
                        // Switch to the tab - the didUpdateWidget in _TabbedViewerContentState
                        // will handle loading the document and restoring state
                        context.read<TabManagerBloc>().add(TabSwitched(tab.id));
                      },
                      onClose: () {
                        final BaseTab tab = tabState.tabs[index];
                        // If closing the active document tab, close the PDF viewer too
                        if (tab.id == tabState.activeTabId && tab is DocumentTab) {
                          final PdfViewerState currentState = context.read<PdfViewerBloc>().state;
                          if (currentState is PdfViewerLoaded && currentState.filePath == tab.filePath) {
                            context.read<PdfViewerBloc>().add(const FileClosed());
                          }
                        }
                        context.read<TabManagerBloc>().add(TabClosed(tab.id));
                      },
                    ),
                ],
              ),
            ),
          ),
          // New tab button
          IconButton(
            icon: const Icon(Icons.add, size: 20),
            tooltip: 'New home tab',
            onPressed: () {
              context.read<TabManagerBloc>().add(const TabOpenRequested());
            },
            padding: const EdgeInsets.all(8),
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
          ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }
}
