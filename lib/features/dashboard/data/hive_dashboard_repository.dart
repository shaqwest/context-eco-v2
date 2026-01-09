import 'package:hive_flutter/hive_flutter.dart';
import '../domain/folder_model.dart';
import '../domain/link_model.dart';

// Removed generated part because we aren't generating a provider here anymore
// part 'hive_dashboard_repository.g.dart';

class HiveDashboardRepository {
  // Kept logic for potential backup/migration utility later
  final Box<FolderModel> _folderBox;
  final Box<LinkModel> _linkBox;

  HiveDashboardRepository(this._folderBox, this._linkBox);

  // ... (Methods can stay if needed, but not actively used by app now)
}
