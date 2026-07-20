import 'package:flutter/material.dart';

import '../ctechpay_client.dart';
import '../ctechpay_exception.dart';
import '../models.dart';
import 'ctechpay_card_webview_page.dart';

const _ctechBlue = Color(0xFF08A9E6);
const _ctechDeepBlue = Color(0xFF0478B8);
const _ctechGreen = Color(0xFF8DC63F);
const _airtelRed = Color(0xFFE31B23);
const _ctechInk = Color(0xFF102033);
const _ctechMuted = Color(0xFF54708A);
const _ctechMist = Color(0xFFEAF8FD);
const _ctechLine = Color(0xFFBFE9F8);

class CtechPayCheckoutPage extends StatefulWidget {
  const CtechPayCheckoutPage({
    super.key,
    required this.client,
    required this.amount,
    this.customerReference,
    this.customerMessage,
    this.categoryFlag,
    this.title = 'Choose how to pay',
    this.currency = 'MWK',
    this.onCompleted,
    this.onFailed,
    this.onCancelled,
    this.onCardCheckoutUrl,
    this.onCardCompleted,
    this.onCardRequires3ds,
    this.cardSuccessUrl = 'https://ctechpay.com/sdk/card-success',
    this.cardCancelUrl = 'https://ctechpay.com/sdk/card-cancel',
    this.enableCard = true,
  });

  final CtechPayClient client;
  final num amount;
  final String? customerReference;
  final String? customerMessage;
  final String? categoryFlag;
  final String title;
  final String currency;
  final bool enableCard;
  final void Function(CtechPayAirtelResult result)? onCompleted;
  final void Function(Object error)? onFailed;
  final VoidCallback? onCancelled;
  final void Function(CtechPayCardCheckout checkout)? onCardCheckoutUrl;
  final void Function(CtechPayCardPaymentResult result)? onCardCompleted;
  final void Function(CtechPayCardPaymentResult result)? onCardRequires3ds;
  final String cardSuccessUrl;
  final String cardCancelUrl;

  @override
  State<CtechPayCheckoutPage> createState() => _CtechPayCheckoutPageState();
}

class _CtechPayCheckoutPageState extends State<CtechPayCheckoutPage> {
  final _phoneController = TextEditingController();
  CtechPayMethod _method = CtechPayMethod.airtelMoney;
  bool _isProcessing = false;
  bool _isComplete = false;
  bool _isFailed = false;
  bool _isCancelled = false;
  String? _completedReference;
  String? _failedReference;
  String? _message;

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: _ctechMist,
      appBar: AppBar(
        elevation: 0,
        centerTitle: false,
        backgroundColor: Colors.white,
        foregroundColor: _ctechInk,
        title: const Text(
          'CtechPay',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: _cancel,
          tooltip: 'Cancel payment',
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                _CheckoutHeader(
                  title: widget.title,
                  amount: widget.amount,
                  currency: widget.currency,
                  reference: widget.customerReference,
                ),
                const SizedBox(height: 20),
                if (_isComplete)
                  _CompletionPanel(
                    reference: _completedReference,
                    message: _message ?? 'Payment completed successfully.',
                    onClose: () => Navigator.of(context).maybePop(),
                  )
                else if (_isFailed)
                  _FailedPanel(
                    reference: _failedReference,
                    message: _message ?? 'Payment failed.',
                    onRetry: _resetFailure,
                    onClose: () => Navigator.of(context).maybePop(),
                  )
                else ...[
                  _MethodSelector(
                    selected: _method,
                    enableCard: widget.enableCard,
                    onChanged: _isProcessing
                        ? null
                        : (method) => setState(() => _method = method),
                  ),
                  const SizedBox(height: 20),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    child: _method == CtechPayMethod.airtelMoney
                        ? _airtelPanel(theme)
                        : _cardPanel(theme),
                  ),
                  if (_message != null) ...[
                    const SizedBox(height: 16),
                    _StatusBanner(message: _message!),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _airtelPanel(ThemeData theme) {
    return _Panel(
      key: const ValueKey('airtel'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Airtel Money Number',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: _ctechInk,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            enabled: !_isProcessing,
            decoration: InputDecoration(
              filled: true,
              fillColor: Colors.white,
              prefixText: '+265 ',
              prefixStyle: const TextStyle(
                color: _ctechInk,
                fontWeight: FontWeight.w800,
              ),
              hintText: '9X XXX XXXX',
              hintStyle: const TextStyle(color: _ctechMuted),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: _ctechLine),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: _airtelRed, width: 1.6),
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'You will receive an Airtel Money prompt on your phone. Approve it to complete payment.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: _ctechMuted,
            ),
          ),
          const SizedBox(height: 18),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: _airtelRed,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: _isProcessing ? null : _payWithAirtel,
            child: _isProcessing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(
                    'Pay ${widget.currency} ${widget.amount.toStringAsFixed(2)}',
                  ),
          ),
          if (_isProcessing) ...[
            const SizedBox(height: 12),
            OutlinedButton(
              style: _cancelButtonStyle(),
              onPressed: _cancel,
              child: const Text('Cancel Payment'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _cardPanel(ThemeData theme) {
    return _Panel(
      key: const ValueKey('card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Card Payment',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: _ctechInk,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Continue to a secure hosted payment page without leaving the app.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: _ctechMuted,
            ),
          ),
          const SizedBox(height: 16),
          Center(
            child: Image.asset(
              'assets/images/cards.png',
              package: 'ctechpay',
              height: 54,
              fit: BoxFit.contain,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'After checkout, CtechPay will return the order reference and final status to your app.',
            style: theme.textTheme.bodySmall?.copyWith(color: _ctechMuted),
          ),
          const SizedBox(height: 18),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: _ctechDeepBlue,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: _isProcessing ? null : _startCardCheckout,
            child: _isProcessing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Continue to Card Checkout'),
          ),
          if (_isProcessing) ...[
            const SizedBox(height: 12),
            OutlinedButton(
              style: _cancelButtonStyle(),
              onPressed: _cancel,
              child: const Text('Cancel Payment'),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _payWithAirtel() async {
    final phone = _phoneController.text.trim();
    if (!_isValidAirtelNumber(phone)) {
      setState(() => _message = 'Enter a valid Airtel Malawi number.');
      return;
    }

    setState(() {
      _isCancelled = false;
      _isProcessing = true;
      _message = 'Payment prompt sent. Waiting for approval...';
    });

    try {
      final result = await widget.client.airtel.payAndPoll(
        amount: widget.amount,
        phone: phone,
        categoryFlag: widget.categoryFlag,
        customerReference: widget.customerReference,
        customerMessage: widget.customerMessage,
        shouldContinue: () => mounted && !_isCancelled,
        onPoll: (_) {
          if (mounted) {
            setState(() => _message = 'Still checking payment status...');
          }
        },
      );

      if (!mounted) return;
      if (result.status == CtechPayPaymentStatus.cancelled || _isCancelled) {
        return;
      }

      setState(() {
        _isProcessing = false;
        _message = result.message ?? _message;
      });

      if (result.isCompleted) {
        setState(() {
          _isComplete = true;
          _isFailed = false;
          _completedReference = result.transactionId;
          _message = result.message ?? 'Payment completed successfully.';
        });
        widget.onCompleted?.call(result);
      } else {
        setState(() {
          _isFailed = true;
          _isComplete = false;
          _failedReference = result.transactionId;
          _message = result.message ?? 'Payment failed.';
        });
        widget.onFailed?.call(result);
      }
    } on CtechPayException catch (error) {
      if (!mounted) return;
      setState(() {
        _isProcessing = false;
        _isFailed = true;
        _isComplete = false;
        _failedReference = null;
        _message = error.message;
      });
      widget.onFailed?.call(error);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isProcessing = false;
        _isFailed = true;
        _isComplete = false;
        _failedReference = null;
        _message = 'Payment could not be completed.';
      });
      widget.onFailed?.call(error);
    }
  }

  Future<void> _startCardCheckout() async {
    setState(() {
      _isCancelled = false;
      _isProcessing = true;
      _message = 'Preparing secure card checkout...';
    });

    try {
      final checkout = await widget.client.cards.createPaymentPage(
        amount: widget.amount,
        categoryFlag: widget.categoryFlag,
        redirectUrl: widget.cardSuccessUrl,
        cancelUrl: widget.cardCancelUrl,
        customerReference: widget.customerReference,
        customerMessage: widget.customerMessage,
      );

      if (!mounted) return;
      if (checkout.paymentPageUrl.isEmpty || checkout.orderReference.isEmpty) {
        setState(() {
          _isProcessing = false;
          _message = 'Card checkout could not be started.';
        });
        widget.onFailed?.call(checkout);
        return;
      }

      widget.onCardCheckoutUrl?.call(checkout);

      if (_isCancelled) {
        return;
      }

      setState(() {
        _message = 'Complete card checkout securely in the app...';
      });

      final webResult =
          await Navigator.of(context).push<CtechPayCardWebViewResult>(
        MaterialPageRoute(
          builder: (_) => CtechPayCardWebViewPage(
            initialUrl: checkout.paymentPageUrl,
            successUrl: widget.cardSuccessUrl,
            cancelUrl: widget.cardCancelUrl,
          ),
        ),
      );

      if (!mounted) return;

      if (webResult == null || webResult.cancelled || webResult.failed) {
        setState(() {
          _isProcessing = false;
          _message = webResult?.failed == true
              ? 'Card payment failed.'
              : 'Card payment cancelled.';
          _isFailed = webResult?.failed == true;
          _failedReference =
              webResult?.failed == true ? checkout.orderReference : null;
        });
        if (webResult?.failed == true) {
          widget.onFailed?.call(
            CtechPayCardHostedResult(
              status: CtechPayPaymentStatus.failed,
              orderReference: checkout.orderReference,
              rawResponse: {'final_url': webResult?.url},
              finalUrl: webResult?.url,
              message: 'Card payment failed.',
            ),
          );
        } else {
          widget.onCancelled?.call();
        }
        return;
      }

      setState(() {
        _message = 'Checking card payment status by reference...';
      });

      final result = await widget.client.cards.pollHostedStatus(
        orderReference: checkout.orderReference,
        finalUrl: webResult.url,
        interval: const Duration(seconds: 2),
        timeout: const Duration(seconds: 20),
        maxAttempts: 5,
        shouldContinue: () => mounted && !_isCancelled,
        onPoll: (_) {
          if (mounted) {
            setState(
              () => _message =
                  'Still checking card status for ${checkout.orderReference}...',
            );
          }
        },
      );

      if (!mounted) return;
      if (result.status == CtechPayPaymentStatus.cancelled || _isCancelled) {
        return;
      }

      setState(() {
        _isProcessing = false;
        _message = _hostedCardResultMessage(result);
      });

      if (result.isCompleted) {
        setState(() {
          _isComplete = true;
          _isFailed = false;
          _completedReference = result.orderReference;
          _message = result.message ?? 'Payment completed successfully.';
        });
        widget.onCardCompleted?.call(
          CtechPayCardPaymentResult(
            status: CtechPayPaymentStatus.completed,
            orderReference: result.orderReference,
            paymentReference: '',
            gatewayState: result.rawResponse['status']?.toString(),
            rawResponse: result.rawResponse,
            message: result.message,
          ),
        );
        return;
      }

      setState(() {
        _isFailed = true;
        _isComplete = false;
        _failedReference = result.orderReference;
        _message = _hostedCardResultMessage(result);
      });
      widget.onFailed?.call(result);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isProcessing = false;
        _isFailed = true;
        _isComplete = false;
        _message = error is CtechPayException
            ? error.message
            : 'Card checkout could not be started.';
      });
      widget.onFailed?.call(error);
    }
  }

  String _hostedCardResultMessage(CtechPayCardHostedResult result) {
    if (result.isCompleted) {
      return result.message ?? 'Payment completed successfully.';
    }

    if (result.isFailed) {
      return result.message ??
          'Card payment failed. Please try another card or payment method.';
    }

    if (result.status == CtechPayPaymentStatus.timedOut) {
      return result.message ??
          'Card payment is still pending. Please check the transaction status before retrying.';
    }

    if (result.status == CtechPayPaymentStatus.cancelled) {
      return result.message ?? 'Card payment was cancelled.';
    }

    return result.message ?? 'Card payment is still being processed.';
  }

  bool _isValidAirtelNumber(String value) {
    final normalized = value.replaceAll(RegExp(r'\D'), '');
    final withoutCountry =
        normalized.startsWith('265') ? normalized.substring(3) : normalized;
    return RegExp(r'^(99|98|88)\d{7}$').hasMatch(withoutCountry);
  }

  void _cancel() {
    _isCancelled = true;
    if (mounted) {
      setState(() {
        _isProcessing = false;
        _message = 'Payment cancelled.';
      });
    }
    widget.onCancelled?.call();
    Navigator.of(context).maybePop();
  }

  void _resetFailure() {
    setState(() {
      _isFailed = false;
      _isComplete = false;
      _isProcessing = false;
      _failedReference = null;
      _completedReference = null;
      _message = null;
    });
  }

  ButtonStyle _cancelButtonStyle() {
    return OutlinedButton.styleFrom(
      foregroundColor: _ctechInk,
      minimumSize: const Size.fromHeight(50),
      side: const BorderSide(color: _ctechLine),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
  }
}

class _MethodSelector extends StatelessWidget {
  const _MethodSelector({
    required this.selected,
    required this.enableCard,
    required this.onChanged,
  });

  final CtechPayMethod selected;
  final bool enableCard;
  final ValueChanged<CtechPayMethod>? onChanged;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth < 390;
        final tiles = [
          _MethodTile(
            label: 'Airtel Money',
            subtitle: 'Approve on phone',
            assetPath: 'assets/images/airtel-money.webp',
            color: _airtelRed,
            isSelected: selected == CtechPayMethod.airtelMoney,
            onTap: onChanged == null
                ? null
                : () => onChanged!(CtechPayMethod.airtelMoney),
          ),
          _MethodTile(
            label: 'Visa / Mastercard',
            subtitle: 'Secure card checkout',
            assetPath: 'assets/images/cards.png',
            color: _ctechGreen,
            isSelected: selected == CtechPayMethod.card,
            onTap: enableCard && onChanged != null
                ? () => onChanged!(CtechPayMethod.card)
                : null,
          ),
        ];

        if (isNarrow) {
          return Column(
            children: [
              tiles[0],
              const SizedBox(height: 12),
              tiles[1],
            ],
          );
        }

        return Row(
          children: [
            Expanded(child: tiles[0]),
            const SizedBox(width: 12),
            Expanded(child: tiles[1]),
          ],
        );
      },
    );
  }
}

class _MethodTile extends StatelessWidget {
  const _MethodTile({
    required this.label,
    required this.subtitle,
    required this.assetPath,
    required this.color,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final String subtitle;
  final String assetPath;
  final Color color;
  final bool isSelected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSelected ? color.withValues(alpha: 0.08) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? color : _ctechLine,
            width: isSelected ? 1.6 : 1,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: color.withValues(alpha: 0.14),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  ),
                ]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 54,
              height: 42,
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: color.withValues(alpha: 0.12)),
              ),
              child: Image.asset(
                assetPath,
                package: 'ctechpay',
                fit: BoxFit.contain,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              label,
              style: const TextStyle(
                color: _ctechInk,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: const TextStyle(color: _ctechMuted, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _ctechLine),
        boxShadow: [
          BoxShadow(
            color: _ctechDeepBlue.withValues(alpha: 0.08),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Padding(padding: const EdgeInsets.all(16), child: child),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _ctechLine),
      ),
      child: Text(message, style: const TextStyle(color: _ctechDeepBlue)),
    );
  }
}

class _CompletionPanel extends StatelessWidget {
  const _CompletionPanel({
    required this.message,
    required this.reference,
    required this.onClose,
  });

  final String message;
  final String? reference;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: _ctechGreen.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_circle,
                color: _ctechGreen,
                size: 54,
              ),
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Payment Completed',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _ctechInk,
              fontSize: 22,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _ctechMuted),
          ),
          if (reference != null && reference!.trim().isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _ctechMist,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _ctechLine),
              ),
              child: Column(
                children: [
                  const Text(
                    'Reference',
                    style: TextStyle(
                      color: _ctechMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    reference!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: _ctechInk,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 20),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: _ctechBlue,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: onClose,
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

class _FailedPanel extends StatelessWidget {
  const _FailedPanel({
    required this.message,
    required this.reference,
    required this.onRetry,
    required this.onClose,
  });

  final String message;
  final String? reference;
  final VoidCallback onRetry;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: _airtelRed.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.cancel,
                color: _airtelRed,
                size: 54,
              ),
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Payment Failed',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _ctechInk,
              fontSize: 22,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _ctechMuted),
          ),
          if (reference != null && reference!.trim().isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF1F2),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFECACA)),
              ),
              child: Column(
                children: [
                  const Text(
                    'Reference',
                    style: TextStyle(
                      color: _ctechMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    reference!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: _ctechInk,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 20),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: _ctechBlue,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: onRetry,
            child: const Text('Try Again'),
          ),
          const SizedBox(height: 10),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: _ctechInk,
              minimumSize: const Size.fromHeight(50),
              side: const BorderSide(color: _ctechLine),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: onClose,
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

class _CheckoutHeader extends StatelessWidget {
  const _CheckoutHeader({
    required this.title,
    required this.amount,
    required this.currency,
    required this.reference,
  });

  final String title;
  final num amount;
  final String currency;
  final String? reference;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_ctechDeepBlue, _ctechBlue],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: _ctechDeepBlue.withValues(alpha: 0.20),
            blurRadius: 24,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 88,
            height: 58,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.center,
            child: Image.asset(
              'assets/images/ctechpay.png',
              package: 'ctechpay',
              fit: BoxFit.contain,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            title,
            style: theme.textTheme.titleLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Secure payment powered by CtechPay',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 22),
          Text(
            '$currency ${amount.toStringAsFixed(2)}',
            style: theme.textTheme.headlineMedium?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w900,
            ),
          ),
          if (reference != null && reference!.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
              ),
              child: Text(
                'Reference: $reference',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
