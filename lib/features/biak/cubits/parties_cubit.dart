import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/models/party.dart';
import '../../../core/services/party_service.dart';
import '../../../core/utils/service_locator.dart';
import 'parties_state.dart';

class PartiesCubit extends Cubit<PartiesState> {
  PartiesCubit({required this.businessId}) : super(const PartiesInitial());

  final String businessId;

  Future<void> load({String? partyType}) async {
    emit(const PartiesLoading());
    try {
      final (list, _) = await sl<PartyService>().listParties(
        businessId: businessId,
        partyType: partyType,
        perPage: 10000,
      );
      emit(PartiesLoaded(parties: list));
    } catch (e) {
      emit(PartiesError(e.toString()));
    }
  }

  void select(Party? party) {
    final current = state;
    if (current is PartiesLoaded) {
      emit(current.copyWith(selected: () => party));
    }
  }

  void addParty(Party party) {
    final current = state;
    if (current is PartiesLoaded) {
      emit(current.copyWith(parties: [...current.parties, party]));
    }
  }

  void updateParty(Party party) {
    final current = state;
    if (current is PartiesLoaded) {
      final updated = current.parties.map((p) {
        return p.id == party.id ? party : p;
      }).toList();
      emit(
        current.copyWith(
          parties: updated,
          selected: () => current.selected?.id == party.id ? party : current.selected,
        ),
      );
    }
  }

  void removeParty(String partyId) {
    final current = state;
    if (current is PartiesLoaded) {
      final updated = current.parties.where((p) => p.id != partyId).toList();
      emit(
        current.copyWith(
          parties: updated,
          selected: () => current.selected?.id == partyId ? null : current.selected,
        ),
      );
    }
  }

  List<Party> get parties {
    final current = state;
    return current is PartiesLoaded ? current.parties : [];
  }
}
