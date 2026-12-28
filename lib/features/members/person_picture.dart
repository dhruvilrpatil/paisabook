import 'package:material_ui/material_ui.dart';

import '../../domain/person.dart';
import '../../ui/engraving.dart';

/// The picture somebody chose, or the rosette of their ID.
class PersonPicture extends StatelessWidget {
  const PersonPicture(
    this.uid,
    this.avatar, {
    super.key,
    this.size = 44,
    this.faded = false,
  });

  final String uid;
  final Avatar? avatar;
  final double size;
  final bool faded;

  @override
  Widget build(BuildContext context) => switch (avatar) {
    null => Seal(uid, size: size, faded: faded),
    final avatar => Opacity(
      opacity: faded ? 0.45 : 1,
      child: AvatarPicture(avatar, size: size),
    ),
  };
}

class AvatarPicture extends StatelessWidget {
  const AvatarPicture(this.avatar, {super.key, required this.size});

  final Avatar avatar;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    clipBehavior: Clip.antiAlias,
    // They are drawn with black ink, so they need paper on a dark page too.
    decoration: const BoxDecoration(
      shape: BoxShape.circle,
      color: Colors.white,
    ),
    child: Image.asset(
      avatar.asset,
      fit: BoxFit.cover,
      filterQuality: FilterQuality.medium,
      excludeFromSemantics: true,
    ),
  );
}
