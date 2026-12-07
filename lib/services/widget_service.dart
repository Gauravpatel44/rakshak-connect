import 'package:flutter/widgets.dart';
import 'package:home_widget/home_widget.dart';
import 'package:provider/provider.dart';
import '../constants/app_routes.dart';
import '../main.dart';
import '../models/contact_model.dart';
import '../providers/auth_provider.dart';
import '../providers/contact_provider.dart';

/// Service to handle Android Home Screen Widget updates and 1-tap quick actions
class WidgetService {
  static final WidgetService _instance = WidgetService._internal();
  factory WidgetService() => _instance;
  WidgetService._internal();

  static const String _androidWidgetName = 'SosWidgetProvider';

  Uri? _pendingWidgetUri;

  Uri? get pendingWidgetUri => _pendingWidgetUri;

  /// Returns and clears the pending widget launch URI (one-shot read on startup)
  Uri? consumePendingWidgetUri() {
    final u = _pendingWidgetUri;
    _pendingWidgetUri = null;
    return u;
  }

  /// Initialize HomeWidget listeners for 1-tap deep links
  Future<void> initialize() async {
    try {
      // 1. Check if the app was launched by clicking the widget from terminated state
      final initialUri = await HomeWidget.initiallyLaunchedFromHomeWidget();
      if (initialUri != null) {
        _pendingWidgetUri = initialUri;
        _handleWidgetUri(initialUri);
      }

      // 2. Listen for clicks when the app is already in background / running
      HomeWidget.widgetClicked.listen((uri) {
        if (uri != null) {
          _handleWidgetUri(uri);
        }
      });
    } catch (e) {
      debugPrint('⚠️ WidgetService: Failed to initialize HomeWidget: $e');
    }
  }

  /// Update widget status display on the home screen and cache emergency metadata for instant native SOS
  Future<void> updateWidgetData({
    int contactCount = 0,
    String? userName,
    List<String>? contactPhones,
    String? lastLocation,
  }) async {
    try {
      final statusText = contactCount > 0
          ? '● $contactCount Contact${contactCount > 1 ? 's' : ''} Ready'
          : '● Set Up Contacts';

      await HomeWidget.saveWidgetData<String>('widget_status_text', statusText);

      if (userName != null && userName.isNotEmpty) {
        await HomeWidget.saveWidgetData<String>('widget_user_name', userName);
      }
      if (contactPhones != null && contactPhones.isNotEmpty) {
        await HomeWidget.saveWidgetData<String>(
          'widget_contact_phones',
          contactPhones.join(','),
        );
      }
      if (lastLocation != null && lastLocation.isNotEmpty) {
        await HomeWidget.saveWidgetData<String>(
          'widget_last_location',
          lastLocation,
        );
      }

      await HomeWidget.updateWidget(
        name: _androidWidgetName,
        androidName: _androidWidgetName,
      );
    } catch (e) {
      debugPrint('⚠️ WidgetService: Failed to update widget data: $e');
    }
  }

  /// Handle deep-link URI dispatched by the Home Screen widget buttons
  void _handleWidgetUri(Uri uri) {
    debugPrint('📱 WidgetService: Received widget launch URI: $uri');

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final navState = RakshakConnectApp.navigatorKey.currentState;
      if (navState == null) {
        // App is still mounting initial route — preserve URI for SplashScreen to consume
        _pendingWidgetUri = uri;
        return;
      }
      _pendingWidgetUri = null;

      final host = uri.host.toLowerCase();
      final scheme = uri.scheme.toLowerCase();

      if (scheme == 'rakshak') {
        switch (host) {
          case 'sos':
            final ctx = RakshakConnectApp.navigatorKey.currentContext;
            final auth = ctx?.read<AppAuthProvider>();
            final contactProvider = ctx?.read<ContactProvider>();
            final contacts = contactProvider?.contacts ?? <ContactModel>[];

            navState.pushNamed(
              AppRoutes.sosAlert,
              arguments: {
                'userId': auth?.user?.uid ?? '',
                'userName': auth?.user?.name ?? 'User',
                'contacts': contacts,
              },
            );
            break;

          case 'siren':
            navState.pushNamed(AppRoutes.siren);
            break;

          case 'fake_call':
            navState.pushNamed(
              AppRoutes.fakeCallIncoming,
              arguments: {
                'name': 'Mom',
                'phone': '+91 98765 43210',
                'answered': false,
              },
            );
            break;

          default:
            break;
        }
      }
    });
  }
}
