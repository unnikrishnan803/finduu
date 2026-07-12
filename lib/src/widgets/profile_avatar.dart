import 'dart:convert';
import 'dart:typed_data';

import 'package:findu/src/models/findu_profile.dart';
import 'package:flutter/material.dart';

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({required this.profile, this.radius = 52, super.key});

  final FindUProfile profile;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final image = _profileImageProvider(profile.photoUrl);

    return CircleAvatar(
      radius: radius,
      backgroundColor: Theme.of(context).colorScheme.primary,
      backgroundImage: image,
      child: image == null
          ? Text(
              profile.initials,
              style: TextStyle(
                color: Colors.white,
                fontSize: radius * 0.42,
                fontWeight: FontWeight.w900,
                letterSpacing: 0,
              ),
            )
          : null,
    );
  }

  ImageProvider? _profileImageProvider(String? value) {
    if (value == null || value.isEmpty) {
      return null;
    }
    if (value.startsWith('data:image')) {
      final commaIndex = value.indexOf(',');
      if (commaIndex == -1) {
        return null;
      }
      final bytes = base64Decode(value.substring(commaIndex + 1));
      return MemoryImage(Uint8List.fromList(bytes));
    }
    return NetworkImage(value);
  }
}
