import 'package:calibre_web_companion/features/book_view/bloc/book_view_bloc.dart';
import 'package:calibre_web_companion/features/book_view/bloc/book_view_event.dart';
import 'package:calibre_web_companion/features/book_view/bloc/book_view_state.dart';
import 'package:calibre_web_companion/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class BookViewModeSelector extends StatelessWidget {
  const BookViewModeSelector({super.key});

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context)!;
    return BlocBuilder<BookViewBloc, BookViewState>(
      buildWhen:
          (previous, current) =>
              previous.isListView != current.isListView ||
              previous.showCoverDetails != current.showCoverDetails ||
              previous.columnCount != current.columnCount,
      builder: (context, state) {
        final scheme = Theme.of(context).colorScheme;
        return PopupMenuButton<String>(
          icon: Icon(
            state.isListView
                ? Icons.view_list_rounded
                : Icons.grid_view_rounded,
          ),
          tooltip: localizations.appearance,
          onSelected: (String value) {
            if (value == 'toggle') {
              context.read<BookViewBloc>().add(SetViewMode(!state.isListView));
            } else if (value == 'details') {
              context.read<BookViewBloc>().add(
                SetShowCoverDetails(!state.showCoverDetails),
              );
            } else if (value.startsWith('columns:')) {
              final count = int.parse(value.substring('columns:'.length));
              context.read<BookViewBloc>().add(ChangeColumnCount(count));
            }
          },
          itemBuilder: (context) {
            final items = <PopupMenuEntry<String>>[
              PopupMenuItem(
                value: 'toggle',
                child: Row(
                  children: [
                    Icon(
                      state.isListView
                          ? Icons.grid_view_rounded
                          : Icons.view_list_rounded,
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      state.isListView
                          ? localizations.columns
                          : localizations.listView,
                    ),
                  ],
                ),
              ),
              const PopupMenuDivider(),
            ];

            if (defaultTargetPlatform == TargetPlatform.android) {
              items.add(
                PopupMenuItem<String>(
                  enabled: false,
                  child: Text(localizations.columns),
                ),
              );

              for (int count = 1; count <= 5; count++) {
                items.add(
                  CheckedPopupMenuItem<String>(
                    value: 'columns:$count',
                    checked: !state.isListView && state.columnCount == count,
                    enabled: !state.isListView,
                    child: Text('$count'),
                  ),
                );
              }

              items.add(const PopupMenuDivider());
            }

            items.add(
              CheckedPopupMenuItem(
                value: 'details',
                checked: state.showCoverDetails,
                enabled: !state.isListView,
                child: Text(localizations.showBookDetailsOnCovers),
              ),
            );

            return items;
          },
        );
      },
    );
  }
}
