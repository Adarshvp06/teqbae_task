import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:teqbae_task/features/home/model/homescreen_model.dart';
import 'package:teqbae_task/features/home/repository/home_repository.dart';

class HomeScreenViewmodel extends AsyncNotifier<HomeScreenModel> {
  @override
  FutureOr<HomeScreenModel> build() {
    throw UnimplementedError();
  }

  HomeRepository get _repository => ref.read(homeRepositoryProvier);

  Future fetchHomeData() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      return await _repository.getHomeScreenData();
    });
  }
}
