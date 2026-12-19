import 'package:flutter/widgets.dart';
import 'package:google_sign_in_web/web_only.dart' as google;

Widget buildGoogleButton() => LayoutBuilder(
  builder: (context, constraints) => Center(
    child: SizedBox(
      height: 48,
      width: constraints.maxWidth.clamp(1.0, 400.0),
      child: google.renderButton(
        configuration: google.GSIButtonConfiguration(
          size: google.GSIButtonSize.large,
          shape: google.GSIButtonShape.pill,
          minimumWidth: constraints.maxWidth.clamp(1, 400),
          locale: 'id',
        ),
      ),
    ),
  ),
);
