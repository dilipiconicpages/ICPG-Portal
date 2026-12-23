import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/env.dart';
import '../../../core/network/api_response.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/widgets/file_helpers.dart';
import '../../auth/presentation/auth_provider.dart';
import '../data/client_repository.dart';

class ClientOnboardingScreen extends ConsumerStatefulWidget {
  const ClientOnboardingScreen({super.key});

  @override
  ConsumerState<ClientOnboardingScreen> createState() =>
      _ClientOnboardingScreenState();
}

class _ClientOnboardingScreenState
    extends ConsumerState<ClientOnboardingScreen> {
  int _step = 0;
  bool _loading = true;
  bool _submitting = false;
  bool _uploadingLogo = false;
  String? _error;
  String? _logoUrl;

  final _companyCtrl = TextEditingController();
  final _industryCtrl = TextEditingController();
  final _websiteCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _audienceCtrl = TextEditingController();
  final _guidelinesCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadExisting();
  }

  @override
  void dispose() {
    _companyCtrl.dispose();
    _industryCtrl.dispose();
    _websiteCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _audienceCtrl.dispose();
    _guidelinesCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadExisting() async {
    try {
      final data = await ref.read(clientRepositoryProvider).getOnboarding();
      if (!mounted) return;
      _companyCtrl.text = data.companyName;
      _industryCtrl.text = data.industry;
      _websiteCtrl.text = data.website;
      _phoneCtrl.text = data.phone;
      _addressCtrl.text = data.address;
      _audienceCtrl.text = data.targetAudience;
      _guidelinesCtrl.text = data.brandGuidelines;
      _logoUrl = data.logoUrl;
    } catch (_) {
      // Allow user to fill fresh onboarding even if prefill fails.
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _uploadLogo() async {
    final file = await FileHelpers.showMediaSourceSheet(
      context,
      allowDocuments: false,
    );
    if (file == null || !mounted) return;
    setState(() {
      _uploadingLogo = true;
      _error = null;
    });
    try {
      final url =
          await ref.read(clientRepositoryProvider).uploadOnboardingLogo(file);
      if (mounted) {
        setState(() => _logoUrl = url);
        showAppSnackBar(context, 'Logo uploaded.');
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.detailedMessage);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _uploadingLogo = false);
    }
  }

  Future<void> _submit() async {
    if (_companyCtrl.text.trim().isEmpty) {
      setState(() {
        _step = 0;
        _error = 'Company name is required.';
      });
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await ref.read(clientRepositoryProvider).submitOnboarding(
            companyName: _companyCtrl.text.trim(),
            industry: _industryCtrl.text.trim(),
            website: _websiteCtrl.text.trim(),
            phone: _phoneCtrl.text.trim(),
            address: _addressCtrl.text.trim(),
            targetAudience: _audienceCtrl.text.trim(),
            brandGuidelines: _guidelinesCtrl.text.trim(),
          );
      await ref.read(authProvider.notifier).markOnboardingComplete();
      if (mounted) {
        showAppSnackBar(context, 'Onboarding complete! Welcome to ICPG Portal.');
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.detailedMessage);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Client Onboarding'),
        actions: [
          TextButton(
            onPressed: () => ref.read(authProvider.notifier).logout(),
            child: const Text('Sign Out'),
          ),
        ],
      ),
      body: _loading
          ? const LoadingView(message: 'Loading onboarding form...')
          : Column(
              children: [
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: FormErrorBanner(message: _error),
                  ),
                Expanded(
                  child: Stepper(
                    currentStep: _step,
                    onStepContinue: () {
                      if (_step < 2) {
                        setState(() => _step += 1);
                      } else {
                        _submit();
                      }
                    },
                    onStepCancel: () {
                      if (_step > 0) setState(() => _step -= 1);
                    },
                    controlsBuilder: (context, details) => Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: Row(
                        children: [
                          Expanded(
                            child: FilledButton(
                              onPressed:
                                  _submitting ? null : details.onStepContinue,
                              child: _submitting && _step == 2
                                  ? const SizedBox(
                                      height: 20,
                                      width: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : Text(_step == 2 ? 'Complete Setup' : 'Next'),
                            ),
                          ),
                          if (_step > 0) ...[
                            const SizedBox(width: 10),
                            OutlinedButton(
                              onPressed: details.onStepCancel,
                              child: const Text('Back'),
                            ),
                          ],
                        ],
                      ),
                    ),
                    steps: [
                      Step(
                        title: const Text('Company Profile'),
                        isActive: _step >= 0,
                        content: Column(
                          children: [
                            TextFormField(
                              controller: _companyCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Company / Brand Name *',
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextFormField(
                              controller: _industryCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Industry',
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextFormField(
                              controller: _phoneCtrl,
                              keyboardType: TextInputType.phone,
                              decoration: const InputDecoration(
                                labelText: 'Contact Phone',
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextFormField(
                              controller: _websiteCtrl,
                              keyboardType: TextInputType.url,
                              decoration: const InputDecoration(
                                labelText: 'Website',
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextFormField(
                              controller: _addressCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Business Address',
                              ),
                            ),
                          ],
                        ),
                      ),
                      Step(
                        title: const Text('Brand Logo'),
                        isActive: _step >= 1,
                        content: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (_logoUrl != null && _logoUrl!.isNotEmpty)
                              Container(
                                height: 120,
                                margin: const EdgeInsets.only(bottom: 12),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceMuted,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: AppColors.border),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(14),
                                  child: CachedNetworkImage(
                                    imageUrl: Env.resolveUrl(_logoUrl),
                                    fit: BoxFit.contain,
                                    errorWidget: (_, _, _) => const Icon(
                                      Icons.image_not_supported_outlined,
                                    ),
                                  ),
                                ),
                              ),
                            OutlinedButton.icon(
                              onPressed: _uploadingLogo ? null : _uploadLogo,
                              icon: _uploadingLogo
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.upload_outlined),
                              label: Text(
                                _logoUrl == null
                                    ? 'Upload Company Logo'
                                    : 'Replace Company Logo',
                              ),
                            ),
                          ],
                        ),
                      ),
                      Step(
                        title: const Text('Brand & Goals'),
                        isActive: _step >= 2,
                        content: Column(
                          children: [
                            TextFormField(
                              controller: _audienceCtrl,
                              maxLines: 2,
                              decoration: const InputDecoration(
                                labelText: 'Target Audience',
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextFormField(
                              controller: _guidelinesCtrl,
                              maxLines: 3,
                              decoration: const InputDecoration(
                                labelText: 'Brand Guidelines / Notes',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

