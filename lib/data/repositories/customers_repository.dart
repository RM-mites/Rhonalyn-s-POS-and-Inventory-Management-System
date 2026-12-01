import '../api/api_client.dart';
import '../models/customer.dart';
import '../models/credit_payment.dart';

class CustomersRepository {
  CustomersRepository({ApiClient? api}) : _api = api ?? ApiClient.shared;

  final ApiClient _api;

  Future<List<Customer>> fetchCustomers() async {
    final rows = await _api.getList('/customers');
    return rows.map(Customer.fromMap).toList();
  }

  Future<Customer> saveCustomer({
    String? id,
    required String name,
    String? phone,
    String? email,
    String? address,
    required double creditLimit,
    String? notes,
    required bool isActive,
  }) async {
    final body = <String, dynamic>{
      'name': name.trim(),
      'phone': phone,
      'email': email,
      'address': address,
      'credit_limit': creditLimit,
      'notes': notes,
      'is_active': isActive,
    };
    final json = id == null
        ? await _api.postJson('/customers', body: body)
        : await _api.putJson('/customers/$id', body: body);
    return Customer.fromMap(json);
  }

  Future<void> deleteCustomer(String id) => _api.delete('/customers/$id');

  Future<List<CreditPayment>> fetchPayments(String customerId) async {
    final rows = await _api.getList('/customers/$customerId/payments');
    return rows.map(CreditPayment.fromMap).toList();
  }

  Future<void> recordPayment({
    required String customerId,
    required double amount,
    required String method,
    String? notes,
  }) async {
    await _api.postJson(
      '/customers/$customerId/payments',
      body: <String, dynamic>{
        'amount': amount,
        'method': method,
        'notes': notes,
      },
    );
  }
}
