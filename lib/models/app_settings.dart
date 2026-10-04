import '../core/config/app_config.dart';

class AppSettings {
  final dynamic id;
  final bool paymentsEnabled;
  final bool adsEnabled;
  final double pricePerScheme;
  final String currency;
  final String? mpesaPaybill;
  final String? supportPhone;
  final String? supportEmail;

  AppSettings({
    this.id,
    this.paymentsEnabled = false,
    this.adsEnabled = false,
    this.pricePerScheme = 100.0,
    this.currency = 'KES',
    this.mpesaPaybill,
    this.supportPhone,
    this.supportEmail = AppConfig.supportEmail,
  });

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    return AppSettings(
      id: json['id'],
      paymentsEnabled: json['payments_enabled'] as bool? ?? false,
      adsEnabled: json['ads_enabled'] as bool? ?? false,
      pricePerScheme: (json['price_per_scheme'] as num?)?.toDouble() ?? 100.0,
      currency: json['currency'] as String? ?? 'KES',
      mpesaPaybill: json['mpesa_paybill'] as String?,
      supportPhone: json['support_phone'] as String?,
      supportEmail: json['support_email'] as String? ?? AppConfig.supportEmail,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{
      'payments_enabled': paymentsEnabled,
      'ads_enabled': adsEnabled,
      'price_per_scheme': pricePerScheme,
      'mpesa_paybill': mpesaPaybill,
      'support_phone': supportPhone,
      'support_email': supportEmail,
    };
    if (id != null) {
      map['id'] = id;
    }
    return map;
  }

  AppSettings copyWith({
    dynamic id,
    bool? paymentsEnabled,
    bool? adsEnabled,
    double? pricePerScheme,
    String? currency,
    String? mpesaPaybill,
    String? supportPhone,
    String? supportEmail,
  }) {
    return AppSettings(
      id: id ?? this.id,
      paymentsEnabled: paymentsEnabled ?? this.paymentsEnabled,
      adsEnabled: adsEnabled ?? this.adsEnabled,
      pricePerScheme: pricePerScheme ?? this.pricePerScheme,
      currency: currency ?? this.currency,
      mpesaPaybill: mpesaPaybill ?? this.mpesaPaybill,
      supportPhone: supportPhone ?? this.supportPhone,
      supportEmail: supportEmail ?? this.supportEmail,
    );
  }
}

