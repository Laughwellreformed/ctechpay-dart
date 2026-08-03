import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'ctechpay_exception.dart';
import 'models.dart';

class CtechPayClient {
  CtechPayClient({
    required this.token,
    this.baseUrl = 'https://new-api.ctechpay.com',
    http.Client? httpClient,
    this.timeout = const Duration(seconds: 30),
  }) : _httpClient = httpClient ?? http.Client() {
    if (token.trim().isEmpty) {
      throw const CtechPayException('A CtechPay service token is required.');
    }
  }

  final String token;
  final String baseUrl;
  final Duration timeout;
  final http.Client _httpClient;

  late final CtechPayAirtelResource airtel = CtechPayAirtelResource(this);
  late final CtechPayCardResource cards = CtechPayCardResource(this);

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic> query = const {},
  }) async {
    return request('GET', path, data: query);
  }

  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic> payload = const {},
  }) async {
    return request('POST', path, data: payload);
  }

  Future<Map<String, dynamic>> request(
    String method,
    String path, {
    Map<String, dynamic> data = const {},
  }) async {
    final requestData = <String, dynamic>{...data};
    requestData.putIfAbsent('token', () => token);

    final uri = Uri.parse(
      '${baseUrl.replaceAll(RegExp(r'/+$'), '')}/${path.replaceFirst(RegExp(r'^/+'), '')}',
    );
    final headers = <String, String>{
      'Accept': 'application/json',
      'User-Agent': 'ctechpay-dart/0.1.0',
    };

    late http.Response response;

    try {
      if (method.toUpperCase() == 'GET') {
        final queryUri = uri.replace(
          queryParameters: requestData.map(
            (key, value) => MapEntry(key, value.toString()),
          ),
        );
        response =
            await _httpClient.get(queryUri, headers: headers).timeout(timeout);
      } else {
        headers['Content-Type'] = 'application/json';
        response = await _httpClient
            .post(uri, headers: headers, body: jsonEncode(requestData))
            .timeout(timeout);
      }
    } on TimeoutException catch (error) {
      throw CtechPayException('CtechPay request timed out.', response: error);
    } on http.ClientException catch (error) {
      throw CtechPayException(error.message, response: error);
    }

    final decoded = _decodeResponse(response);

    if (response.statusCode >= 400) {
      throw CtechPayException(
        decoded['message']?.toString() ??
            decoded['error']?.toString() ??
            'CtechPay request failed.',
        statusCode: response.statusCode,
        response: decoded,
      );
    }

    return decoded;
  }

  void close() {
    _httpClient.close();
  }

  Map<String, dynamic> _decodeResponse(http.Response response) {
    try {
      final decoded = response.body.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
    } on FormatException {
      throw CtechPayException(
        'CtechPay returned an invalid JSON response.',
        statusCode: response.statusCode,
        response: response.body,
      );
    }

    throw CtechPayException(
      'CtechPay returned an invalid JSON response.',
      statusCode: response.statusCode,
      response: response.body,
    );
  }
}

class CtechPayAirtelResource {
  const CtechPayAirtelResource(this._client);

  final CtechPayClient _client;

  Future<Map<String, dynamic>> pay({
    required num amount,
    required String phone,
    String? categoryFlag,
    String? customerReference,
    String? customerMessage,
  }) {
    return _client.post(
      '/api/v1/airtel/payment',
      payload: {
        'amount': amount,
        'phone': phone,
        if (categoryFlag != null) 'category_flag': categoryFlag,
        if (customerReference != null) 'customer_reference': customerReference,
        if (customerMessage != null) 'customer_message': customerMessage,
      },
    );
  }

  Future<Map<String, dynamic>> status(String transactionId) {
    return _client.post(
      '/api/v1/airtel/status',
      payload: {'trans_id': transactionId},
    );
  }

  Future<Map<String, dynamic>> details(String transactionId) {
    return _client.post(
      '/api/v1/airtel/transaction/details',
      payload: {'transaction_id': transactionId},
    );
  }

  Future<Map<String, dynamic>> reference(String airtelMoneyId) {
    return _client.post(
      '/api/v1/airtel/transaction/reference',
      payload: {'transaction_id': airtelMoneyId},
    );
  }

  Future<CtechPayAirtelResult> payAndPoll({
    required num amount,
    required String phone,
    String? categoryFlag,
    String? customerReference,
    String? customerMessage,
    Duration interval = const Duration(seconds: 5),
    Duration timeout = const Duration(seconds: 90),
    void Function(Map<String, dynamic> status)? onPoll,
    bool Function()? shouldContinue,
  }) async {
    final initiated = await pay(
      amount: amount,
      phone: phone,
      categoryFlag: categoryFlag,
      customerReference: customerReference,
      customerMessage: customerMessage,
    );

    final transactionId = _extractTransactionId(initiated);
    if (transactionId == null || transactionId.isEmpty) {
      throw CtechPayException(
        'CtechPay did not return an Airtel transaction ID. Make sure your CtechPay API returns trans_id or transaction_id from /api/v1/airtel/payment.',
        response: initiated,
      );
    }

    final startedAt = DateTime.now();
    var latest = initiated;
    CtechPayException? lastError;

    while (DateTime.now().difference(startedAt) < timeout) {
      if (shouldContinue != null && !shouldContinue()) {
        return CtechPayAirtelResult(
          status: CtechPayPaymentStatus.cancelled,
          transactionId: transactionId,
          rawResponse: latest,
          message: 'Payment was cancelled.',
        );
      }

      await Future<void>.delayed(interval);

      if (shouldContinue != null && !shouldContinue()) {
        return CtechPayAirtelResult(
          status: CtechPayPaymentStatus.cancelled,
          transactionId: transactionId,
          rawResponse: latest,
          message: 'Payment was cancelled.',
        );
      }

      try {
        latest = await status(transactionId);
        lastError = null;
        onPoll?.call(latest);
      } on CtechPayException catch (error) {
        lastError = error;
        latest = {
          'status': 'pending',
          'message': error.message,
          'error': error.response,
        };
        onPoll?.call(latest);
        continue;
      }

      final normalized = _normalizeAirtelStatus(latest);
      if (normalized == CtechPayPaymentStatus.completed ||
          normalized == CtechPayPaymentStatus.failed) {
        return CtechPayAirtelResult(
          status: normalized,
          transactionId: transactionId,
          rawResponse: latest,
          message: latest['message']?.toString(),
        );
      }
    }

    return CtechPayAirtelResult(
      status: CtechPayPaymentStatus.timedOut,
      transactionId: transactionId,
      rawResponse: latest,
      message: lastError == null
          ? 'Payment was not completed. Please verify the transaction status before retrying.'
          : 'Payment status could not be confirmed yet. Please verify the transaction status before retrying.',
    );
  }

  String? _extractTransactionId(Map<String, dynamic> response) {
    final topLevel = _firstString(response, const [
      'trans_id',
      'transaction_id',
      'transactionId',
      'ctechpay_trans_id',
    ]);
    if (topLevel != null) {
      return topLevel;
    }

    final data = response['data'];
    if (data is Map<String, dynamic>) {
      final dataLevel = _firstString(data, const [
        'trans_id',
        'transaction_id',
        'transactionId',
        'ctechpay_trans_id',
      ]);
      if (dataLevel != null) {
        return dataLevel;
      }

      final transaction = data['transaction'];
      if (transaction is Map<String, dynamic>) {
        return _firstString(transaction, const [
          'id',
          'trans_id',
          'transaction_id',
          'transactionId',
        ]);
      }

      final nestedData = data['data'];
      if (nestedData is Map<String, dynamic>) {
        final nestedDataLevel = _firstString(nestedData, const [
          'trans_id',
          'transaction_id',
          'transactionId',
          'ctechpay_trans_id',
        ]);
        if (nestedDataLevel != null) {
          return nestedDataLevel;
        }

        final nestedTransaction = nestedData['transaction'];
        if (nestedTransaction is Map<String, dynamic>) {
          return _firstString(nestedTransaction, const [
            'id',
            'trans_id',
            'transaction_id',
            'transactionId',
          ]);
        }
      }
    }

    final transaction = response['transaction'];
    if (transaction is Map<String, dynamic>) {
      return _firstString(transaction, const [
        'id',
        'trans_id',
        'transaction_id',
        'transactionId',
      ]);
    }

    return _findTransactionIdDeep(response);
  }

  String? _findTransactionIdDeep(Object? value) {
    if (value is Map<String, dynamic>) {
      final direct = _firstString(value, const [
        'trans_id',
        'transaction_id',
        'transactionId',
        'ctechpay_trans_id',
      ]);
      if (direct != null) {
        return direct;
      }

      final id = value['id'];
      if (id is String && id.startsWith('ID') && id.contains('CTPAY')) {
        return id;
      }

      for (final child in value.values) {
        final found = _findTransactionIdDeep(child);
        if (found != null) {
          return found;
        }
      }
    }

    if (value is List) {
      for (final child in value) {
        final found = _findTransactionIdDeep(child);
        if (found != null) {
          return found;
        }
      }
    }

    return null;
  }

  CtechPayPaymentStatus _normalizeAirtelStatus(Map<String, dynamic> response) {
    final status = _firstString(response, const [
      'transaction_status',
      'a_trans_status',
      'payment_status',
    ])?.toLowerCase();
    final nestedStatus = _nestedString(
      response,
      const ['data', 'transaction', 'status'],
    )?.toLowerCase();
    final deepNestedStatus = _nestedString(
      response,
      const ['data', 'data', 'transaction', 'status'],
    )?.toLowerCase();
    final resultCode = _firstString(response, const [
      'result_code',
    ])?.toUpperCase();
    final responseCode = _firstString(response, const [
      'response_code',
    ])?.toUpperCase();
    final nestedResultCode = _nestedString(
      response,
      const ['status', 'result_code'],
    )?.toUpperCase();
    final nestedResponseCode = _nestedString(
      response,
      const ['status', 'response_code'],
    )?.toUpperCase();
    final deepNestedResultCode = _nestedString(
      response,
      const ['data', 'status', 'result_code'],
    )?.toUpperCase();
    final deepNestedResponseCode = _nestedString(
      response,
      const ['data', 'status', 'response_code'],
    )?.toUpperCase();
    final message = _firstString(response, const ['message'])?.toLowerCase();

    final effectiveStatus = _cleanAirtelStatus(
      status ?? nestedStatus ?? deepNestedStatus,
    );
    final effectiveResultCode =
        resultCode ?? nestedResultCode ?? deepNestedResultCode;
    final effectiveResponseCode =
        responseCode ?? nestedResponseCode ?? deepNestedResponseCode;

    final isInProgress = effectiveStatus == 'tip' ||
        effectiveStatus == 'tp' ||
        effectiveStatus == 'pending' ||
        effectiveStatus == 'processing' ||
        effectiveStatus == 'inprogress' ||
        effectiveStatus == 'transactioninprogress' ||
        effectiveResponseCode == 'DP00800001000' ||
        effectiveResponseCode == 'DP00800001006' ||
        (message != null &&
            (message.contains('in progress') ||
                message.contains('pending') ||
                message.contains('processing')));

    if (isInProgress) {
      return CtechPayPaymentStatus.pending;
    }

    if (effectiveStatus == 'ts' ||
        effectiveStatus == 'completed' ||
        effectiveStatus == 'success' ||
        effectiveStatus == 'successful' ||
        effectiveStatus == 'paid' ||
        effectiveResponseCode == 'DP00800001001' ||
        (effectiveResultCode == 'SUCCESS' &&
            (effectiveStatus == 'ts' ||
                effectiveStatus == 'completed' ||
                effectiveStatus == 'success' ||
                effectiveStatus == 'successful' ||
                effectiveStatus == 'paid')) ||
        (message != null &&
            (message.contains('successfully processed') ||
                message.contains('transaction successful')))) {
      return CtechPayPaymentStatus.completed;
    }

    if (effectiveStatus == 'tf' ||
        effectiveStatus == 'failed' ||
        effectiveStatus == 'failure' ||
        effectiveStatus == 'rejected' ||
        effectiveStatus == 'cancelled' ||
        effectiveStatus == 'canceled' ||
        effectiveStatus == 'expired' ||
        effectiveResponseCode == 'DP00800001002' ||
        effectiveResponseCode == 'DP00800001003' ||
        effectiveResponseCode == 'DP00800001004' ||
        effectiveResponseCode == 'DP00800001005' ||
        effectiveResponseCode == 'DP00800001007' ||
        effectiveResponseCode == 'DP00800001008' ||
        effectiveResponseCode == 'DP00800001010' ||
        effectiveResponseCode == 'DP00800001024' ||
        effectiveResponseCode == 'DP00800001025' ||
        (message != null &&
            (message.contains('failed') ||
                message.contains('insufficient') ||
                message.contains('rejected') ||
                message.contains('cancelled') ||
                message.contains('canceled') ||
                message.contains('timed out')))) {
      return CtechPayPaymentStatus.failed;
    }

    return CtechPayPaymentStatus.pending;
  }

  String? _cleanAirtelStatus(String? value) {
    if (value == null) {
      return null;
    }

    final cleaned =
        value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '').trim();

    return cleaned.isEmpty ? null : cleaned;
  }

  String? _firstString(Map<String, dynamic> response, List<String> keys) {
    for (final key in keys) {
      final value = response[key];
      if (value is String && value.trim().isNotEmpty) {
        return value;
      }
    }

    return null;
  }

  String? _nestedString(Map<String, dynamic> response, List<String> path) {
    Object? current = response;
    for (final segment in path) {
      if (current is! Map<String, dynamic>) {
        return null;
      }
      current = current[segment];
    }

    return current is String && current.trim().isNotEmpty ? current : null;
  }
}

class CtechPayCardResource {
  const CtechPayCardResource(this._client);

  final CtechPayClient _client;

  Future<CtechPayCardPaymentResult> pay({
    required num amount,
    required CtechPayCardDetails payment,
    String? categoryFlag,
    String? customerReference,
    String? customerMessage,
    Map<String, dynamic> browserInfo = const {},
  }) async {
    final response = await _client.post(
      '/api/v1/orders/direct-card',
      payload: {
        'amount': amount,
        'action': 'PURCHASE',
        'payment': payment.toJson(),
        if (categoryFlag != null) 'category_flag': categoryFlag,
        if (customerReference != null) 'customer_reference': customerReference,
        if (customerMessage != null) 'customer_message': customerMessage,
      },
    );

    final orderReference = response['order_reference']?.toString() ?? '';
    final paymentReference = response['payment_reference']?.toString() ?? '';
    final gatewayState = response['gateway_state']?.toString();

    if (response['requires_3ds'] == true) {
      final notificationUrl = _directCardNotificationUrl(
        orderReference: orderReference,
        paymentReference: paymentReference,
      );
      final authentication = await authenticate3ds(
        orderReference: orderReference,
        paymentReference: paymentReference,
        notificationUrl: notificationUrl,
        browserInfo: browserInfo,
      );

      return CtechPayCardPaymentResult(
        status: CtechPayPaymentStatus.pending,
        orderReference: orderReference,
        paymentReference: paymentReference,
        gatewayState:
            authentication['gateway_state']?.toString() ?? gatewayState,
        rawResponse: {
          'payment': response,
          'authentication': authentication,
        },
        acsUrl: authentication['acs_url']?.toString(),
        base64EncodedCReq: authentication['base64_encoded_creq']?.toString(),
        notificationUrl: notificationUrl,
        message: authentication['message']?.toString() ??
            'Card authentication is required.',
      );
    }

    return CtechPayCardPaymentResult(
      status: _normalizeCardStatus(gatewayState),
      orderReference: orderReference,
      paymentReference: paymentReference,
      gatewayState: gatewayState,
      rawResponse: response,
      message: response['message']?.toString(),
    );
  }

  Future<CtechPayCardPaymentResult> payAndPoll({
    required num amount,
    required CtechPayCardDetails payment,
    String? categoryFlag,
    String? customerReference,
    String? customerMessage,
    Map<String, dynamic> browserInfo = const {},
    Duration interval = const Duration(seconds: 5),
    Duration timeout = const Duration(seconds: 90),
    void Function(Map<String, dynamic> status)? onPoll,
    bool Function()? shouldContinue,
  }) async {
    final result = await pay(
      amount: amount,
      payment: payment,
      categoryFlag: categoryFlag,
      customerReference: customerReference,
      customerMessage: customerMessage,
      browserInfo: browserInfo,
    );

    if (result.isCompleted || result.isFailed || result.requires3ds) {
      return result;
    }

    return pollDirectStatus(
      orderReference: result.orderReference,
      paymentReference: result.paymentReference,
      interval: interval,
      timeout: timeout,
      onPoll: onPoll,
      shouldContinue: shouldContinue,
    );
  }

  Future<Map<String, dynamic>> authenticate3ds({
    required String orderReference,
    required String paymentReference,
    required String notificationUrl,
    Map<String, dynamic> browserInfo = const {},
  }) {
    return _client.post(
      '/api/v1/orders/direct-card/3ds2/authenticate',
      payload: {
        'order_reference': orderReference,
        'payment_reference': paymentReference,
        'notificationURL': notificationUrl,
        'browserInfo': browserInfo,
      },
    );
  }

  Future<Map<String, dynamic>> submit3dsChallengeResponse({
    required String orderReference,
    required String paymentReference,
    required String base64EncodedCRes,
  }) {
    return _client.post(
      '/api/v1/orders/direct-card/3ds2/challenge-response',
      payload: {
        'order_reference': orderReference,
        'payment_reference': paymentReference,
        'base64EncodedCRes': base64EncodedCRes,
      },
    );
  }

  Future<CtechPayCardPaymentResult> pollDirectStatus({
    required String orderReference,
    required String paymentReference,
    Duration interval = const Duration(seconds: 5),
    Duration timeout = const Duration(seconds: 90),
    void Function(Map<String, dynamic> status)? onPoll,
    bool Function()? shouldContinue,
  }) async {
    final startedAt = DateTime.now();
    var latest = <String, dynamic>{};

    while (DateTime.now().difference(startedAt) < timeout) {
      if (shouldContinue != null && !shouldContinue()) {
        return CtechPayCardPaymentResult(
          status: CtechPayPaymentStatus.cancelled,
          orderReference: orderReference,
          paymentReference: paymentReference,
          gatewayState: latest['gateway_state']?.toString(),
          rawResponse: latest,
          message: 'Payment was cancelled.',
        );
      }

      await Future<void>.delayed(interval);

      if (shouldContinue != null && !shouldContinue()) {
        return CtechPayCardPaymentResult(
          status: CtechPayPaymentStatus.cancelled,
          orderReference: orderReference,
          paymentReference: paymentReference,
          gatewayState: latest['gateway_state']?.toString(),
          rawResponse: latest,
          message: 'Payment was cancelled.',
        );
      }

      latest = await directStatus(orderReference);
      onPoll?.call(latest);

      final normalized = _normalizeCardStatus(
        latest['gateway_state']?.toString() ??
            latest['order_status']?.toString(),
      );
      if (normalized == CtechPayPaymentStatus.completed ||
          normalized == CtechPayPaymentStatus.failed) {
        return CtechPayCardPaymentResult(
          status: normalized,
          orderReference: orderReference,
          paymentReference: paymentReference,
          gatewayState: latest['gateway_state']?.toString(),
          rawResponse: latest,
          message: latest['message']?.toString(),
        );
      }
    }

    return CtechPayCardPaymentResult(
      status: CtechPayPaymentStatus.timedOut,
      orderReference: orderReference,
      paymentReference: paymentReference,
      gatewayState: latest['gateway_state']?.toString(),
      rawResponse: latest,
      message:
          'Card payment is still pending. Please verify status before retrying.',
    );
  }

  Future<CtechPayCardCheckout> createPaymentPage({
    required num amount,
    String? categoryFlag,
    String? redirectUrl,
    String? cancelUrl,
    String? customerReference,
    String? customerMessage,
  }) async {
    final response = await _client.post(
      '/api/v1/orders',
      payload: {
        'amount': amount,
        'merchantAttributes': true,
        if (categoryFlag != null) 'category_flag': categoryFlag,
        if (redirectUrl != null) 'redirectUrl': redirectUrl,
        if (cancelUrl != null) 'cancelUrl': cancelUrl,
        if (customerReference != null) 'customer_reference': customerReference,
        if (customerMessage != null) 'customer_message': customerMessage,
      },
    );

    return CtechPayCardCheckout(
      orderReference: response['order_reference']?.toString() ?? '',
      paymentPageUrl: response['payment_page_URL']?.toString() ?? '',
      rawResponse: response,
    );
  }

  Future<Map<String, dynamic>> status(String orderReference) {
    return _client.get(
      '/api/v1/orders/status',
      query: {'orderRef': orderReference},
    );
  }

  Future<CtechPayCardHostedResult> pollHostedStatus({
    required String orderReference,
    String? finalUrl,
    Duration interval = const Duration(seconds: 5),
    Duration timeout = const Duration(seconds: 90),
    int maxAttempts = 6,
    void Function(Map<String, dynamic> status)? onPoll,
    bool Function()? shouldContinue,
  }) async {
    final redirectStatus = _normalizeHostedRedirectStatus(finalUrl);
    if (redirectStatus == CtechPayPaymentStatus.failed ||
        redirectStatus == CtechPayPaymentStatus.cancelled) {
      return CtechPayCardHostedResult(
        status: redirectStatus,
        orderReference: orderReference,
        rawResponse: {'final_url': finalUrl},
        finalUrl: finalUrl,
        message: redirectStatus == CtechPayPaymentStatus.cancelled
            ? 'Card payment was cancelled.'
            : 'Card payment failed.',
      );
    }

    final startedAt = DateTime.now();
    var latest = <String, dynamic>{};
    CtechPayException? lastError;
    var attempts = 0;

    while (DateTime.now().difference(startedAt) < timeout &&
        attempts < maxAttempts) {
      if (shouldContinue != null && !shouldContinue()) {
        return CtechPayCardHostedResult(
          status: CtechPayPaymentStatus.cancelled,
          orderReference: orderReference,
          rawResponse: latest,
          finalUrl: finalUrl,
          message: 'Payment was cancelled.',
        );
      }

      try {
        attempts++;
        latest = await status(orderReference);
        lastError = null;
        onPoll?.call(latest);
      } on CtechPayException catch (error) {
        lastError = error;
        latest = {
          'status': 'pending',
          'message': error.message,
          'error': error.response,
        };
      }

      final normalized = _normalizeHostedCardStatus(
        latest['status']?.toString() ??
            latest['event']?.toString() ??
            latest['order_status']?.toString() ??
            latest['gateway_state']?.toString(),
      );

      if (normalized == CtechPayPaymentStatus.completed ||
          normalized == CtechPayPaymentStatus.failed) {
        return CtechPayCardHostedResult(
          status: normalized,
          orderReference: orderReference,
          rawResponse: latest,
          finalUrl: finalUrl,
          message: latest['message']?.toString(),
        );
      }

      await Future<void>.delayed(interval);
    }

    final bestKnownStatus = _normalizeHostedCardStatus(
      latest['status']?.toString() ??
          latest['event']?.toString() ??
          latest['order_status']?.toString() ??
          latest['gateway_state']?.toString(),
    );
    if (bestKnownStatus == CtechPayPaymentStatus.failed) {
      return CtechPayCardHostedResult(
        status: CtechPayPaymentStatus.failed,
        orderReference: orderReference,
        rawResponse: latest,
        finalUrl: finalUrl,
        message: latest['message']?.toString() ?? 'Card payment failed.',
      );
    }

    return CtechPayCardHostedResult(
      status: CtechPayPaymentStatus.timedOut,
      orderReference: orderReference,
      rawResponse: latest,
      finalUrl: finalUrl,
      message: lastError == null
          ? 'Card payment is still pending. Please verify status before retrying.'
          : 'Card payment status could not be confirmed yet. Please verify the transaction status before retrying.',
    );
  }

  Future<Map<String, dynamic>> directStatus(String orderReference) {
    return _client.get(
      '/api/v1/orders/direct-card/status',
      query: {'orderRef': orderReference},
    );
  }

  String _directCardNotificationUrl({
    required String orderReference,
    required String paymentReference,
  }) {
    final base = _client.baseUrl.replaceAll(RegExp(r'/+$'), '');
    final query = Uri(queryParameters: {
      'order_reference': orderReference,
      'payment_reference': paymentReference,
    }).query;

    return '$base/api/v1/orders/direct-card/3ds2/notification?$query';
  }

  CtechPayPaymentStatus _normalizeCardStatus(String? value) {
    final status = value?.toUpperCase();
    if (status == 'PURCHASED' ||
        status == 'CAPTURED' ||
        status == 'AUTHORISED' ||
        status == 'AUTHORIZED' ||
        status == 'SUCCESS') {
      return CtechPayPaymentStatus.completed;
    }

    if (status == 'FAILED' ||
        status == 'DECLINED' ||
        status == 'PURCHASE_FAILED' ||
        status == 'PURCHASE_DECLINED' ||
        status == 'THREE_DS_NOT_AUTHENTICATED' ||
        status == 'CANCELLED' ||
        status == 'CANCELED') {
      return CtechPayPaymentStatus.failed;
    }

    return CtechPayPaymentStatus.pending;
  }

  CtechPayPaymentStatus _normalizeHostedCardStatus(String? value) {
    final status = value?.toUpperCase();
    if (status == 'PURCHASED' ||
        status == 'CAPTURED' ||
        status == 'AUTHORISED' ||
        status == 'AUTHORIZED' ||
        status == 'SUCCESS' ||
        status == 'PAID') {
      return CtechPayPaymentStatus.completed;
    }

    if (status == 'FAILED' ||
        status == 'DECLINED' ||
        status == 'CANCELLED' ||
        status == 'CANCELED' ||
        status == 'EXPIRED') {
      return CtechPayPaymentStatus.failed;
    }

    return CtechPayPaymentStatus.pending;
  }

  CtechPayPaymentStatus _normalizeHostedRedirectStatus(String? value) {
    if (value == null || value.trim().isEmpty) {
      return CtechPayPaymentStatus.pending;
    }

    final uri = Uri.tryParse(value);
    final text = [
      value,
      if (uri != null) uri.path,
      if (uri != null) uri.query,
      if (uri != null) uri.fragment,
    ].join(' ').toLowerCase();

    if (text.contains('cancel') ||
        text.contains('basket') ||
        text.contains('failed') ||
        text.contains('failure') ||
        text.contains('declined') ||
        text.contains('error')) {
      return text.contains('cancel') || text.contains('basket')
          ? CtechPayPaymentStatus.cancelled
          : CtechPayPaymentStatus.failed;
    }

    return CtechPayPaymentStatus.pending;
  }
}
