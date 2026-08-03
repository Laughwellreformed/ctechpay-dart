# Changelog

All notable changes to the CtechPay Flutter SDK will be documented in this file.

## 0.1.0 - 2026-07-20

- Initial Flutter and Dart SDK release.
- Added `CtechPayClient` for authenticated CtechPay API requests.
- Added Airtel Money payment initiation, status checks, transaction details, reference lookup, and `payAndPoll`.
- Added in-app card checkout using CtechPay hosted card payment pages.
- Added hosted card status polling by `order_reference`.
- Added responsive `CtechPayCheckoutPage` with CtechPay, Airtel Money, and card assets.
- Added packaged WebView checkout page for card payments.
- Added example Flutter app covering checkout, Airtel, card, status checks, and raw API requests.

## 0.1.1

- Fixed Airtel Money checkout handling so pending or cancelled prompts no longer show as completed.
- Improved Airtel polling status detection for pending, failed, and successful transactions.