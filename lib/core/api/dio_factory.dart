import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';

Dio createServerDio({
  required bool allowInsecureSsl,
  Duration connectTimeout = const Duration(seconds: 12),
  Duration receiveTimeout = const Duration(seconds: 25),
}) {
  final dio = Dio(
    BaseOptions(
      connectTimeout: connectTimeout,
      receiveTimeout: receiveTimeout,
      headers: const {
        'Accept': 'application/json',
      },
    ),
  );

  if (allowInsecureSsl) {
    dio.httpClientAdapter = IOHttpClientAdapter(
      createHttpClient: () {
        final client = HttpClient();
        client.badCertificateCallback = (_, _, _) => true;
        return client;
      },
    );
  }
  return dio;
}
