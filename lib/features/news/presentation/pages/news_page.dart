import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../../app/l10n/l10n.dart';
import '../../../../app/routes/app_routes.dart';
import '../../../../app/shell/app_shell.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_feedback.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/crm_data_table.dart';
import '../../../../core/widgets/filter_widgets.dart';
import '../../../../core/widgets/layout_widgets.dart';
import '../../../../core/widgets/pagination_bar.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../core/widgets/workflow_widgets.dart';
import '../../data/models/news_post.dart';
import '../controllers/news_controllers.dart';
import '../dialogs/news_form_dialog.dart';

/// Staff management of the website news / announcements.
class NewsPage extends GetView<NewsController> {
  const NewsPage({super.key});

  Future<void> _edit([NewsPost? post]) async {
    final saved = await showNewsFormDialog(post: post);
    if (saved == null) return;
    AppFeedback.success(tr.newsSaved);
    await controller.load();
  }

  Future<void> _delete(NewsPost post) async {
    final ok = await showConfirmDialog(
      title: tr.newsDeleteTitle,
      message: tr.newsDeleteBody,
      destructive: true,
    );
    if (!ok) return;
    final result = await controller.delete(post);
    result.isSuccess
        ? AppFeedback.success(tr.newsDeleted)
        : AppFeedback.error(result.error!.message);
  }

  Future<void> _setPublished(NewsPost post, bool value) async {
    final result = await controller.setPublished(post, value);
    result.isSuccess
        ? AppFeedback.success(value ? tr.newsPublishedToast : tr.newsUnpublishedToast)
        : AppFeedback.error(result.error!.message);
  }

  Future<void> _setPinned(NewsPost post) async {
    final result = await controller.setPinned(post, !post.isPinned);
    if (!result.isSuccess) AppFeedback.error(result.error!.message);
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
      route: Routes.news,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageHeader(
            title: tr.navNews,
            subtitle: tr.newsSubtitle,
            actions: [
              FilledButton.icon(
                onPressed: _edit,
                icon: const HugeIcon(icon: HugeIcons.strokeRoundedAdd01, size: 18),
                label: Text(tr.newsNew),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Obx(
              () => Wrap(
                spacing: 12,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SearchField(
                    initialValue: controller.search.value,
                    hint: tr.newsSearchHint,
                    onChanged: controller.setSearch,
                  ),
                  FilterDropdown<bool>(
                    label: tr.colStatus,
                    width: 200,
                    allLabel: tr.newsAllStatuses,
                    value: controller.published.value,
                    items: const [true, false],
                    itemLabel: (v) => v ? tr.newsPublished : tr.newsDraft,
                    onChanged: controller.setPublishedFilter,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(28, 0, 28, 24),
              child: Card(
                clipBehavior: Clip.antiAlias,
                child: Obx(() {
                  final page = controller.page.value;
                  final rows = controller.posts;
                  return Column(
                    children: [
                      RefreshingBar(visible: controller.state.isLoading && rows.isNotEmpty),
                      Expanded(
                        child: LoadStateView(
                          state: controller.state,
                          isEmpty: rows.isEmpty,
                          onRetry: controller.load,
                          empty: EmptyView(
                            icon: HugeIcons.strokeRoundedMegaphone01,
                            title: tr.newsNoPosts,
                            message: tr.newsNoPostsHint,
                          ),
                          builder: (_) => CrmDataTable<NewsPost>(
                            rows: rows,
                            rowHeight: 64,
                            onRowTap: _edit,
                            columns: [
                              CrmColumn(
                                label: tr.newsFieldTitle,
                                flex: 4,
                                cell: (p) => Row(
                                  children: [
                                    if (p.isPinned)
                                      Padding(
                                        padding: const EdgeInsetsDirectional.only(end: 6),
                                        child: Icon(
                                          Icons.push_pin,
                                          size: 16,
                                          color: context.crm.warning,
                                        ),
                                      ),
                                    Expanded(
                                      child: CellText(
                                        p.title,
                                        bold: true,
                                        secondary: (p.eventTime ?? '').isNotEmpty ? p.eventTime : null,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              CrmColumn(
                                label: tr.newsBadgeText,
                                flex: 2,
                                cell: (p) => p.hasBadge
                                    ? StatusBadge(
                                        label: p.badgeText!,
                                        color: NewsBadgeColor.resolve(p.badgeColor) ?? context.colors.primary,
                                      )
                                    : const SizedBox.shrink(),
                              ),
                              CrmColumn(
                                label: tr.newsDateColumn,
                                width: 150,
                                cell: (p) => CellText(Formatters.dateTime(p.publishedAt ?? p.createdAt)),
                              ),
                              CrmColumn(
                                label: tr.colStatus,
                                width: 150,
                                cell: (p) => Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Switch(
                                      value: p.isPublished,
                                      onChanged: controller.busyIds.contains(p.id)
                                          ? null
                                          : (v) => _setPublished(p, v),
                                    ),
                                    const SizedBox(width: 4),
                                    Flexible(
                                      child: Text(
                                        p.isPublished ? tr.newsPublished : tr.newsDraft,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              CrmColumn(
                                label: '',
                                width: 150,
                                cell: (p) {
                                  final busy = controller.busyIds.contains(p.id);
                                  return Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        tooltip: p.isPinned ? tr.newsUnpin : tr.newsPin,
                                        icon: Icon(
                                          p.isPinned ? Icons.push_pin : Icons.push_pin_outlined,
                                          size: 20,
                                        ),
                                        onPressed: busy ? null : () => _setPinned(p),
                                      ),
                                      IconButton(
                                        tooltip: tr.actionEdit,
                                        icon: const HugeIcon(icon: HugeIcons.strokeRoundedEdit02, size: 20),
                                        onPressed: busy ? null : () => _edit(p),
                                      ),
                                      IconButton(
                                        tooltip: tr.actionDelete,
                                        icon: const HugeIcon(icon: HugeIcons.strokeRoundedDelete02, size: 20),
                                        onPressed: busy ? null : () => _delete(p),
                                      ),
                                    ],
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (rows.isNotEmpty)
                        PaginationBar(page: page, onPageChanged: controller.goToPage),
                    ],
                  );
                }),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
