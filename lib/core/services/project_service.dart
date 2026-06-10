/// Project service — simple CRUD for desktop.
///
/// Ported from backend: src/app/services/project_service.py
library;

import 'package:uuid/uuid.dart';

import '../database/database.dart';
import '../database/type_converters.dart';
import '../models/project.dart';

/// Manages project CRUD operations.
class ProjectService {
  ProjectService(this._db);

  final DesktopDatabase _db;
  static const _uuid = Uuid();

  /// Create a new project.
  Future<Project> createProject({
    required String businessId,
    required String name,
    String? description,
    String? partyId,
  }) async {
    final id = _uuid.v4();
    final now = DateTime.now().toIso8601String();

    await _db.execute(
      '''INSERT INTO projects
         (id, business_id, name, description, party_id, is_active, created_at, updated_at)
         VALUES (?, ?, ?, ?, ?, 1, ?, ?)''',
      [id, businessId, name, description, partyId, now, now],
    );

    return (await getProject(businessId, id))!;
  }

  /// List projects with optional filters.
  Future<(List<Project>, int)> listProjects({
    required String businessId,
    bool? isActive,
    String? partyId,
    String? search,
    int page = 1,
    int perPage = 50,
  }) async {
    final conditions = ['business_id = ?'];
    final params = <dynamic>[businessId];

    if (isActive != null) {
      conditions.add('is_active = ?');
      params.add(boolToSql(isActive));
    }

    if (partyId != null) {
      conditions.add('party_id = ?');
      params.add(partyId);
    }

    if (search != null && search.isNotEmpty) {
      conditions.add('name LIKE ?');
      params.add('%$search%');
    }

    final where = conditions.join(' AND ');

    final total = await _db.queryScalar(
      'SELECT COUNT(*) FROM projects WHERE $where', params,
    ) as int;

    final offset = (page - 1) * perPage;
    final rows = await _db.query(
      'SELECT * FROM projects WHERE $where ORDER BY name ASC LIMIT ? OFFSET ?',
      [...params, perPage, offset],
    );

    return (rows.map(_rowToProject).toList(), total);
  }

  /// Get a single project by ID.
  Future<Project?> getProject(String businessId, String projectId) async {
    final row = await _db.queryOne(
      'SELECT * FROM projects WHERE id = ? AND business_id = ?',
      [projectId, businessId],
    );
    return row != null ? _rowToProject(row) : null;
  }

  /// Update project fields.
  Future<Project?> updateProject({
    required String businessId,
    required String projectId,
    String? name,
    String? description,
    String? partyId,
    bool? isActive,
  }) async {
    final sets = <String>[];
    final params = <dynamic>[];

    if (name != null) { sets.add('name = ?'); params.add(name); }
    if (description != null) { sets.add('description = ?'); params.add(description); }
    if (partyId != null) { sets.add('party_id = ?'); params.add(partyId); }
    if (isActive != null) { sets.add('is_active = ?'); params.add(boolToSql(isActive)); }

    if (sets.isEmpty) return getProject(businessId, projectId);

    sets.add("updated_at = datetime('now')");
    params.addAll([projectId, businessId]);

    await _db.execute(
      'UPDATE projects SET ${sets.join(', ')} WHERE id = ? AND business_id = ?',
      params,
    );

    return getProject(businessId, projectId);
  }

  /// Delete a project (only if no transactions reference it).
  Future<void> deleteProject(String businessId, String projectId) async {
    final txCount = await _db.queryScalar(
      'SELECT COUNT(*) FROM project_transactions WHERE project_id = ?',
      [projectId],
    ) as int;

    if (txCount > 0) {
      throw Exception(
        'Cannot delete project with existing transactions. Deactivate instead.',
      );
    }

    await _db.execute(
      'DELETE FROM projects WHERE id = ? AND business_id = ?',
      [projectId, businessId],
    );
  }

  /// Convert a raw SQLite row to a [Project] model.
  Project _rowToProject(Map<String, dynamic> row) => Project(
    id: row['id'] as String,
    businessId: row['business_id'] as String,
    name: row['name'] as String,
    description: row['description'] as String?,
    partyId: row['party_id'] as String?,
    isActive: boolFromSql(row['is_active']),
    createdAt: dateTimeFromSql(row['created_at']),
    updatedAt: dateTimeFromSql(row['updated_at']),
  );
}
