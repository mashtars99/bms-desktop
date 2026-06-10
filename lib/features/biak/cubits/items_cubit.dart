import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/models/item.dart';
import '../../../core/services/item_service.dart';
import '../../../core/utils/service_locator.dart';
import 'items_state.dart';

class ItemsCubit extends Cubit<ItemsState> {
  ItemsCubit({required this.businessId}) : super(const ItemsInitial());

  final String businessId;

  Future<void> load() async {
    emit(const ItemsLoading());
    try {
      // For desktop, just fetch all items without pagination since local SQLite is fast enough for typical sizes
      // or we can fetch a large limit if needed. For now, listItems fetches a page. We can just use it with a large limit.
      final (list, _) = await sl<ItemService>().listItems(
        businessId: businessId,
        perPage: 10000,
      );
      emit(ItemsLoaded(items: list));
    } catch (e) {
      emit(ItemsError(e.toString()));
    }
  }

  void select(Item? item) {
    final current = state;
    if (current is ItemsLoaded) {
      emit(current.copyWith(selected: () => item));
    }
  }

  void addItem(Item item) {
    final current = state;
    if (current is ItemsLoaded) {
      emit(current.copyWith(items: [...current.items, item]));
    }
  }

  void updateItem(Item item) {
    final current = state;
    if (current is ItemsLoaded) {
      final updated = current.items.map((i) {
        return i.id == item.id ? item : i;
      }).toList();
      emit(
        current.copyWith(
          items: updated,
          selected: () => current.selected?.id == item.id ? item : current.selected,
        ),
      );
    }
  }

  void removeItem(String itemId) {
    final current = state;
    if (current is ItemsLoaded) {
      final updated = current.items.where((i) => i.id != itemId).toList();
      emit(
        current.copyWith(
          items: updated,
          selected: () => current.selected?.id == itemId ? null : current.selected,
        ),
      );
    }
  }

  List<Item> get items {
    final current = state;
    return current is ItemsLoaded ? current.items : [];
  }
}
