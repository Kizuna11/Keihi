// The user's round profile picture (or initial), read from the base64 photo in their profile.
import 'dart:convert';
import 'package:flutter/material.dart';

// The profile photo is a small base64 JPEG in the Firestore profile (Storage needs the paid plan).
String? _lastPhoto;
MemoryImage? _lastPhotoImage;
ImageProvider? photoOf(Map<String, dynamic>? p) {
  final s = p?['photo'];
  if (s is! String || s.isEmpty) return null;
  if (s != _lastPhoto) {
    _lastPhoto = s;
    _lastPhotoImage = MemoryImage(base64Decode(s));
  }
  return _lastPhotoImage;
}

class ProfileAvatar extends StatelessWidget {
  final Map<String, dynamic>? profile;
  final double radius;
  const ProfileAvatar(this.profile, {super.key, this.radius = 20});

  @override
  Widget build(BuildContext context) {
    final photo = photoOf(profile);
    final name = (profile?['name'] ?? '') as String;
    final cs = Theme.of(context).colorScheme;
    return CircleAvatar(
      radius: radius,
      backgroundColor: cs.secondaryContainer,
      foregroundImage: photo,
      child: Text(name.isEmpty ? '?' : name[0].toUpperCase(),
          style: TextStyle(fontSize: radius * 0.8, color: cs.onSecondaryContainer)),
    );
  }
}
