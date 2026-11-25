import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../../../app/l10n/l10n.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../../../core/network/api_response.dart';
import '../../../../core/state/action_result.dart';
import '../../../../core/state/load_state.dart';
import '../../../../core/utils/file_access.dart';
import '../../data/models/news_post.dart';
import '../../domain/news_repository.dart';

/// News list: search, publication filter and the quick actions of each row.
class NewsController extends GetxController {
  NewsController({required NewsRepository repository}) : _repository = repository;

  final NewsRepository _repository;

  final page = Rx<Paginated<NewsPost>>(const Paginated.empty());
  final state = LoadState();
  final search = ''.obs;

  /// null = all, true = published only, false = drafts only.
  final published = RxnBool();
  final busyIds = <int>{}.obs;
  int _pageNumber = 1;

  List<NewsPost> get posts => page.value.items;

  @override
  void onInit() {
    super.onInit();
    load();
  }

  Future<void> load() => state.run(() async {
    page.value = await _repository.getPosts(
      search: search.value,
      isPublished: published.value,
      page: _pageNumber,
    );
  });

  Future<void> setSearch(String query) {
    if (query.trim() == search.value.trim()) return Future.value();
    search.value = query;
    _pageNumber = 1;
    return load();
  }

  Future<void> setPublishedFilter(bool? value) {
    published.value = value;
    _pageNumber = 1;
    return load();
  }

  Future<void> goToPage(int value) {
    _pageNumber = value;
    return load();
  }

  Future<ActionResult<NewsPost>> setPublished(NewsPost post, bool value) =>
      _mutate(post.id, () => _repository.setFlags(post.id, isPublished: value));

  Future<ActionResult<NewsPost>> setPinned(NewsPost post, bool value) =>
      _mutate(post.id, () => _repository.setFlags(post.id, isPinned: value));

  Future<ActionResult<void>> delete(NewsPost post) =>
      _mutate<void>(post.id, () => _repository.delete(post.id));

  Future<ActionResult<T>> _mutate<T>(int id, Future<T> Function() task) async {
    busyIds.add(id);
    try {
      final result = await ActionResult.guard<T>(task);
      if (result.isSuccess) await load();
      return result;
    } finally {
      busyIds.remove(id);
    }
  }
}

/// Create / edit form of one post.
class NewsFormController extends GetxController {
  NewsFormController({required NewsRepository repository, this.existing})
    : _repository = repository {
    final post = existing;
    if (post != null) {
      title.text = post.title;
      content.text = post.content;
      badgeText.text = post.badgeText ?? '';
      badgeColor.value = post.badgeColor;
      actionUrl.text = post.actionUrl ?? '';
      actionButtonText.text = post.actionButtonText ?? '';
      eventTime.text = post.eventTime ?? '';
      isPinned.value = post.isPinned;
      isPublished.value = post.isPublished;
    }
  }

  static const imageExtensions = ['jpg', 'jpeg', 'png', 'webp', 'gif'];

  final NewsRepository _repository;
  final NewsPost? existing;

  bool get isEdit => existing != null;

  final formKey = GlobalKey<FormState>();
  final title = TextEditingController();
  final content = TextEditingController();
  final badgeText = TextEditingController();
  final actionUrl = TextEditingController();
  final actionButtonText = TextEditingController();
  final eventTime = TextEditingController();

  /// Preset name, `#hex`, or null (no colour: the website uses its default).
  final badgeColor = RxnString();
  final isPinned = false.obs;
  final isPublished = true.obs;

  /// Image chosen in this session (not yet uploaded).
  final newImage = Rxn<PickedFile>();

  /// The existing image is to be removed on save.
  final removeExistingImage = false.obs;

  final isSubmitting = false.obs;
  final progress = RxnDouble();
  final errorMessage = RxnString();
  final serverErrors = <String, String>{}.obs;

  /// Existing image URL still shown after the pending changes.
  String? get currentImageUrl =>
      removeExistingImage.value ? null : existing?.imageUrl;

  bool get hasImage => newImage.value != null || (currentImageUrl ?? '').isNotEmpty;

  /// Quick badge: fills the label and suggests a colour when none is chosen yet.
  void applyBadgeSuggestion(String label, String color) {
    badgeText.text = label;
    badgeColor.value = color;
  }

  Future<void> pickImage() async {
    final picked = await FileAccess.pick(extensions: imageExtensions, multiple: false);
    if (picked.isEmpty) return;
    newImage.value = picked.first;
    removeExistingImage.value = false;
  }

  void clearImage() {
    if (newImage.value != null) {
      newImage.value = null;
    } else if ((existing?.imageUrl ?? '').isNotEmpty) {
      removeExistingImage.value = true;
    }
  }

  String? validateTitle(String? v) {
    final text = v?.trim() ?? '';
    if (text.isEmpty) return serverErrors['title'] ?? tr.newsTitleRequired;
    if (text.length > 200) return tr.wfTooLong(200);
    return serverErrors['title'];
  }

  String? validateContent(String? v) {
    final text = v?.trim() ?? '';
    if (text.isEmpty) return serverErrors['content'] ?? tr.newsContentRequired;
    if (text.length > 50000) return tr.wfTooLong(50000);
    return serverErrors['content'];
  }

  String? validateBadge(String? v) {
    if ((v?.trim().length ?? 0) > 50) return tr.wfTooLong(50);
    return serverErrors['badge_text'];
  }

  String? validateEventTime(String? v) {
    if ((v?.trim().length ?? 0) > 150) return tr.wfTooLong(150);
    return serverErrors['event_time'];
  }

  String? validateUrl(String? v) {
    final text = v?.trim() ?? '';
    if (text.isEmpty) return serverErrors['action_url'];
    final uri = Uri.tryParse(text);
    final ok =
        uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
    return ok ? serverErrors['action_url'] : tr.wfUrlInvalid;
  }

  String? validateButtonText(String? v) {
    final text = v?.trim() ?? '';
    if (text.length > 100) return tr.wfTooLong(100);
    if (text.isNotEmpty && actionUrl.text.trim().isEmpty) return tr.newsButtonNeedsUrl;
    return serverErrors['action_button_text'];
  }

  bool get isValid =>
      validateTitle(title.text) == null &&
      validateContent(content.text) == null &&
      validateBadge(badgeText.text) == null &&
      validateEventTime(eventTime.text) == null &&
      validateUrl(actionUrl.text) == null &&
      validateButtonText(actionButtonText.text) == null;

  NewsPayload buildPayload() => NewsPayload(
    title: title.text,
    content: content.text,
    badgeText: badgeText.text,
    badgeColor: badgeColor.value,
    actionUrl: actionUrl.text,
    actionButtonText: actionButtonText.text,
    eventTime: eventTime.text,
    isPinned: isPinned.value,
    isPublished: isPublished.value,
  );

  void _onProgress(int sent, int total) {
    if (total > 0) progress.value = sent / total;
  }

  Future<NewsPost?> submit() async {
    if (isSubmitting.value) return null;
    serverErrors.clear();
    errorMessage.value = null;
    final formValid = formKey.currentState?.validate() ?? true;
    if (!formValid || !isValid) {
      errorMessage.value = tr.validFixFields;
      return null;
    }
    isSubmitting.value = true;
    progress.value = null;
    try {
      final payload = buildPayload();
      final current = existing;
      if (current == null) {
        return await _repository.create(
          payload,
          image: newImage.value,
          onProgress: _onProgress,
        );
      }
      var saved = await _repository.update(current.id, payload);
      final picked = newImage.value;
      if (picked != null) {
        saved = await _repository.uploadImage(current.id, picked, onProgress: _onProgress);
      } else if (removeExistingImage.value) {
        saved = await _repository.removeImage(current.id);
      }
      return saved;
    } on ValidationException catch (e) {
      e.fieldErrors.forEach((k, m) {
        if (m.isNotEmpty) serverErrors[k.split('.').first] = m.first;
      });
      errorMessage.value = e.describeFor(const {
        'title',
        'content',
        'badge_text',
        'badge_color',
        'action_url',
        'action_button_text',
        'event_time',
      });
      formKey.currentState?.validate();
      return null;
    } catch (e) {
      errorMessage.value = ApiException.from(e).message;
      return null;
    } finally {
      isSubmitting.value = false;
      progress.value = null;
    }
  }

  @override
  void onClose() {
    title.dispose();
    content.dispose();
    badgeText.dispose();
    actionUrl.dispose();
    actionButtonText.dispose();
    eventTime.dispose();
    super.onClose();
  }
}
