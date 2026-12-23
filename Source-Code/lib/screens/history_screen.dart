import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../state/app_controller.dart';

class HistoryScreen extends StatefulWidget {
  final AppController controller;

  const HistoryScreen({super.key, required this.controller});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _searchCtrl = TextEditingController();
  String _sort = 'created_at';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final query = _searchCtrl.text.trim().toLowerCase();

    final items = c.history.where((s) {
      if (query.isEmpty) return true;
      return '${s.displayUrl} ${s.pageTitle ?? ''}'
          .toLowerCase()
          .contains(query);
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    hintText: 'Filter scan history...',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              PopupMenuButton<String>(
                tooltip: 'Sort history',
                initialValue: _sort,
                icon: const Icon(Icons.sort_rounded),
                onSelected: (value) {
                  setState(() => _sort = value);
                  c.refreshHistory(sort: value);
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'created_at',
                    child: Text('Newest first'),
                  ),
                  PopupMenuItem(
                    value: 'score_overall',
                    child: Text('By score'),
                  ),
                  PopupMenuItem(
                    value: 'total_violations',
                    child: Text('By violations'),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (c.historyError != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              c.historyError!,
              style: TextStyle(
                fontSize: 12,
                color: AppColors.severityColor('moderate', dark: dark),
              ),
            ),
          ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => c.refreshHistory(sort: _sort),
            child: items.isEmpty
                ? ListView(
                    padding: const EdgeInsets.all(24),
                    children: [
                      const SizedBox(height: 60),
                      Icon(
                        Icons.history_rounded,
                        size: 52,
                        color: dark
                            ? AppColors.darkMutedText
                            : AppColors.lightMutedText,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'No scan history found',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Completed scans stored in the FastAPI SQLite database will appear here.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final scan = items[index];
                      final scoreCol =
                          AppColors.scoreColor(scan.scoreOverall, dark: dark);
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: scoreCol.withValues(alpha: 0.16),
                            child: Text(
                              scan.scoreOverall == null
                                  ? '—'
                                  : '${scan.scoreOverall}',
                              style: TextStyle(
                                color: scoreCol,
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          title: Text(
                            scan.pageTitle?.isNotEmpty == true
                                ? scan.pageTitle!
                                : scan.displayUrl,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '${scan.displayUrl}\n'
                            '${scan.totalViolations} violations · ${scan.criticalCount} critical · '
                            '${scan.createdAt.toLocal().toString().substring(0, 16)}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11.5),
                          ),
                          isThreeLine: true,
                          trailing: IconButton(
                            tooltip: 'Delete scan',
                            icon: const Icon(Icons.delete_outline_rounded),
                            onPressed: () async {
                              final ok = await c.deleteScan(scan.id);
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    ok
                                        ? 'Scan deleted.'
                                        : 'Could not delete scan from backend.',
                                  ),
                                ),
                              );
                            },
                          ),
                          onTap: () => c.openScanById(scan.id),
                        ),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }
}
