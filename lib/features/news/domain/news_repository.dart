import '../../../core/network/api_response.dart';
import '../../../core/utils/file_access.dart';
import '../data/models/news_post.dart';

/// News / announcements published from the CRM to the website.
abstract interface class NewsRepository {
  Future<Paginated<NewsPost>> getPosts({
    String search = '',
    bool? isPublished,
    int page = 1,
    int perPage = 25,
  });

  /// Creates a post; the optional [image] is sent in the same multipart request.
  Future<NewsPost> create(
    NewsPayload payload, {
    PickedFile? image,
    void Function(int sent, int total)? onProgress,
  });

  Future<NewsPost> update(int id, NewsPayload payload);

  /// Quick toggles from the list (publish / unpublish, pin / unpin).
  Future<NewsPost> setFlags(int id, {bool? isPublished, bool? isPinned});

  Future<void> delete(int id);

  Future<NewsPost> uploadImage(
    int id,
    PickedFile image, {
    void Function(int sent, int total)? onProgress,
  });

  Future<NewsPost> removeImage(int id);
}
