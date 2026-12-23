import '../../../core/network/api_response.dart';
import '../../staff/domain/staff_models.dart';

class ClientOnboardingData {
  const ClientOnboardingData({
    this.companyName = '',
    this.industry = '',
    this.website = '',
    this.phone = '',
    this.address = '',
    this.brandGuidelines = '',
    this.targetAudience = '',
    this.logoUrl,
    this.isComplete = false,
  });

  final String companyName;
  final String industry;
  final String website;
  final String phone;
  final String address;
  final String brandGuidelines;
  final String targetAudience;
  final String? logoUrl;
  final bool isComplete;

  factory ClientOnboardingData.fromJson(Map<String, dynamic> json) {
    final profile = asMap(json['profile'] ?? json['client'] ?? json);
    return ClientOnboardingData(
      companyName: asString(profile['company_name'] ?? profile['name']),
      industry: asString(profile['industry']),
      website: asString(profile['website']),
      phone: asString(profile['phone']),
      address: asString(profile['address']),
      brandGuidelines: asString(
        profile['brand_guidelines'] ?? profile['notes'],
      ),
      targetAudience: asString(profile['target_audience']),
      logoUrl: asNullableString(
        profile['logo_url'] ?? profile['logo'] ?? json['logo_url'],
      ),
      isComplete: asBool(
        json['onboarding_complete'] ?? profile['onboarding_complete'],
      ),
    );
  }
}

class ClientOverviewData {
  const ClientOverviewData({
    required this.kpis,
    this.recentUpdates = const [],
  });

  final List<KpiMetric> kpis;
  final List<ProjectUpdateModel> recentUpdates;

  factory ClientOverviewData.fromJson(Map<String, dynamic> json) {
    final kpis = <KpiMetric>[];
    final summary = asMap(json['summary'] ?? json['stats'] ?? json);
    summary.forEach((key, value) {
      if (value is num || value is String) {
        final label = key
            .replaceAll('_', ' ')
            .split(' ')
            .where((w) => w.isNotEmpty)
            .map((w) => w[0].toUpperCase() + w.substring(1))
            .join(' ');
        kpis.add(KpiMetric(label: label, value: value.toString()));
      }
    });

    return ClientOverviewData(
      kpis: kpis.take(8).toList(),
      recentUpdates: asMapList(
        json['recent_updates'] ?? json['updates'],
      ).map(ProjectUpdateModel.fromJson).toList(),
    );
  }
}

