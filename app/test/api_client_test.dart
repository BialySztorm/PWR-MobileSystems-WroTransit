import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:wrotransit_app/core/network/http_client.dart';

void main() {
  test('reads vehicle data from API', () async {
    final api = ApiClient(client: MockClient((request) async {
      expect(request.url.path, '/vehicles');
      return http.Response('[{"vehicle_id":"test-1"}]', 200);
    }));
    addTearDown(api.close);
    final vehicles = await api.getList('/vehicles');
    expect(vehicles.single['vehicle_id'], 'test-1');
  });

  test('non-success responses produce a readable API error', () async {
    final api = ApiClient(client: MockClient((_) async => http.Response('error', 503)));
    addTearDown(api.close);
    await expectLater(api.get('/vehicles'), throwsA(isA<ApiException>()));
    expect(apiErrorMessage(ApiException(503, 'private server details')),
        'Server error (503). Try again.');
  });
}
