import '../../../../core/network/api_response.dart';
import '../../../../core/utils/file_access.dart';
import '../../domain/news_repository.dart';
import '../datasources/news_remote_data_source.dart';
import '../models/news_post.dart';

class NewsRepositoryImpl implements NewsRepository {
  const NewsRepositoryImpl(this._remote);

  final NewsRemoteDataSource _remote;

  @override
  Future<Paginated<NewsPost>> getPosts({
    String search = '',
    bool? isPublished,
    int page = 1,
    int perPage = 25,
  }) => _remote.fetch(search: search, isPublished: isPublished, page: page, perPage: perPage);

  @override
  Future<NewsPost> create(
    NewsPayload payload, {
    PickedFile? image,
    void Function(int sent, int total)? onProgress,
  }) => image == null
      ? _remote.create(payload)
      : _remote.createWithImage(payload, image, onProgress: onProgress);

  @override
  Future<NewsPost> update(int id, NewsPayload payload) => _remote.update(id, payload);

  @override
  Future<NewsPost> setFlags(int id, {bool? isPublished, bool? isPinned}) =>
      _remote.setFlags(id, isPublished: isPublished, isPinned: isPinned);

  @override
  Future<void> delete(int id) => _remote.delete(id);

  @override
  Future<NewsPost> uploadImage(
    int id,
    PickedFile image, {
    void Function(int sent, int total)? onProgress,
  }) => _remote.uploadImage(id, image, onProgress: onProgress);

  @override
  Future<NewsPost> removeImage(int id) => _remote.removeImage(id);
}
