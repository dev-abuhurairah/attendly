import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:attendly/core/utils/motion.dart';
import 'package:attendly/features/reports/ui/reports_tab.dart';
import 'package:attendly/features/section/logic/section_providers.dart';
import 'package:attendly/features/section/ui/students_tab.dart';
import 'package:attendly/features/section/ui/subjects_tab.dart';

class SectionScreen extends ConsumerStatefulWidget {
  const SectionScreen({
    super.key,
    required this.sectionId,
    required this.initialName,
    required this.semesterName,
  });

  final int sectionId;
  final String initialName;
  final String semesterName;

  @override
  ConsumerState<SectionScreen> createState() => _SectionScreenState();
}

class _SectionScreenState extends ConsumerState<SectionScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final section = ref.watch(sectionStreamProvider(widget.sectionId)).value;
    final title = section?.name ?? widget.initialName;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 8,
        title: Row(
          children: [
            Hero(
              tag: 'section_badge_${widget.sectionId}',
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Text(
                  title.isNotEmpty
                      ? title.substring(0, title.length >= 2 ? 2 : 1).toUpperCase()
                      : 'S',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Hero(
                    tag: 'section_title_${widget.sectionId}',
                    child: Material(
                      color: Colors.transparent,
                      child: Text(
                        title,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  if (widget.semesterName.isNotEmpty)
                    Text(
                      widget.semesterName,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(52),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Container(
              height: 44,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest
                    .withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(14),
              ),
              child: TabBar(
                controller: _tabController,
                dividerColor: Colors.transparent,
                indicatorSize: TabBarIndicatorSize.tab,
                splashBorderRadius: BorderRadius.circular(10),
                indicator: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: theme.colorScheme.outline.withValues(alpha: 0.6),
                  ),
                ),
                labelColor: theme.colorScheme.onSurface,
                unselectedLabelColor: theme.colorScheme.onSurfaceVariant,
                labelStyle: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
                tabs: const [
                  Tab(text: 'Subjects'),
                  Tab(text: 'Students'),
                  Tab(text: 'Reports'),
                ],
              ),
            ),
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        physics: AppMotion.reduceMotion(context)
            ? const NeverScrollableScrollPhysics()
            : const BouncingScrollPhysics(),
        children: [
          SubjectsTab(sectionId: widget.sectionId),
          StudentsTab(sectionId: widget.sectionId),
          ReportsTab(sectionId: widget.sectionId),
        ],
      ),
    );
  }
}
