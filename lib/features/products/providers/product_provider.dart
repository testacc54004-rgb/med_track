import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../data/local/daos/product_dao.dart';
import '../../../data/models/product.dart';

final productQueryProvider = StateProvider<String>((ref) => '');

final productListProvider = FutureProvider<List<Product>>((ref) async {
  final query = ref.watch(productQueryProvider);
  if (query.trim().isEmpty) return ProductDao.getAll();
  return ProductDao.search(query);
});