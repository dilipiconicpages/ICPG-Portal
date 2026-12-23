import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/network/api_response.dart';
import '../../../core/widgets/file_helpers.dart';
import '../../admin/domain/admin_models.dart';
import '../../staff/domain/staff_models.dart';
import '../domain/client_models.dart';

final clientRepositoryProvider = Provider<ClientRepository>(
  (ref) => ClientRepository(ref.watch(apiClientProvider)),
);

class ClientRepository {
  ClientRepository(this._apiClient);

  final ApiClient _apiClient;

  // Onboarding & Profile
  Future<ClientOnboardingData> getOnboarding() async {
    final data = await _apiClient.get(ApiEndpoints.clientOnboarding);
    return ClientOnboardingData.fromJson(asMap(data));
  }

  Future<String?> uploadOnboardingLogo(PickedFileInfo file) async {
    final form = FormData.fromMap({
      'logo': await file.toMultipartFile(),
    });
    final data = await _apiClient.postMultipart(
      ApiEndpoints.clientOnboardingLogo,
      formData: form,
    );
    final map = asMap(data);
    return asNullableString(map['logo_url'] ?? map['url'] ?? map['logo']);
  }

  Future<void> submitOnboarding({
    required String companyName,
    String? industry,
    String? website,
    String? phone,
    String? address,
    String? brandGuidelines,
    String? targetAudience,
  }) =>
      _apiClient.post(
        ApiEndpoints.clientOnboarding,
        data: {
          'company_name': companyName,
          if (industry != null && industry.isNotEmpty) 'industry': industry,
          if (website != null && website.isNotEmpty) 'website': website,
          if (phone != null && phone.isNotEmpty) 'phone': phone,
          if (address != null && address.isNotEmpty) 'address': address,
          if (brandGuidelines != null && brandGuidelines.isNotEmpty)
            'brand_guidelines': brandGuidelines,
          if (targetAudience != null && targetAudience.isNotEmpty)
            'target_audience': targetAudience,
        },
      );

  Future<void> updateClientProfile({
    required String companyName,
    String? phone,
    String? website,
    String? address,
  }) =>
      _apiClient.put(
        ApiEndpoints.clientProfile,
        data: {
          'company_name': companyName,
          'phone': ?phone,
          'website': ?website,
          'address': ?address,
        },
      );

  // Portal
  Future<ClientOverviewData> getOverview() async {
    final data = await _apiClient.get(ApiEndpoints.clientOverview);
    return ClientOverviewData.fromJson(asMap(data));
  }

  Future<List<ProjectModel>> getProjects() async {
    final data = await _apiClient.get(ApiEndpoints.clientProjects);
    return extractMapList(
      data,
      keys: const ['projects', 'items', 'data'],
    ).map(ProjectModel.fromJson).toList();
  }

  Future<ProjectModel> getProject(int id) async {
    final data = await _apiClient.get(ApiEndpoints.clientProject(id));
    final map = asMap(data);
    return ProjectModel.fromJson(
      map['project'] is Map ? asMap(map['project']) : map,
    );
  }

  Future<List<InvoiceModel>> getInvoices() async {
    final data = await _apiClient.get(ApiEndpoints.clientInvoices);
    return extractMapList(
      data,
      keys: const ['invoices', 'items', 'data'],
    ).map(InvoiceModel.fromJson).toList();
  }

  Future<InvoiceModel> getInvoice(int id) async {
    final data = await _apiClient.get(ApiEndpoints.clientInvoice(id));
    final map = asMap(data);
    return InvoiceModel.fromJson(
      map['invoice'] is Map ? asMap(map['invoice']) : map,
    );
  }

  Future<List<ContentPostModel>> getContent() async {
    final data = await _apiClient.get(ApiEndpoints.clientContent);
    return extractMapList(
      data,
      keys: const ['posts', 'content', 'items', 'data'],
    ).map(ContentPostModel.fromJson).toList();
  }

  Future<ContentPostModel> getContentPost(int id) async {
    final data = await _apiClient.get(ApiEndpoints.clientContentPost(id));
    final map = asMap(data);
    return ContentPostModel.fromJson(
      map['post'] is Map ? asMap(map['post']) : map,
    );
  }

  Future<ContentMediaModel> getMedia(int mediaId) async {
    final data = await _apiClient.get(ApiEndpoints.clientMedia(mediaId));
    return ContentMediaModel.fromJson(asMap(data));
  }
}

