import 'package:equatable/equatable.dart';
import '../../../core/models/party.dart';

sealed class PartiesState extends Equatable {
  const PartiesState();
  @override
  List<Object?> get props => [];
}

class PartiesInitial extends PartiesState {
  const PartiesInitial();
}

class PartiesLoading extends PartiesState {
  const PartiesLoading();
}

class PartiesLoaded extends PartiesState {
  final List<Party> parties;
  final Party? selected;

  const PartiesLoaded({
    required this.parties,
    this.selected,
  });

  PartiesLoaded copyWith({
    List<Party>? parties,
    Party? Function()? selected,
  }) {
    return PartiesLoaded(
      parties: parties ?? this.parties,
      selected: selected != null ? selected() : this.selected,
    );
  }

  @override
  List<Object?> get props => [parties, selected];
}

class PartiesError extends PartiesState {
  final String message;
  const PartiesError(this.message);
  @override
  List<Object?> get props => [message];
}
