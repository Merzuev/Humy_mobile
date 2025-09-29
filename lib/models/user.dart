class AppUser {
  final String id;
  final String? email;
  final String? phone;
  final String? nickname;
  final String? avatarUrl;
  final String? language;
  final String? country;
  final String? city;

  AppUser({
    required this.id,
    this.email,
    this.phone,
    this.nickname,
    this.avatarUrl,
    this.language,
    this.country,
    this.city,
  });

  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      id: '${json['id']}',
      email: json['email'] as String?,
      phone: json['phone'] as String?,
      nickname: json['nickname'] as String?,
      avatarUrl: json['avatar'] as String? ?? json['avatar_url'] as String?,
      language: json['language'] as String? ?? json['interface_language'] as String?,
      country: json['country'] as String?,
      city: json['city'] as String?,
    );
  }
}
