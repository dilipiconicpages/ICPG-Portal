import '../../../core/network/api_response.dart';

class LookupOption {
  const LookupOption({
    required this.id,
    required this.name,
    this.extra = const {},
  });

  final int id;
  final String name;
  final Map<String, dynamic> extra;

  factory LookupOption.fromJson(Map<String, dynamic> json) {
    return LookupOption(
      id: asInt(json['id']),
      name: asString(
        json['name'] ?? json['title'] ?? json['company_name'] ?? json['label'],
        fallback: 'Item',
      ),
      extra: json,
    );
  }
}

class AdminLookups {
  const AdminLookups({
    this.enums = const {},
    this.customers = const [],
    this.staff = const [],
    this.projects = const [],
    this.brands = const [],
    this.services = const [],
    this.expenseCategories = const [],
  });

  final Map<String, dynamic> enums;
  final List<LookupOption> customers;
  final List<LookupOption> staff;
  final List<LookupOption> projects;
  final List<LookupOption> brands;
  final List<LookupOption> services;
  final List<LookupOption> expenseCategories;

  factory AdminLookups.fromJson(Map<String, dynamic> json) {
    return AdminLookups(
      enums: asMap(json['enums']),
      customers: asMapList(json['customers']).map(LookupOption.fromJson).toList(),
      staff: asMapList(json['staff']).map(LookupOption.fromJson).toList(),
      projects: asMapList(json['projects']).map(LookupOption.fromJson).toList(),
      brands: asMapList(json['brands']).map(LookupOption.fromJson).toList(),
      services: asMapList(json['services']).map(LookupOption.fromJson).toList(),
      expenseCategories: asMapList(
        json['expense_categories'] ?? json['categories'],
      ).map(LookupOption.fromJson).toList(),
    );
  }
}

class CustomerModel {
  const CustomerModel({
    required this.id,
    required this.name,
    this.email,
    this.phone,
    this.companyName,
    this.address,
    this.status,
    this.raw = const {},
  });

  final int id;
  final String name;
  final String? email;
  final String? phone;
  final String? companyName;
  final String? address;
  final String? status;
  final Map<String, dynamic> raw;

  factory CustomerModel.fromJson(Map<String, dynamic> json) {
    return CustomerModel(
      id: asInt(json['id']),
      name: asString(json['name'] ?? json['company_name'], fallback: 'Customer'),
      email: asNullableString(json['email']),
      phone: asNullableString(json['phone']),
      companyName: asNullableString(json['company_name']),
      address: asNullableString(json['address']),
      status: asNullableString(json['status']),
      raw: json,
    );
  }
}

class InvoicePaymentModel {
  const InvoicePaymentModel({
    required this.id,
    required this.amount,
    this.paymentDate,
    this.method,
    this.reference,
  });

  final int id;
  final double amount;
  final String? paymentDate;
  final String? method;
  final String? reference;

  factory InvoicePaymentModel.fromJson(Map<String, dynamic> json) {
    return InvoicePaymentModel(
      id: asInt(json['id']),
      amount: asDouble(json['amount']),
      paymentDate: asNullableString(json['payment_date'] ?? json['paid_at'] ?? json['created_at']),
      method: asNullableString(json['method'] ?? json['payment_method']),
      reference: asNullableString(json['reference'] ?? json['transaction_id']),
    );
  }
}

class InvoiceModel {
  const InvoiceModel({
    required this.id,
    required this.invoiceNumber,
    required this.status,
    required this.totalAmount,
    this.paidAmount = 0,
    this.dueAmount = 0,
    this.customerName,
    this.customerId,
    this.issueDate,
    this.dueDate,
    this.notes,
    this.payments = const [],
  });

  final int id;
  final String invoiceNumber;
  final String status;
  final double totalAmount;
  final double paidAmount;
  final double dueAmount;
  final String? customerName;
  final int? customerId;
  final String? issueDate;
  final String? dueDate;
  final String? notes;
  final List<InvoicePaymentModel> payments;

  factory InvoiceModel.fromJson(Map<String, dynamic> json) {
    final customer = asMap(json['customer'] ?? json['client']);
    final total = asDouble(
      json['total'] ?? json['total_amount'] ?? json['amount'],
    );
    final paid = asDouble(json['paid_amount'] ?? json['amount_paid']);
    return InvoiceModel(
      id: asInt(json['id']),
      invoiceNumber: asString(
        json['invoice_number'] ?? json['number'] ?? '#${json['id']}',
      ),
      status: asString(json['status'], fallback: 'draft'),
      totalAmount: total,
      paidAmount: paid,
      dueAmount: json.containsKey('due_amount')
          ? asDouble(json['due_amount'])
          : (total - paid).clamp(0, double.infinity),
      customerName: asNullableString(
        customer['name'] ?? customer['company_name'] ?? json['customer_name'],
      ),
      customerId: asNullableInt(json['customer_id'] ?? customer['id']),
      issueDate: asNullableString(json['issue_date'] ?? json['created_at']),
      dueDate: asNullableString(json['due_date']),
      notes: asNullableString(json['notes']),
      payments: asMapList(json['payments'])
          .map(InvoicePaymentModel.fromJson)
          .toList(),
    );
  }
}

class ContentMediaModel {
  const ContentMediaModel({
    required this.id,
    required this.fileName,
    this.url,
    this.mimeType,
  });

  final int id;
  final String fileName;
  final String? url;
  final String? mimeType;

  factory ContentMediaModel.fromJson(Map<String, dynamic> json) {
    return ContentMediaModel(
      id: asInt(json['id']),
      fileName: asString(
        json['file_name'] ?? json['name'] ?? json['original_name'],
        fallback: 'media_${json['id']}',
      ),
      url: asNullableString(json['url'] ?? json['file_url'] ?? json['path']),
      mimeType: asNullableString(json['mime_type'] ?? json['type']),
    );
  }
}

class ContentPostModel {
  const ContentPostModel({
    required this.id,
    required this.title,
    required this.status,
    this.platform,
    this.caption,
    this.scheduledAt,
    this.brandName,
    this.media = const [],
  });

  final int id;
  final String title;
  final String status;
  final String? platform;
  final String? caption;
  final String? scheduledAt;
  final String? brandName;
  final List<ContentMediaModel> media;

  factory ContentPostModel.fromJson(Map<String, dynamic> json) {
    final brand = asMap(json['brand'] ?? json['customer']);
    return ContentPostModel(
      id: asInt(json['id']),
      title: asString(json['title'] ?? json['topic'], fallback: 'Content Post'),
      status: asString(json['status'], fallback: 'draft'),
      platform: asNullableString(json['platform'] ?? json['channel']),
      caption: asNullableString(json['caption'] ?? json['content'] ?? json['body']),
      scheduledAt: asNullableString(json['scheduled_at'] ?? json['publish_at']),
      brandName: asNullableString(brand['name'] ?? json['brand_name']),
      media: asMapList(json['media'] ?? json['attachments'])
          .map(ContentMediaModel.fromJson)
          .toList(),
    );
  }
}

