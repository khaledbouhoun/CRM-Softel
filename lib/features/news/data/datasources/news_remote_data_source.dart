import 'package:dio/dio.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_endpoints.dart';
import '../../../../core/network/api_response.dart';
import '../../../../core/utils/file_access.dart';
import '../models/news_post.dart';

class NewsRemoteDataSource {
  const NewsRemoteDataSource(this._api);

  final ApiClient _api;

  /// Images are at most 5 MB, but the desktop may be on a slow link.
  static const transferTimeout = Duration(minutes: 5);

  Future<Paginated<NewsPost>> fetch({
    String search = '',
    bool? isPublished,
    int page = 1,
    int perPage = 25,
  }) async => ApiResponse.paginated(
    await _api.get(
      ApiEndpoints.news,
      query: {
        'search': search.trim().isEmpty ? null : search.trim(),
        'is_published': isPublished == null ? null : (isPublished ? 1 : 0),
        'page': page,
        'per_page': perPage,
      },
    ),
    NewsPost.fromJson,
  );

  Future<NewsPost> create(NewsPayload payload) async => NewsPost.fromJson(
    ApiResponse.object(await _api.post(ApiEndpoints.news, data: payload.toJson())),
  );

  Future<NewsPost> createWithImage(
    NewsPayload payload,
    PickedFile image, {
    void Function(int sent, int total)? onProgress,
  }) async {
    final form = FormData();
    form.fields.addAll(payload.toFormFields());
    form.files.add(
      MapEntry('image', await MultipartFile.fromFile(image.path, filename: image.name)),
    );
    return NewsPost.fromJson(
      ApiResponse.object(
        await _api.postForm(
          ApiEndpoints.news,
          data: form,
          timeout: transferTimeout,
          onProgress: onProgress,
        ),
      ),
    );
  }

  Future<NewsPost> update(int id, NewsPayload payload) async => NewsPost.fromJson(
    ApiResponse.object(
      await _api.patch(ApiEndpoints.newsPost(id), data: payload.toJson()),
    ),
  );

  Future<NewsPost> setFlags(int id, {bool? isPublished, bool? isPinned}) async =>
      NewsPost.fromJson(
        ApiResponse.object(
          await _api.patch(
            ApiEndpoints.newsPost(id),
            data: {
              'is_published': ?isPublished,
              'is_pinned': ?isPinned,
            },
          ),
        ),
      );

  Future<void> delete(int id) async {
    await _api.delete(ApiEndpoints.newsPost(id));
  }

  Future<NewsPost> uploadImage(
    int id,
    PickedFile image, {
    void Function(int sent, int total)? onProgress,
  }) async {
    final form = FormData();
    form.files.add(
      MapEntry('image', await MultipartFile.fromFile(image.path, filename: image.name)),
    );
    return NewsPost.fromJson(
      ApiResponse.object(
        await _api.postForm(
          ApiEndpoints.newsPostImage(id),
          data: form,
          timeout: transferTimeout,
          onProgress: onProgress,
        ),
      ),
    );
  }

  Future<NewsPost> removeImage(int id) async => NewsPost.fromJson(
    ApiResponse.object(await _api.delete(ApiEndpoints.newsPostImage(id))),
  );
}
