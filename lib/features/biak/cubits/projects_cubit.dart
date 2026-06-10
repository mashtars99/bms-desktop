import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/models/models.dart';
import '../../../core/services/project_service.dart';
import '../../../core/utils/service_locator.dart';
import 'projects_state.dart';

class ProjectsCubit extends Cubit<ProjectsState> {
  ProjectsCubit({required this.businessId}) : super(const ProjectsInitial());

  final String businessId;

  Future<void> load({bool forceRefresh = false}) async {
    if (state is ProjectsLoading) return;
    if (state is ProjectsLoaded && !forceRefresh) return;

    emit(const ProjectsLoading());
    try {
      final result = await sl<ProjectService>().listProjects(businessId: businessId);
      // result is (List<Project>, int)
      emit(ProjectsLoaded(projects: result.$1));
    } catch (e) {
      emit(ProjectsError(e.toString()));
    }
  }

  void addProject(Project project) {
    if (state is ProjectsLoaded) {
      final current = (state as ProjectsLoaded).projects;
      emit(
        ProjectsLoaded(
          projects: [...current, project]
            ..sort((a, b) => a.name.compareTo(b.name)),
        ),
      );
    }
  }

  void updateProject(Project project) {
    if (state is ProjectsLoaded) {
      final current = (state as ProjectsLoaded).projects.toList();
      final idx = current.indexWhere((p) => p.id == project.id);
      if (idx != -1) {
        current[idx] = project;
        emit(
          ProjectsLoaded(
            projects: current..sort((a, b) => a.name.compareTo(b.name)),
          ),
        );
      }
    }
  }

  void removeProject(String id) {
    if (state is ProjectsLoaded) {
      final current = (state as ProjectsLoaded).projects
          .where((p) => p.id != id)
          .toList();
      emit(ProjectsLoaded(projects: current));
    }
  }
}
