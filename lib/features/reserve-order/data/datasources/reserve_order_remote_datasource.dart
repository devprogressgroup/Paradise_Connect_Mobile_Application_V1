import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:progress_group/core/utils/helpers/error_message.dart';
import 'package:progress_group/features/reserve-order/data/models/cara_bayar_model.dart';
import 'package:progress_group/features/reserve-order/data/models/create_reserve_order_result_model.dart';
import 'package:progress_group/features/reserve-order/data/models/customer_options_model.dart';
import 'package:progress_group/features/reserve-order/data/models/reserve_order_customer_data.dart';
import 'package:progress_group/features/reserve-order/data/models/payment_type_model.dart';
import 'package:progress_group/features/reserve-order/data/models/property_virtual_account_model.dart';
import 'package:progress_group/features/reserve-order/data/models/reserve_order_detail_model.dart';
import 'package:progress_group/features/reserve-order/data/models/reserve_order_filter_sales_model.dart';
import 'package:progress_group/features/reserve-order/data/models/reserve_order_list_item_model.dart';
import 'package:progress_group/features/reserve-order/data/models/reserve_status_model.dart';
import 'package:progress_group/features/reserve-order/data/models/select_unit_model.dart';
import 'package:progress_group/features/reserve-order/domain/entities/change_reserve_order_unit_params.dart';
import 'package:progress_group/features/reserve-order/domain/entities/create_reserve_order_params.dart';
import 'package:progress_group/features/reserve-order/domain/entities/edit_reserve_order_params.dart';
import 'package:progress_group/features/reserve-order/domain/entities/resubmit_reserve_order_params.dart';
import 'package:progress_group/features/reserve-order/domain/entities/topup_reserve_order_params.dart';
import 'package:progress_group/features/reserve-order/domain/entities/update_reserve_order_customer_params.dart';

abstract class ReserveOrderRemoteDataSource {
  Future<List<ReserveStatusModel>> getReserveStatuses();
  Future<List<CaraBayarModel>> getCaraBayar();
  Future<ReserveOrderFilterSalesModel> getFilterSales();
  Future<List<String>> getWorkCategory();
  Future<CustomerOptionsModel> getCustomerOptions();
  Future<List<PaymentTypeModel>> getPaymentTypes();
  Future<List<SelectUnitModel>> getSelectUnit({
    required int contactId,
    required int townshipId,
  });
  Future<CreateReserveOrderResultModel> createReserveOrder(
    CreateReserveOrderParams params,
  );
  Future<ReserveOrderListResultModel> getReserveOrderList({
    String? search,
    List<int>? statusReserveIds,
    bool? rejected,
    String? sort,
    List<int>? salesChannelIds,
    List<int>? channelDetailIds,
    List<int>? ownerIds,
    List<int>? salesExecutiveIds,
    List<int>? salesSupervisorIds,
    List<int>? salesManagerIds,
    List<int>? generalManagerIds,
    List<int>? salesTeamIds,
    String? project,
    List<int>? milestoneIds,
    List<int>? approvalIds,
    bool uniqueCustomer = false,
    int page,
    int perPage,
  });
  Future<ReserveOrderDetailModel> getReserveOrderDetail(int reserveOrderId);
  Future<ReserveOrderDetailModel> updateReserveOrderCustomer(
    int reserveOrderId,
    UpdateReserveOrderCustomerParams params,
  );
  Future<ReserveOrderDetailModel> topupReserveOrder(
    int reserveOrderId,
    TopupReserveOrderParams params,
  );
  Future<ReserveOrderDetailModel> sendReserveOrderMessage(
    int reserveOrderId,
    String message, {
    Uint8List? attachmentBytes,
    String? attachmentPath,
    String? attachmentName,
    int? contactAttachmentId,
  });
  Future<ReserveOrderDetailModel> editReserveOrder(
    int reserveOrderId,
    EditReserveOrderParams params,
  );
  Future<ReserveOrderDetailModel> changeReserveOrderUnit(
    int reserveOrderId,
    ChangeReserveOrderUnitParams params,
  );
  Future<({ReserveOrderDetailModel detail, String? message})>
  resubmitReserveOrder(int reserveOrderId, ResubmitReserveOrderParams params);
  Future<void> deleteReserveOrder(int reserveOrderId);
  Future<Map<String, dynamic>> ocrKtp(Uint8List imageBytes, {String? filename});
  Future<Map<String, dynamic>> checkKtp(String custKtp, {String? custName, int? contactId});

  /// Lempar [VirtualAccountException] (membawa `error_code`) kalau gagal.
  Future<PropertyVirtualAccountModel> getPropertyVirtualAccount({
    required int townshipId,
    required int companyId,
    required int propertyId,
  });
}

/// Gagal "Perbaiki Data Customer" yang membawa `error_code` body (mis. `KTP_LOCKED`) — [lockedFields]
/// = `data.locked_fields` (key `customer[...]` yang ditolak). Dilempar hanya kalau body punya error_code.
class ReserveOrderCustomerUpdateException implements Exception {
  final String message;
  final String? errorCode;
  final List<String> lockedFields;

  const ReserveOrderCustomerUpdateException(
    this.message, {
    this.errorCode,
    this.lockedFields = const [],
  });

  @override
  String toString() => message;
}

/// Nilai field sebagaimana dikirim ke server (bool → '1'/'0', sama dgn `customer[...]` di bawah).
String? _wireValue(dynamic value) {
  if (value == null) return null;
  if (value is bool) return value ? '1' : '0';
  return value.toString().trim();
}

/// RO sudah SP ([locked] = `ktp_locked_reason` terisi): buang field KTP/pekerjaan terkunci yang
/// nilainya SAMA dgn data awal — kalau ikut terkirim, server menolak (`KTP_LOCKED`) walau yang
/// diubah hanya NPWP. Field kosong (null) tetap dilewati seperti biasa.
Map<String, dynamic> _withoutUnchangedLockedFields(
  Map<String, dynamic> customer, {
  required bool locked,
  Map<String, dynamic>? original,
}) {
  if (!locked || original == null) return customer;
  final out = Map<String, dynamic>.of(customer);
  for (final key in kKtpLockedCustomerFields) {
    if (!out.containsKey(key)) continue;
    if (_wireValue(out[key]) == _wireValue(original[key])) out.remove(key);
  }
  return out;
}

List<String> _stringList(dynamic value) =>
    value is List ? value.map((e) => e.toString()).toList() : const [];

/// Gagal `GET /property/virtual-account` — [errorCode] = `error_code` body (`VA_NOT_FOUND`,
/// `UNIT_NOT_FOUND`, `VALIDATION`, `AMBIGUOUS_UNIT`), null kalau gagal jaringan/timeout.
class VirtualAccountException implements Exception {
  final String message;
  final String? errorCode;

  const VirtualAccountException(this.message, {this.errorCode});

  @override
  String toString() => message;
}

class ReserveOrderRemoteDataSourceImpl implements ReserveOrderRemoteDataSource {
  final Dio dio;

  ReserveOrderRemoteDataSourceImpl(this.dio);

  @override
  Future<List<ReserveStatusModel>> getReserveStatuses() async {
    try {
      final response = await dio.get('/reserve-order/status');

      if (response.data['status'] == true) {
        final List<dynamic> data = response.data['data'];
        return data.map((json) => ReserveStatusModel.fromJson(json)).toList();
      }

      throw Exception(
        response.data['message'] ?? 'Failed to load reserve statuses',
      );
    } on DioException catch (e) {
      throw Exception(getErrorMessage(e, 'Failed to load reserve statuses'));
    }
  }

  @override
  Future<ReserveOrderFilterSalesModel> getFilterSales() async {
    try {
      final response = await dio.get('/reserve-order/filter-sales');

      // Backend (ApiResponse::successResponse) memakai key `status`, bukan `success`.
      if (response.data['status'] == true) {
        return ReserveOrderFilterSalesModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }

      throw Exception(response.data['message'] ?? 'Gagal memuat pilihan');
    } on DioException catch (e) {
      throw Exception(getErrorMessage(e, 'Gagal memuat pilihan'));
    }
  }

  @override
  Future<List<CaraBayarModel>> getCaraBayar() async {
    try {
      final response = await dio.get('/reserve-order/cara-bayar');

      if (response.data['status'] == true) {
        final List<dynamic> data = response.data['data'];
        return data.map((json) => CaraBayarModel.fromJson(json)).toList();
      }

      throw Exception(response.data['message'] ?? 'Failed to load cara bayar');
    } on DioException catch (e) {
      throw Exception(getErrorMessage(e, 'Failed to load cara bayar'));
    }
  }

  @override
  Future<List<String>> getWorkCategory() async {
    try {
      final response = await dio.get('/reserve-order/work-category');

      if (response.data['status'] == true) {
        final List<dynamic> data = response.data['data'];
        return data.map((e) => e.toString()).toList();
      }

      throw Exception(
        response.data['message'] ?? 'Failed to load work category',
      );
    } on DioException catch (e) {
      throw Exception(getErrorMessage(e, 'Failed to load work category'));
    }
  }


  @override
  Future<CustomerOptionsModel> getCustomerOptions() async {
    try {
      final response = await dio.get('/reserve-order/customer-options');

      if (response.data['status'] == true) {
        return CustomerOptionsModel.fromJson(
          Map<String, dynamic>.from(response.data['data'] as Map),
        );
      }

      throw Exception(
        response.data['message'] ?? 'Failed to load customer options',
      );
    } on DioException catch (e) {
      throw Exception(getErrorMessage(e, 'Failed to load customer options'));
    }
  }

  @override
  Future<List<PaymentTypeModel>> getPaymentTypes() async {
    try {
      final response = await dio.get('/reserve-order/payment-types');

      if (response.data['status'] == true) {
        final List<dynamic> data = response.data['data'];
        return data.map((json) => PaymentTypeModel.fromJson(json)).toList();
      }

      throw Exception(
        response.data['message'] ?? 'Failed to load payment types',
      );
    } on DioException catch (e) {
      throw Exception(getErrorMessage(e, 'Failed to load payment types'));
    }
  }

  @override
  Future<List<SelectUnitModel>> getSelectUnit({
    required int contactId,
    required int townshipId,
  }) async {
    try {
      final response = await dio.get(
        '/reserve-order/select-unit',
        queryParameters: {'contact_id': contactId, 'township_id': townshipId},
      );

      if (response.data['status'] == true) {
        final List<dynamic> data = response.data['data'];
        return data.map((json) => SelectUnitModel.fromJson(json)).toList();
      }

      throw Exception(response.data['message'] ?? 'Failed to load unit');
    } on DioException catch (e) {
      throw Exception(getErrorMessage(e, 'Failed to load unit'));
    }
  }

  @override
  Future<CreateReserveOrderResultModel> createReserveOrder(
    CreateReserveOrderParams params,
  ) async {
    try {
      final response = await dio.post(
        '/reserve-order/create',
        data: _buildFormData(params),
      );

      if (response.data['status'] == true) {
        return CreateReserveOrderResultModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }

      throw Exception(
        response.data['message'] ?? 'Failed to create reserve order',
      );
    } on DioException catch (e) {
      throw Exception(getErrorMessage(e, 'Failed to create reserve order'));
    }
  }

  @override
  Future<ReserveOrderListResultModel> getReserveOrderList({
    String? search,
    List<int>? statusReserveIds,
    bool? rejected,
    String? sort,
    List<int>? salesChannelIds,
    List<int>? channelDetailIds,
    List<int>? ownerIds,
    List<int>? salesExecutiveIds,
    List<int>? salesSupervisorIds,
    List<int>? salesManagerIds,
    List<int>? generalManagerIds,
    List<int>? salesTeamIds,
    String? project,
    List<int>? milestoneIds,
    List<int>? approvalIds,
    bool uniqueCustomer = false,
    int page = 1,
    int perPage = 15,
  }) async {
    try {
      final response = await dio.get(
        '/reserve-order/list',
        queryParameters: {
          if ((search ?? '').isNotEmpty) 'search': search,
          if (statusReserveIds != null && statusReserveIds.isNotEmpty)
            'status_reserve_id': statusReserveIds.join(','),
          if (rejected != null) 'rejected': rejected,
          if (sort != null) 'sort': sort,
          if (salesChannelIds != null && salesChannelIds.isNotEmpty)
            'sales_channel_id': salesChannelIds.join(','),
          if (channelDetailIds != null && channelDetailIds.isNotEmpty)
            'channel_detail_id': channelDetailIds.join(','),
          if (ownerIds != null && ownerIds.isNotEmpty)
            'owner_id': ownerIds.join(','),
          if (salesExecutiveIds != null && salesExecutiveIds.isNotEmpty)
            'sales_executive_id': salesExecutiveIds.join(','),
          if (salesSupervisorIds != null && salesSupervisorIds.isNotEmpty)
            'sales_supervisor_id': salesSupervisorIds.join(','),
          if (salesManagerIds != null && salesManagerIds.isNotEmpty)
            'sales_manager_id': salesManagerIds.join(','),
          if (generalManagerIds != null && generalManagerIds.isNotEmpty)
            'general_manager_id': generalManagerIds.join(','),
          if (salesTeamIds != null && salesTeamIds.isNotEmpty)
            'sales_team_id': salesTeamIds.join(','),
          if ((project ?? '').isNotEmpty) 'project': project,
          // Filter "Progres Akad" (tahap setelah SP) & "Persetujuan" — pilihannya dari `filter_options` response list.
          if (milestoneIds != null && milestoneIds.isNotEmpty)
            'milestone_id': milestoneIds.join(','),
          if (approvalIds != null && approvalIds.isNotEmpty)
            'approval': approvalIds.join(','),
          // Satu baris per customer (RO terbaru tiap customer_id di antara yang lolos filter).
          if (uniqueCustomer) 'unique_customer': 1,
          'page': page,
          'per_page': perPage,
        },
      );

      if (response.data['status'] == true) {
        return ReserveOrderListResultModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }

      throw Exception(
        response.data['message'] ?? 'Failed to load reserve order list',
      );
    } on DioException catch (e) {
      throw Exception(getErrorMessage(e, 'Failed to load reserve order list'));
    }
  }

  @override
  Future<ReserveOrderDetailModel> getReserveOrderDetail(
    int reserveOrderId,
  ) async {
    try {
      print('Fetching reserve order detail for ID: $reserveOrderId');
      final response = await dio.get('/reserve-order/detail/$reserveOrderId');

      if (response.data['status'] == true) {
        return ReserveOrderDetailModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }

      throw Exception(
        response.data['message'] ?? 'Failed to load reserve order detail',
      );
    } on DioException catch (e) {
      throw Exception(
        getErrorMessage(e, 'Failed to load reserve order detail'),
      );
    }
  }

  @override
  Future<ReserveOrderDetailModel> updateReserveOrderCustomer(
    int reserveOrderId,
    UpdateReserveOrderCustomerParams params,
  ) async {
    try {
      final data = <String, dynamic>{};

      final customer = params.customer == null
          ? null
          : _withoutUnchangedLockedFields(
              params.customer!,
              locked: params.ktpLocked,
              original: params.originalCustomer,
            );
      customer?.forEach((key, value) {
        if (value == null) return;
        data['customer[$key]'] = value is bool
            ? (value ? '1' : '0')
            : value.toString();
      });
      // Jawaban kosong dikirim '' (bukan dilewati) — server tetap menerima `questioner` & ikut
      // mengosongkan jawaban yang dihapus user.
      params.questioner?.forEach((name, value) {
        data['questioner[$name]'] = value ?? '';
      });

      void addDocument(String slot, CreateReserveOrderFile? doc) {
        if (doc == null || doc.isEmpty) return;
        if (doc.existingAttachmentId != null) {
          data['documents[$slot][existing_attachment_id]'] =
              doc.existingAttachmentId.toString();
        } else if (doc.bytes != null) {
          data['documents[$slot]'] = MultipartFile.fromBytes(
            doc.bytes!,
            filename: doc.fileName ?? '$slot.jpg',
          );
        }
      }

      addDocument('ktp', params.ktp);
      addDocument('npwp', params.npwp);

      final response = await dio.post(
        '/reserve-order/update/$reserveOrderId',
        data: FormData.fromMap(data),
      );

      if (response.data['status'] == true) {
        return ReserveOrderDetailModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }

      throw Exception(
        response.data['message'] ?? 'Failed to update reserve order',
      );
    } on DioException catch (e) {
      final body = e.response?.data;
      // 422 `error_code` (mis. KTP_LOCKED): bawa `data.locked_fields` ke UI, jangan cuma pesannya.
      if (body is Map && body['error_code'] != null) {
        final payload = body['data'];
        throw ReserveOrderCustomerUpdateException(
          getErrorMessage(e, 'Failed to update reserve order'),
          errorCode: body['error_code'].toString(),
          lockedFields: _stringList(
            payload is Map ? payload['locked_fields'] : null,
          ),
        );
      }
      throw Exception(getErrorMessage(e, 'Failed to update reserve order'));
    }
  }

  @override
  Future<ReserveOrderDetailModel> topupReserveOrder(
    int reserveOrderId,
    TopupReserveOrderParams params,
  ) async {
    try {
      final data = <String, dynamic>{};

      if (params.paymentTypeId != null) {
        data['payment_type_id'] = params.paymentTypeId.toString();
      }
      if ((params.ttsType ?? '').isNotEmpty) {
        data['tts_type'] = params.ttsType;
      }
      if ((params.note ?? '').isNotEmpty) {
        data['note'] = params.note;
      }

      for (var i = 0; i < params.payments.length; i++) {
        final pay = params.payments[i];
        data['payments[$i][payment_method]'] = pay.paymentMethod;
        data['payments[$i][amount]'] = pay.amount.toString();
        if (pay.bankId != null) {
          data['payments[$i][bank_id]'] = pay.bankId.toString();
        }
        if ((pay.bankName ?? '').isNotEmpty) {
          data['payments[$i][bank_name]'] = pay.bankName;
        }
        if ((pay.cardNetwork ?? '').isNotEmpty) {
          data['payments[$i][card_network]'] = pay.cardNetwork;
        }
        if ((pay.referenceNumber ?? '').isNotEmpty) {
          data['payments[$i][reference_number]'] = pay.referenceNumber;
        }
        if (pay.referenceDate != null) {
          data['payments[$i][reference_date]'] = pay.referenceDate!
              .toIso8601String()
              .split('T')
              .first;
        }
        if (pay.proofBytes != null) {
          data['payments[$i][proof]'] = MultipartFile.fromBytes(
            pay.proofBytes!,
            filename: pay.proofFileName ?? 'proof_$i.jpg',
          );
        }
      }

      final response = await dio.post(
        '/reserve-order/topup/$reserveOrderId',
        data: FormData.fromMap(data),
      );

      if (response.data['status'] == true) {
        return ReserveOrderDetailModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }

      throw Exception(
        response.data['message'] ?? 'Failed to submit reserve order topup',
      );
    } on DioException catch (e) {
      throw Exception(
        getErrorMessage(e, 'Failed to submit reserve order topup'),
      );
    }
  }

  @override
  Future<ReserveOrderDetailModel> sendReserveOrderMessage(
    int reserveOrderId,
    String message, {
    Uint8List? attachmentBytes,
    String? attachmentPath,
    String? attachmentName,
    int? contactAttachmentId,
  }) async {
    try {
      final data = <String, dynamic>{
        if (message.isNotEmpty) 'message': message,
        // Attachment yang sudah ada di order ini — backend pakai ulang file-nya & menulis
        // detailnya (Attachment Type, No. TTS, deskripsi, status) di pesan.
        if (contactAttachmentId != null)
          'contact_attachment_id': contactAttachmentId,
      };
      if (attachmentBytes != null) {
        data['attachment'] = MultipartFile.fromBytes(
          attachmentBytes,
          filename: attachmentName ?? 'attachment',
        );
      } else if (attachmentPath != null) {
        data['attachment'] = await MultipartFile.fromFile(
          attachmentPath,
          filename: attachmentName,
        );
      }

      final response = await dio.post(
        '/reserve-order/message/$reserveOrderId',
        data: FormData.fromMap(data),
      );

      if (response.data['status'] == true) {
        return ReserveOrderDetailModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }

      throw Exception(response.data['message'] ?? 'Failed to send message');
    } on DioException catch (e) {
      throw Exception(getErrorMessage(e, 'Failed to send message'));
    }
  }

  @override
  Future<ReserveOrderDetailModel> editReserveOrder(
    int reserveOrderId,
    EditReserveOrderParams params,
  ) async {
    try {
      final data = <String, dynamic>{
        if (params.reserveNote != null) 'reserve_note': params.reserveNote,
        if (params.caraBayarId != null)
          'cara_bayar_id': params.caraBayarId.toString(),
      };

      final response = await dio.post(
        '/reserve-order/edit/$reserveOrderId',
        data: FormData.fromMap(data),
      );

      if (response.data['status'] == true) {
        return ReserveOrderDetailModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }

      throw Exception(
        response.data['message'] ?? 'Failed to edit reserve order',
      );
    } on DioException catch (e) {
      throw Exception(getErrorMessage(e, 'Failed to edit reserve order'));
    }
  }

  @override
  Future<ReserveOrderDetailModel> changeReserveOrderUnit(
    int reserveOrderId,
    ChangeReserveOrderUnitParams params,
  ) async {
    try {
      final response = await dio.post(
        '/reserve-order/unit/$reserveOrderId',
        data: {
          if (params.propertyId != null) 'property_id': params.propertyId,
          if (params.unitMode != null) 'unit_mode': params.unitMode,
          'product_id': params.productId,
          'township_id': params.townshipId,
          'company_id': params.companyId,
        },
      );

      if (response.data['status'] == true) {
        return ReserveOrderDetailModel.fromJson(
          response.data['data'] as Map<String, dynamic>,
        );
      }

      throw Exception(response.data['message'] ?? 'Gagal mengganti unit');
    } on DioException catch (e) {
      throw Exception(getErrorMessage(e, 'Gagal mengganti unit'));
    }
  }

  /// Pengajuan Ulang order Ditolak — sekali kirim: customer, dokumen, unit & TTS (lihat
  /// [ResubmitReserveOrderParams]). Balik detail terbaru + `message` server utk snackbar.
  @override
  Future<({ReserveOrderDetailModel detail, String? message})>
  resubmitReserveOrder(
    int reserveOrderId,
    ResubmitReserveOrderParams params,
  ) async {
    try {
      final data = <String, dynamic>{};
      String ymd(DateTime d) => d.toIso8601String().split('T').first;

      final customer = _withoutUnchangedLockedFields(
        params.customer,
        locked: params.ktpLocked,
        original: params.originalCustomer,
      );
      customer.forEach((key, value) {
        if (value == null) return;
        data['customer[$key]'] = value is bool
            ? (value ? '1' : '0')
            : value.toString();
      });
      if (params.reserveNote != null) data['reserve_note'] = params.reserveNote;
      if (params.reserveDate != null) {
        data['reserve_date'] = ymd(params.reserveDate!);
      }

      void addDocument(String slot, CreateReserveOrderFile? doc) {
        if (doc == null || doc.isEmpty) return;
        if (doc.existingAttachmentId != null) {
          data['documents[$slot][existing_attachment_id]'] =
              doc.existingAttachmentId.toString();
        } else if (doc.bytes != null) {
          data['documents[$slot]'] = MultipartFile.fromBytes(
            doc.bytes!,
            filename: doc.fileName ?? '$slot.jpg',
          );
        }
      }

      addDocument('ktp', params.ktp);
      addDocument('npwp', params.npwp);

      final unit = params.unit;
      if (unit != null) {
        if (unit.propertyId != null) {
          data['unit[property_id]'] = unit.propertyId.toString();
        } else if (unit.unitMode != null) {
          data['unit[unit_mode]'] = unit.unitMode;
        }
        data['unit[product_id]'] = unit.productId.toString();
        data['unit[township_id]'] = unit.townshipId.toString();
        data['unit[company_id]'] = unit.companyId.toString();
      }

      final tts = params.tts;
      if (tts != null) {
        data['tts[reserve_order_tts_id]'] = tts.reserveOrderTtsId.toString();
        if (tts.paymentTypeId != null) {
          data['tts[payment_type_id]'] = tts.paymentTypeId.toString();
        }
        for (var i = 0; i < tts.payments.length; i++) {
          final pay = tts.payments[i];
          final key = 'tts[payments][$i]';
          data['$key[payment_method]'] = pay.paymentMethod;
          data['$key[amount]'] = pay.amount.toString();
          if (pay.bankId != null) data['$key[bank_id]'] = pay.bankId.toString();
          if ((pay.bankName ?? '').isNotEmpty) {
            data['$key[bank_name]'] = pay.bankName;
          }
          if ((pay.cardNetwork ?? '').isNotEmpty) {
            data['$key[card_network]'] = pay.cardNetwork;
          }
          if ((pay.referenceNumber ?? '').isNotEmpty) {
            data['$key[reference_number]'] = pay.referenceNumber;
          }
          if (pay.referenceDate != null) {
            data['$key[reference_date]'] = ymd(pay.referenceDate!);
          }
          if (pay.proofBytes != null) {
            data['$key[proof]'] = MultipartFile.fromBytes(
              pay.proofBytes!,
              filename: pay.proofFileName ?? 'proof_$i.jpg',
            );
          }
        }
        // Key berindeks (bukan `[]`) supaya urutannya pasti — PHP membacanya sbg array yang sama.
        for (var i = 0; i < tts.deleteProofIds.length; i++) {
          data['tts[delete_proof_ids][$i]'] = tts.deleteProofIds[i].toString();
        }
      }

      final response = await dio.post(
        '/reserve-order/resubmit/$reserveOrderId',
        data: FormData.fromMap(data),
      );

      // Kontrak menulis `success`, helper ApiResponse backend memakai `status` — terima keduanya.
      if (response.data['status'] == true || response.data['success'] == true) {
        return (
          detail: ReserveOrderDetailModel.fromJson(
            response.data['data'] as Map<String, dynamic>,
          ),
          message: response.data['message'] as String?,
        );
      }

      throw Exception(
        response.data['message'] ?? 'Gagal mengajukan ulang reserve order',
      );
    } on DioException catch (e) {
      throw Exception(
        getErrorMessage(e, 'Gagal mengajukan ulang reserve order'),
      );
    }
  }

  /// Kuesioner customer — [answers] = `questioner[<name>]` (lihat `ReserveQuestionInputEntity`),
  /// dikirim JSON (bukan FormData) supaya nilai kosong tetap terkirim sbg null.
  @override
  Future<void> deleteReserveOrder(int reserveOrderId) async {
    try {
      final response = await dio.delete('/reserve-order/$reserveOrderId');

      if (response.data['status'] != true) {
        throw Exception(
          response.data['message'] ?? 'Failed to delete reserve order',
        );
      }
    } on DioException catch (e) {
      throw Exception(getErrorMessage(e, 'Failed to delete reserve order'));
    }
  }

  @override
  Future<Map<String, dynamic>> ocrKtp(Uint8List imageBytes, {String? filename}) async {
    try {
      final response = await dio.post(
        '/ocr/ktp',
        data: FormData.fromMap({
          'file': MultipartFile.fromBytes(
            imageBytes,
            filename: filename ?? 'ktp.jpg',
          ),
        }),
      );

      if (response.data['status'] == true) {
        return response.data['data'] as Map<String, dynamic>;
      }

      throw Exception(
        response.data['message'] ?? 'Failed to read KTP data',
      );
    } on DioException catch (e) {
      throw Exception(getErrorMessage(e, 'Failed to read KTP data'));
    }
  }

  /// `GET /reserve-order/check-ktp` — NIK sudah terdaftar atau belum (+ data customer lama utk
  /// isi otomatis). Balik `data` apa adanya: found, name_match, customer, documents, reserve_orders.
  @override
  Future<Map<String, dynamic>> checkKtp(String custKtp, {String? custName, int? contactId}) async {
    try {
      final response = await dio.get(
        '/reserve-order/check-ktp',
        queryParameters: {
          'cust_ktp': custKtp,
          if ((custName ?? '').isNotEmpty) 'cust_name': custName,
          // Popup/isi otomatis mengikuti customer milik OWNER contact ini (bukan user login).
          if (contactId != null) 'contact_id': contactId,
        },
      );

      if (response.data['status'] == true) {
        return response.data['data'] as Map<String, dynamic>;
      }

      throw Exception(response.data['message'] ?? 'Failed to check KTP');
    } on DioException catch (e) {
      throw Exception(getErrorMessage(e, 'Failed to check KTP'));
    }
  }

  /// `GET /property/virtual-account` — VA unit (dipakai baris "Virtual Account" di Review Create
  /// Reserve Order). `company_id` WAJIB: satu township bisa punya >1 company dgn `property_id` sama
  /// (tanpa itu backend balas 422 `AMBIGUOUS_UNIT`).
  @override
  Future<PropertyVirtualAccountModel> getPropertyVirtualAccount({
    required int townshipId,
    required int companyId,
    required int propertyId,
  }) async {
    const fallback = 'Gagal memuat Virtual Account';
    String? errorCodeOf(dynamic body) =>
        body is Map ? body['error_code']?.toString() : null;

    try {
      final response = await dio.get(
        '/property/virtual-account',
        queryParameters: {
          'township_id': townshipId,
          'company_id': companyId,
          'property_id': propertyId,
        },
      );

      final body = response.data;
      if (body is Map && body['status'] == true && body['data'] is Map) {
        return PropertyVirtualAccountModel.fromJson(
          Map<String, dynamic>.from(body['data'] as Map),
        );
      }

      throw VirtualAccountException(
        (body is Map ? body['message']?.toString() : null) ?? fallback,
        errorCode: errorCodeOf(body),
      );
    } on DioException catch (e) {
      throw VirtualAccountException(
        getErrorMessage(e, fallback),
        errorCode: errorCodeOf(e.response?.data),
      );
    }
  }

  FormData _buildFormData(CreateReserveOrderParams p) {
    final data = <String, dynamic>{'contact_id': p.contactId.toString()};

    if ((p.reserveNote ?? '').isNotEmpty) {
      data['reserve_note'] = p.reserveNote;
    }

    void putTop(String field, int? value) {
      if (value == null) return;
      data[field] = value.toString();
    }

    putTop('sales_executive_id', p.salesExecutiveId);
    putTop('sales_supervisor_id', p.salesSupervisorId);
    putTop('sales_manager_id', p.salesManagerId);
    putTop('sales_general_manager_id', p.salesGeneralManagerId);
    putTop('sales_team_id', p.salesTeamId);

    p.customer.forEach((key, value) {
      if (value == null) return;
      data['customer[$key]'] = value is bool
          ? (value ? '1' : '0')
          : value.toString();
    });

    void addDocument(String slot, CreateReserveOrderFile? doc) {
      if (doc == null || doc.isEmpty) return;
      if (doc.existingAttachmentId != null) {
        data['documents[$slot][existing_attachment_id]'] =
            doc.existingAttachmentId.toString();
      } else if (doc.bytes != null) {
        data['documents[$slot]'] = MultipartFile.fromBytes(
          doc.bytes!,
          filename: doc.fileName ?? '$slot.jpg',
        );
      }
    }

    addDocument('ktp', p.ktp);
    addDocument('npwp', p.npwp);

    for (var i = 0; i < p.units.length; i++) {
      final u = p.units[i];
      void put(String field, dynamic value) {
        if (value == null) return;
        data['units[$i][$field]'] = value.toString();
      }

      put('deal_id', u.dealId);
      put('company_id', u.companyId);
      put('product_id', u.productId);
      put('property_id', u.propertyId);
      put('property_name', u.propertyName);
      put('payment_type', u.paymentType);
      put('payment_type_id', u.paymentTypeId);
      put('note', u.note);
      put('reserve_date', u.reserveDate?.toIso8601String().split('T').first);

      for (var j = 0; j < u.payments.length; j++) {
        final pay = u.payments[j];
        data['units[$i][payments][$j][payment_method]'] = pay.paymentMethod;
        data['units[$i][payments][$j][amount]'] = pay.amount.toString();
        if ((pay.bankName ?? '').isNotEmpty) {
          data['units[$i][payments][$j][bank_name]'] = pay.bankName;
        }
        if ((pay.referenceNumber ?? '').isNotEmpty) {
          data['units[$i][payments][$j][reference_number]'] =
              pay.referenceNumber;
        }
        if (pay.referenceDate != null) {
          data['units[$i][payments][$j][reference_date]'] = pay.referenceDate!
              .toIso8601String()
              .split('T')
              .first;
        }
        if (pay.proofBytes != null) {
          data['units[$i][payments][$j][proof]'] = MultipartFile.fromBytes(
            pay.proofBytes!,
            filename: pay.proofFileName ?? 'proof_${i}_$j.jpg',
          );
        }
      }
    }

    return FormData.fromMap(data);
  }
}
