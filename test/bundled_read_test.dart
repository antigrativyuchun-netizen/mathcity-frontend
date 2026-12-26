import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_ai/core/network/api_client.dart';

void main() {
  test('bundled reads avoid transport backoff without changing server retries',
      () {
    bool retry(String path,
        {bool local = false, String method = 'GET', int? status}) {
      final request = RequestOptions(
        path: path,
        method: method,
        extra: local ? ApiClient.bundledRead : {},
      );
      return ApiClient.shouldRetryRead(DioException(
        requestOptions: request,
        type: status == null
            ? DioExceptionType.connectionError
            : DioExceptionType.badResponse,
        response: status == null
            ? null
            : Response(requestOptions: request, statusCode: status),
      ));
    }

    expect(retry('/modules', local: true), isFalse);
    expect(retry('/lessons/first', local: true), isFalse);
    expect(retry('/modules', local: true, status: 503), isTrue);
    expect(retry('/modules', local: true, status: 403), isFalse);
    expect(retry('/profile/summary'), isTrue);
    expect(retry('/auth/me'), isFalse);
    expect(retry('/practice/submit', method: 'POST'), isFalse);
  });
}
