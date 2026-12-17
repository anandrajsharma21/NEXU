import 'dart:async';
import 'dart:convert';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:http/http.dart' as http;

import 'firebase_environment.dart';

class FirebaseCallableClient {
  Future<Object?> call(String name, Map<String, Object?> data) async {
    if (!FirebaseEnvironment.usesHttpCallable) {
      final result = await FirebaseEnvironment.functions
          .httpsCallable(name)
          .call(data);
      return result.data;
    }

    // Windows lacks a Functions plugin. The Android SDK rejects the demo API
    // key before sending requests to the emulator. Use the authenticated
    // Firebase callable protocol in both cases.
    final token = await FirebaseEnvironment.auth.currentUser?.getIdToken();
    if (token == null) {
      throw FirebaseFunctionsException(
        code: 'unauthenticated',
        message: 'Sign in to continue.',
      );
    }
    final project = FirebaseEnvironment.app.options.projectId;
    const region = FirebaseEnvironment.functionRegion;
    final uri = FirebaseEnvironment.emulator
        ? Uri(
            scheme: 'http',
            host: FirebaseEnvironment.emulatorHost,
            port: FirebaseEnvironment.functionsPort,
            path: '/$project/$region/$name',
          )
        : Uri.https('$region-$project.cloudfunctions.net', '/$name');
    final client = http.Client();
    try {
      final request = http.Request('POST', uri)
        ..followRedirects = false
        ..headers.addAll({
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        })
        ..body = jsonEncode({'data': data});
      final response = await client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 65));
      final body = jsonDecode(response.body);
      final error = body is Map ? body['error'] : null;
      if (error is Map) {
        final status = error['status'];
        final message = error['message'];
        throw FirebaseFunctionsException(
          code: status is String
              ? status.toLowerCase().replaceAll('_', '-')
              : 'internal',
          message: message is String
              ? message
              : 'Unable to complete the operation.',
        );
      }
      if (response.statusCode != 200 ||
          body is! Map ||
          !body.containsKey('result')) {
        throw FirebaseFunctionsException(
          code: 'unavailable',
          message: 'Confirmation is unavailable.',
        );
      }
      return body['result'];
    } on FormatException {
      throw FirebaseFunctionsException(
        code: 'unavailable',
        message: 'Confirmation is unavailable.',
      );
    } on http.ClientException {
      throw FirebaseFunctionsException(
        code: 'unavailable',
        message: 'Confirmation is unavailable.',
      );
    } on TimeoutException {
      throw FirebaseFunctionsException(
        code: 'deadline-exceeded',
        message: 'Confirmation timed out.',
      );
    } finally {
      client.close();
    }
  }
}
