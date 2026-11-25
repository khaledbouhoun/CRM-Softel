import 'dart:io';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../../app/l10n/l10n.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/form_widgets.dart';
import '../../data/models/news_post.dart';
import '../controllers/news_controllers.dart';

/// Create / edit a news post. Resolves with the saved post or null.
Future<NewsPost?> showNewsFormDialog({NewsPost? post}) =>
    showControllerDialog<NewsFormController, NewsPost>(
      controller: NewsFormController(repository: Get.find(), existing: post),
      builder: (c) => _NewsFormDialog(c: c),
    );

String newsColorLabel(String preset) => switch (preset) {
  NewsBadgeColor.success => tr.newsColorSuccess,
  NewsBadgeColor.warning => tr.newsColorWarning,
  NewsBadgeColor.danger => tr.newsColorDanger,
  NewsBadgeColor.info => tr.newsColorInfo,
  NewsBadgeColor.neutral => tr.newsColorNeutral,
  _ => tr.newsColorPrimary,
};

class _NewsFormDialog extends StatelessWidget {
  const _NewsFormDialog({required this.c});

  final NewsFormController c;

  Future<void> _submit() async {
    final saved = await c.submit();
    if (saved != null) Get.back(result: saved);
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final busy = c.isSubmitting.value;
      return FormDialog(
        title: c.isEdit ? tr.newsEdit : tr.newsNew,
        icon: HugeIcons.strokeRoundedMegaphone01,
        width: 700,
        busy: busy,
        errorMessage: c.errorMessage.value,
        onSubmit: _submit,
        onCancel: () => Get.back(),
        child: Form(
          key: c.formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: c.title,
                enabled: !busy,
                decoration: InputDecoration(labelText: tr.newsFieldTitle),
                validator: c.validateTitle,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: c.content,
                enabled: !busy,
                minLines: 6,
                maxLines: 14,
                decoration: InputDecoration(
                  labelText: tr.newsFieldContent,
                  helperText: tr.newsContentHint,
                  alignLabelWithHint: true,
                ),
                validator: c.validateContent,
              ),
              const SizedBox(height: 18),
              FormSectionLabel(tr.newsBadgeSection),
              TextFormField(
                controller: c.badgeText,
                enabled: !busy,
                decoration: InputDecoration(labelText: tr.newsBadgeText),
                validator: c.validateBadge,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final s in _suggestions)
                    ActionChip(
                      label: Text(s.$1),
                      onPressed: busy ? null : () => c.applyBadgeSuggestion(s.$1, s.$2),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              _ColorPresets(c: c),
              if (NewsBadgeColor.isHex(c.badgeColor.value)) ...[
                const SizedBox(height: 10),
                ColorPickerField(
                  label: tr.newsColorCustom,
                  value: c.badgeColor.value!,
                  onChanged: (hex) => c.badgeColor.value = hex,
                ),
              ],
              const SizedBox(height: 18),
              FormSectionLabel(tr.newsImage),
              _ImagePicker(c: c),
              const SizedBox(height: 18),
              FormSectionLabel(tr.newsActionSection),
              FormRow(
                children: [
                  TextFormField(
                    controller: c.actionUrl,
                    enabled: !busy,
                    keyboardType: TextInputType.url,
                    decoration: InputDecoration(
                      labelText: tr.newsActionUrl,
                      prefixIcon: const Padding(
                        padding: EdgeInsets.all(8),
                        child: HugeIcon(icon: HugeIcons.strokeRoundedLink01, size: 18),
                      ),
                    ),
                    validator: c.validateUrl,
                  ),
                  TextFormField(
                    controller: c.actionButtonText,
                    enabled: !busy,
                    decoration: InputDecoration(labelText: tr.newsActionButtonText),
                    validator: c.validateButtonText,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: c.eventTime,
                enabled: !busy,
                decoration: InputDecoration(
                  labelText: tr.newsEventTime,
                  helperText: tr.newsEventTimeHint,
                  prefixIcon: const Padding(
                    padding: EdgeInsets.all(8),
                    child: HugeIcon(icon: HugeIcons.strokeRoundedClock01, size: 18),
                  ),
                ),
                validator: c.validateEventTime,
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(tr.newsPinned),
                subtitle: Text(tr.newsPinnedHint),
                value: c.isPinned.value,
                onChanged: busy ? null : (v) => c.isPinned.value = v,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(tr.newsPublished),
                subtitle: Text(tr.newsPublishedHint),
                value: c.isPublished.value,
                onChanged: busy ? null : (v) => c.isPublished.value = v,
              ),
              if (busy && c.newImage.value != null) ...[
                const SizedBox(height: 8),
                Text(tr.newsUploading),
                const SizedBox(height: 6),
                LinearProgressIndicator(value: c.progress.value),
              ],
            ],
          ),
        ),
      );
    });
  }

  /// Quick badge labels and the colour that usually goes with each.
  List<(String, String)> get _suggestions => [
    (tr.newsBadgeAlert, NewsBadgeColor.warning),
    (tr.newsBadgeMilestone, NewsBadgeColor.success),
    (tr.newsBadgeSurvey, NewsBadgeColor.info),
    (tr.newsBadgeUpdate, NewsBadgeColor.primary),
  ];
}

/// "None", the presets, and "Custom" (which reveals the palette).
class _ColorPresets extends StatelessWidget {
  const _ColorPresets({required this.c});

  final NewsFormController c;

  @override
  Widget build(BuildContext context) => Obx(() => _buildChips(context));

  Widget _buildChips(BuildContext context) {
    final busy = c.isSubmitting.value;
    final current = c.badgeColor.value;
    Widget dot(Color? color) => Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(
        color: color ?? Colors.transparent,
        shape: BoxShape.circle,
        border: Border.all(color: context.colors.outline),
      ),
    );

    return Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(tr.newsBadgeColor, style: context.text.bodySmall),
        ChoiceChip(
          label: Text(tr.newsColorNone),
          selected: current == null,
          onSelected: busy ? null : (_) => c.badgeColor.value = null,
        ),
        for (final preset in NewsBadgeColor.presets)
          ChoiceChip(
            avatar: dot(NewsBadgeColor.resolve(preset)),
            label: Text(newsColorLabel(preset)),
            selected: current == preset,
            onSelected: busy ? null : (_) => c.badgeColor.value = preset,
          ),
        ChoiceChip(
          label: Text(tr.newsColorCustom),
          selected: NewsBadgeColor.isHex(current),
          onSelected: busy
              ? null
              : (_) {
                  if (!NewsBadgeColor.isHex(current)) c.badgeColor.value = ColorPickerField.palette.first;
                },
        ),
      ],
    );
  }
}

class _ImagePicker extends StatelessWidget {
  const _ImagePicker({required this.c});

  final NewsFormController c;

  @override
  Widget build(BuildContext context) => Obx(() => _buildRow(context));

  Widget _buildRow(BuildContext context) {
    final busy = c.isSubmitting.value;
    final picked = c.newImage.value;
    final url = c.currentImageUrl;

    Widget? preview;
    if (picked != null) {
      preview = Image.file(File(picked.path), height: 72, width: 128, fit: BoxFit.cover);
    } else if (url != null && url.isNotEmpty) {
      preview = Image.network(
        url,
        height: 72,
        width: 128,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => const SizedBox(
          height: 72,
          width: 128,
          child: Center(child: HugeIcon(icon: HugeIcons.strokeRoundedFile01)),
        ),
      );
    }

    return Row(
      children: [
        if (preview != null) ...[
          ClipRRect(borderRadius: BorderRadius.circular(8), child: preview),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Text(
            picked != null
                ? '${picked.name} · ${Formatters.fileSize(picked.size)}'
                : tr.newsImageHint,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 8),
        OutlinedButton.icon(
          onPressed: busy ? null : c.pickImage,
          icon: const HugeIcon(icon: HugeIcons.strokeRoundedAttachment, size: 18),
          label: Text(tr.newsPickImage),
        ),
        if (c.hasImage)
          IconButton(
            tooltip: tr.newsRemoveImage,
            onPressed: busy ? null : c.clearImage,
            icon: const HugeIcon(icon: HugeIcons.strokeRoundedDelete02),
          ),
      ],
    );
  }
}
