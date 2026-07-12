class FindUProfile {
  const FindUProfile({
    required this.id,
    required this.name,
    required this.nickname,
    required this.bio,
    required this.organization,
    required this.role,
    required this.skills,
    required this.socialLinks,
    this.photoUrl,
  });

  final String id;
  final String name;
  final String nickname;
  final String bio;
  final String organization;
  final String role;
  final List<String> skills;
  final List<SocialLink> socialLinks;
  final String? photoUrl;

  factory FindUProfile.fromJson(Map<String, dynamic> json) {
    return FindUProfile(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Unknown Profile',
      nickname: json['nickname']?.toString() ?? '',
      bio: json['bio']?.toString() ?? '',
      organization:
          json['organization']?.toString() ??
          json['college_company']?.toString() ??
          '',
      role: json['role']?.toString() ?? '',
      skills: _readStringList(json['skills']),
      socialLinks: _readSocialLinks(
        json['socialLinks'] ?? json['social_links'],
      ),
      photoUrl: _readPhotoUrl(json['profileImage'] ?? json['profile_photo']),
    );
  }

  String get initials {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty);
    final value = parts.take(2).map((part) => part[0].toUpperCase()).join();
    return value.isEmpty ? 'FU' : value;
  }

  static FindUProfile sample() {
    return const FindUProfile(
      id: 'profile_admin_sample',
      name: 'Admin Added User',
      nickname: 'FindU Member',
      bio:
          'This neutral sample stands in for a profile added from the admin panel.',
      organization: 'Added from Admin Panel',
      role: 'Public Profile',
      skills: ['Admin managed', 'Face scan', 'Public profile'],
      socialLinks: [SocialLink(label: 'Website', url: 'example.com')],
    );
  }

  static List<String> _readStringList(Object? value) {
    if (value is List) {
      return value.map((item) => item.toString()).toList();
    }
    return const [];
  }

  static List<SocialLink> _readSocialLinks(Object? value) {
    if (value is! List) {
      return const [];
    }
    return value
        .map((item) {
          if (item is Map) {
            return SocialLink(
              label: item['label']?.toString() ?? 'Link',
              url: item['url']?.toString() ?? '',
            );
          }
          return SocialLink(label: 'Link', url: item.toString());
        })
        .where((link) => link.url.isNotEmpty)
        .toList();
  }

  static String? _readPhotoUrl(Object? value) {
    if (value == null) {
      return null;
    }
    final text = value.toString();
    return text.isEmpty ? null : text;
  }
}

class SocialLink {
  const SocialLink({required this.label, required this.url});

  final String label;
  final String url;
}
