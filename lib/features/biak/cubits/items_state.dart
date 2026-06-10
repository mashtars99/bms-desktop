import 'package:equatable/equatable.dart';
import '../../../core/models/item.dart';

sealed class ItemsState extends Equatable {
  const ItemsState();
  @override
  List<Object?> get props => [];
}

class ItemsInitial extends ItemsState {
  const ItemsInitial();
}

class ItemsLoading extends ItemsState {
  const ItemsLoading();
}

class ItemsLoaded extends ItemsState {
  final List<Item> items;
  final Item? selected;

  const ItemsLoaded({
    required this.items,
    this.selected,
  });

  ItemsLoaded copyWith({
    List<Item>? items,
    Item? Function()? selected,
  }) {
    return ItemsLoaded(
      items: items ?? this.items,
      selected: selected != null ? selected() : this.selected,
    );
  }

  @override
  List<Object?> get props => [items, selected];
}

class ItemsError extends ItemsState {
  final String message;
  const ItemsError(this.message);
  @override
  List<Object?> get props => [message];
}
