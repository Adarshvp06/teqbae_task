import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:teqbae_task/features/home/model/homescreen_model.dart';

import '../../../core/exception/custom_exception.dart';
import '../../../core/api/api_service.dart';

final homeRepositoryProvier = Provider<HomeRepository>((ref){
  final dio = ref.watch(dioProvider);
  return HomeRepository(dio: dio);
});

class HomeRepository {
  final Dio dio;
  HomeRepository({required this.dio});

  Future<HomeScreenModel> getHomeScreenData() async {
    try {
      final response = await dio.get("");
      return HomeScreenModel.fromJson(response.data);
    } catch (e) {
      throw CustomException.fromError(e);
    }
  }
}
