import 'package:better_fullstack_app/quest/map_labels.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

void main() {
  const points = [
    MapLabelPoint('a', LatLng(-5.13, 119.40)),
    MapLabelPoint('b', LatLng(-5.1301, 119.4001)),
    MapLabelPoint('c', LatLng(-5.15, 119.42)),
  ];

  test(
    'labels appear only after zooming in and nearby labels do not overlap',
    () {
      expect(visibleMapLabelIds(points, 15.9), isEmpty);
      expect(visibleMapLabelIds(points, 16), {'a', 'c'});
      expect(visibleMapLabelIds(points, 16, selectedId: 'b'), {'b', 'c'});
    },
  );

  test(
    'known directions warnings use Indonesian without hiding unknown warnings',
    () {
      expect(
        localizeRouteWarning('This route has tolls.'),
        'Rute melewati jalan tol.',
      );
      expect(
        localizeRouteWarning('This route includes a highway.'),
        'Rute melewati jalan raya.',
      );
      expect(localizeRouteWarning('New warning'), 'New warning');
    },
  );
}
