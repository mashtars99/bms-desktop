/// Projects Cubit state — immutable states for the projects list.
library;

import 'package:equatable/equatable.dart';

import '../../../core/models/models.dart';

sealed class ProjectsState extends Equatable {
  const ProjectsState();
  @override
  List<Object?> get props => [];
}

class ProjectsInitial extends ProjectsState {
  const ProjectsInitial();
}

class ProjectsLoading extends ProjectsState {
  const ProjectsLoading();
}

class ProjectsLoaded extends ProjectsState {
  const ProjectsLoaded({required this.projects});

  final List<Project> projects;

  ProjectsLoaded copyWith({List<Project>? projects}) {
    return ProjectsLoaded(projects: projects ?? this.projects);
  }

  @override
  List<Object?> get props => [projects];
}

class ProjectsError extends ProjectsState {
  const ProjectsError(this.message);
  final String message;
  @override
  List<Object?> get props => [message];
}
