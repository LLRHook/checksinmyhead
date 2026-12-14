// mobile/lib/models/tab.dart

class AppTab {
  final int? id;
  final String name;
  final String description;
  final DateTime createdAt;
  final List<int> billIds; // References to RecentBill IDs
  final int? backendId;
  final String? accessToken;
  final String? shareUrl;
  final bool finalized;
  final String? memberToken;
  final int? memberId;
  final String? role;
  final bool isRemote;
  final String displayCurrency;

  AppTab({
    this.id,
    required this.name,
    this.description = '',
    required this.createdAt,
    required this.billIds,
    this.backendId,
    this.accessToken,
    this.shareUrl,
    this.finalized = false,
    this.memberToken,
    this.memberId,
    this.role,
    this.isRemote = false,
    this.displayCurrency = 'USD',
  });

  bool get isSynced => backendId != null;

  bool get isFinalized => finalized;

  bool get isCreator => role == 'creator';

  bool get isMember => memberToken != null;

  double getTotalAmount(List<double> billTotals) {
    return billTotals.fold(0.0, (sum, total) => sum + total);
  }

  // Helper to serialize/deserialize billIds for storage
  String get billIdsJson => billIds.join(',');

  static List<int> parseBillIds(String json) {
    if (json.isEmpty) return [];
    return json
        .split(',')
        .map((value) => int.tryParse(value.trim()))
        .whereType<int>()
        .toSet()
        .toList();
  }

  AppTab copyWith({String? name, bool? finalized, String? displayCurrency}) {
    return AppTab(
      id: id,
      name: name ?? this.name,
      description: description,
      createdAt: createdAt,
      billIds: billIds,
      backendId: backendId,
      accessToken: accessToken,
      shareUrl: shareUrl,
      finalized: finalized ?? this.finalized,
      memberToken: memberToken,
      memberId: memberId,
      role: role,
      isRemote: isRemote,
      displayCurrency: displayCurrency ?? this.displayCurrency,
    );
  }
}
