/// Toast notifications.
/// Spec reference: §15.1.6
library;
import '../../../../core/utils/service_locator.dart';

import 'package:flutter/material.dart';
import 'package:toastification/toastification.dart';

import '../../../../core/theme/app_colors.dart';

class AppToast {
  AppToast._();

  static void showSuccess(BuildContext context, String message) {
    _show(
      context,
      message,
      ToastificationType.success,
      AppColors.success,
    );
  }

  static void showError(BuildContext context, String message) {
    _show(
      context,
      message,
      ToastificationType.error,
      AppColors.error,
      duration: const Duration(seconds: 5),
    );
  }

  static void showInfo(BuildContext context, String message) {
    _show(
      context,
      message,
      ToastificationType.info,
      AppColors.info,
    );
  }

  static void _show(
    BuildContext context,
    String message,
    ToastificationType type,
    Color primaryColor, {
    Duration duration = const Duration(seconds: 3),
  }) {
    IconData iconData;
    switch (type) {
      case ToastificationType.success:
        iconData = Icons.check_circle_outline;
        break;
      case ToastificationType.error:
        iconData = Icons.error_outline;
        break;
      case ToastificationType.info:
      case ToastificationType.warning:
      default:
        iconData = Icons.info_outline;
        break;
    }

    toastification.show(
      context: context,
      type: type,
      style: ToastificationStyle.flatColored,
      title: Text(
        message,
        style: const TextStyle(
          color: AppColors.textPrimary,
          fontSize: 14,
        ),
      ),
      icon: Icon(iconData, color: primaryColor),
      autoCloseDuration: duration,
      primaryColor: primaryColor,
      backgroundColor: Colors.white,
      borderRadius: BorderRadius.circular(8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      margin: const EdgeInsets.only(bottom: 24, right: 24),
      showProgressBar: false,
      closeButtonShowType: CloseButtonShowType.none,
      alignment: Alignment.bottomRight,
      animationDuration: const Duration(milliseconds: 300),
    );
  }
}
