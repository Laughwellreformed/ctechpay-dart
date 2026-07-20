enum CtechPayMethod { airtelMoney, card }

enum CtechPayPaymentStatus { pending, completed, failed, timedOut, cancelled }

class CtechPayAirtelResult {
  const CtechPayAirtelResult({
    required this.status,
    required this.transactionId,
    required this.rawResponse,
    this.message,
  });

  final CtechPayPaymentStatus status;
  final String transactionId;
  final Map<String, dynamic> rawResponse;
  final String? message;

  bool get isCompleted => status == CtechPayPaymentStatus.completed;
  bool get isFailed => status == CtechPayPaymentStatus.failed;

  @override
  String toString() {
    return 'CtechPayAirtelResult(status: $status, transactionId: $transactionId, message: $message)';
  }
}

class CtechPayCardCheckout {
  const CtechPayCardCheckout({
    required this.orderReference,
    required this.paymentPageUrl,
    required this.rawResponse,
  });

  final String orderReference;
  final String paymentPageUrl;
  final Map<String, dynamic> rawResponse;

  @override
  String toString() {
    return 'CtechPayCardCheckout(orderReference: $orderReference, paymentPageUrl: $paymentPageUrl)';
  }
}

class CtechPayCardHostedResult {
  const CtechPayCardHostedResult({
    required this.status,
    required this.orderReference,
    required this.rawResponse,
    this.finalUrl,
    this.message,
  });

  final CtechPayPaymentStatus status;
  final String orderReference;
  final Map<String, dynamic> rawResponse;
  final String? finalUrl;
  final String? message;

  bool get isCompleted => status == CtechPayPaymentStatus.completed;
  bool get isFailed => status == CtechPayPaymentStatus.failed;
  bool get isCancelled => status == CtechPayPaymentStatus.cancelled;

  @override
  String toString() {
    return 'CtechPayCardHostedResult(status: $status, orderReference: $orderReference, message: $message, finalUrl: $finalUrl)';
  }
}

class CtechPayCardDetails {
  const CtechPayCardDetails({
    required this.cardholderName,
    required this.pan,
    required this.expiry,
    required this.cvv,
  });

  final String cardholderName;
  final String pan;

  /// Card expiry in N-Genius format: YYYY-MM.
  final String expiry;
  final String cvv;

  Map<String, dynamic> toJson() {
    return {
      'cardholderName': cardholderName,
      'pan': pan,
      'expiry': expiry,
      'cvv': cvv,
    };
  }
}

class CtechPayCardPaymentResult {
  const CtechPayCardPaymentResult({
    required this.status,
    required this.orderReference,
    required this.paymentReference,
    required this.gatewayState,
    required this.rawResponse,
    this.acsUrl,
    this.base64EncodedCReq,
    this.notificationUrl,
    this.message,
  });

  final CtechPayPaymentStatus status;
  final String orderReference;
  final String paymentReference;
  final String? gatewayState;
  final Map<String, dynamic> rawResponse;
  final String? acsUrl;
  final String? base64EncodedCReq;
  final String? notificationUrl;
  final String? message;

  bool get isCompleted => status == CtechPayPaymentStatus.completed;
  bool get isFailed => status == CtechPayPaymentStatus.failed;
  bool get requires3ds => acsUrl != null && base64EncodedCReq != null;

  @override
  String toString() {
    return 'CtechPayCardPaymentResult(status: $status, orderReference: $orderReference, paymentReference: $paymentReference, gatewayState: $gatewayState, message: $message)';
  }
}
