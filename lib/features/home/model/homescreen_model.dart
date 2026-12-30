class HomeScreenModel {

  String? title;
  int? id;
  

  HomeScreenModel({this.title, this.id});

  factory HomeScreenModel.fromJson(Map<String, dynamic> json) {
    return HomeScreenModel(
      title: json['title'],
      id: json['id'],
    );
  }
}